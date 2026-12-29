# frozen_string_literal: true

module Ledger
  class BalanceCalculator
    def initialize(account)
      @account = account
    end

    # Authoritative balances derived strictly from append-only ledger entries.
    def call
      totals = LedgerEntry.where(account_id: @account.id)
                          .group(:account_type, :entry_type)
                          .sum(:amount)

      cash = net_debit_normal(totals, "cash")
      securities_cost = net_debit_normal(totals, "securities")
      trading_fees = net_debit_normal(totals, "trading_fees")
      equity_capital = net_credit_normal(totals, "equity_capital")
      realized_pnl = net_credit_normal(totals, "realized_pnl")

      total_debits = totals.select { |(_, entry_type), _| entry_type == "DEBIT" }.values.sum(BigDecimal("0"))
      total_credits = totals.select { |(_, entry_type), _| entry_type == "CREDIT" }.values.sum(BigDecimal("0"))

      {
        cash: round_money(cash),
        securities_cost: round_money(securities_cost),
        trading_fees: round_money(trading_fees),
        equity_capital: round_money(equity_capital),
        realized_pnl: round_money(realized_pnl),
        total_debits: round_money(total_debits),
        total_credits: round_money(total_credits),
        trial_balance_diff: round_money(total_debits - total_credits),
        balanced: total_debits == total_credits
      }
    end

    def self.cash_balance_for(account)
      new(account).call[:cash]
    end

    private

    def net_debit_normal(totals, account_type)
      debits = ApplicationRecord.to_decimal(totals[[ account_type, "DEBIT" ]])
      credits = ApplicationRecord.to_decimal(totals[[ account_type, "CREDIT" ]])
      debits - credits
    end

    def net_credit_normal(totals, account_type)
      credits = ApplicationRecord.to_decimal(totals[[ account_type, "CREDIT" ]])
      debits = ApplicationRecord.to_decimal(totals[[ account_type, "DEBIT" ]])
      credits - debits
    end

    def round_money(val)
      ApplicationRecord.round_money(val)
    end
  end
end
