# frozen_string_literal: true

module Ledger
  # Posts balanced, append-only double-entry journal transactions for a Fill.
  #
  # Accounting conventions (all values BigDecimal rounded to scale 4 half-even):
  #   BUY  fill (notional N, fee F):
  #     DEBIT  securities   N
  #     DEBIT  trading_fees F   (if F > 0)
  #     CREDIT cash         N + F
  #
  #   SELL fill (proceeds P, fee F, cost basis C, realized P&L G = P - C):
  #     DEBIT  cash         P - F
  #     DEBIT  trading_fees F   (if F > 0)
  #     CREDIT securities   C
  #     CREDIT realized_pnl G   (if G > 0)
  #     DEBIT  realized_pnl |G| (if G < 0)
  #
  # Invariant enforced before commit: SUM(DEBIT) == SUM(CREDIT) (exact BigDecimal equality).
  # Idempotency enforced by:
  #   1) Row-level lock on the account + fill
  #   2) Pre-check for existing ledger_entries with fill_id and reverses_transaction_id IS NULL
  #   3) DB partial unique index idx_ledger_unique_fill_posting & unique idempotency_key
  class PostingService
    class UnbalancedTransactionError < StandardError; end
    class InsufficientCashError < StandardError; end
    class PostingError < StandardError; end

    def initialize(fill:, cost_basis: nil)
      @fill = fill
      @account = fill.account
      @cost_basis = cost_basis
    end

    def call!
      ActiveRecord::Base.transaction(requires_new: true) do
        @account.lock!
        @fill.lock!

        existing = LedgerEntry.where(fill_id: @fill.id, reverses_transaction_id: nil).limit(1).first
        return existing.transaction_id if existing

        entries_spec = build_entries_spec
        verify_balanced!(entries_spec)

        tx_id = SecureRandom.uuid
        now = @fill.executed_at || Time.now.utc

        entries_spec.each do |spec|
          LedgerEntry.create!(
            account: @account,
            fill: @fill,
            transaction_id: tx_id,
            idempotency_key: "fill:#{@fill.id}:#{spec[:account_type]}:#{spec[:entry_type]}",
            account_type: spec[:account_type],
            entry_type: spec[:entry_type],
            amount: spec[:amount],
            currency: @account.currency,
            description: spec[:description],
            created_at: now
          )
        end

        authoritative_cash = Ledger::BalanceCalculator.cash_balance_for(@account)
        if authoritative_cash.negative?
          raise InsufficientCashError, "Account ##{@account.id} cash would become negative (#{authoritative_cash.to_s('F')})"
        end

        @account.update!(cash_balance: authoritative_cash)
        tx_id
      end
    rescue ActiveRecord::RecordNotUnique
      # Safe concurrent retry: another transaction posted this fill cleanly.
      LedgerEntry.where(fill_id: @fill.id, reverses_transaction_id: nil).pick(:transaction_id) || raise
    end

    private

    def build_entries_spec
      notional = ApplicationRecord.round_money(@fill.notional_value)
      fee = ApplicationRecord.round_money(@fill.fee)
      qty_str = @fill.quantity.to_s("F")
      price_str = @fill.execution_price.to_s("F")

      if @fill.side == "BUY"
        build_buy_entries(notional, fee, qty_str, price_str)
      else
        build_sell_entries(notional, fee, qty_str, price_str)
      end
    end

    def build_buy_entries(notional, fee, qty_str, price_str)
      total_cash_out = ApplicationRecord.round_money(notional + fee)
      entries = [
        {
          account_type: "securities",
          entry_type: "DEBIT",
          amount: notional,
          description: "BUY #{qty_str} #{@fill.symbol} @ #{price_str}"
        },
        {
          account_type: "cash",
          entry_type: "CREDIT",
          amount: total_cash_out,
          description: "Cash settlement for BUY #{qty_str} #{@fill.symbol}"
        }
      ]
      if fee.positive?
        entries << {
          account_type: "trading_fees",
          entry_type: "DEBIT",
          amount: fee,
          description: "Execution fee for BUY #{@fill.symbol}"
        }
      end
      entries
    end

    def build_sell_entries(proceeds, fee, qty_str, price_str)
      raise PostingError, "cost_basis is required for SELL fills" if @cost_basis.nil?

      cost_basis = ApplicationRecord.round_money(@cost_basis)
      realized_pnl = ApplicationRecord.round_money(proceeds - cost_basis)
      net_cash_in = ApplicationRecord.round_money(proceeds - fee)

      raise PostingError, "Net proceeds cannot be negative after fees" if net_cash_in.negative?

      entries = []
      if net_cash_in.positive?
        entries << {
          account_type: "cash",
          entry_type: "DEBIT",
          amount: net_cash_in,
          description: "Cash proceeds from SELL #{qty_str} #{@fill.symbol}"
        }
      end

      if fee.positive?
        entries << {
          account_type: "trading_fees",
          entry_type: "DEBIT",
          amount: fee,
          description: "Execution fee for SELL #{@fill.symbol}"
        }
      end

      if cost_basis.positive?
        entries << {
          account_type: "securities",
          entry_type: "CREDIT",
          amount: cost_basis,
          description: "Cost basis relief for SELL #{qty_str} #{@fill.symbol} @ #{price_str}"
        }
      end

      if realized_pnl.positive?
        entries << {
          account_type: "realized_pnl",
          entry_type: "CREDIT",
          amount: realized_pnl,
          description: "Realized gain on SELL #{@fill.symbol}"
        }
      elsif realized_pnl.negative?
        entries << {
          account_type: "realized_pnl",
          entry_type: "DEBIT",
          amount: realized_pnl.abs,
          description: "Realized loss on SELL #{@fill.symbol}"
        }
      end

      entries
    end

    def verify_balanced!(entries_spec)
      raise UnbalancedTransactionError, "Transaction must contain at least 2 entries" if entries_spec.size < 2

      debits = entries_spec.select { |e| e[:entry_type] == "DEBIT" }.sum(BigDecimal("0")) { |e| e[:amount] }
      credits = entries_spec.select { |e| e[:entry_type] == "CREDIT" }.sum(BigDecimal("0")) { |e| e[:amount] }

      return if debits == credits && debits.positive?

      raise UnbalancedTransactionError,
            "Unbalanced journal transaction for fill ##{@fill.id}: debits=#{debits.to_s('F')} credits=#{credits.to_s('F')}"
    end
  end
end
