# frozen_string_literal: true

module Reconciliation
  # Independently verifies financial integrity across ledger_entries, fills,
  # positions, and account balance projections.
  class VerificationService
    def initialize(account:, triggered_by: "manual")
      @account = account
      @triggered_by = triggered_by
    end

    def call!
      checks = []
      discrepancies = []

      ledger_summary = Ledger::BalanceCalculator.new(@account).call

      checks << check_trial_balance(ledger_summary, discrepancies)
      checks << check_per_transaction_balance(discrepancies)
      checks << check_accounting_equation(ledger_summary, discrepancies)
      checks << check_cash_balance_projection(ledger_summary, discrepancies)
      checks << check_position_quantities(discrepancies)
      checks << check_fill_ledger_coverage(discrepancies)
      checks << check_duplicate_fill_postings(discrepancies)

      status = discrepancies.empty? ? "passed" : "failed"
      severity = if discrepancies.empty?
                   "none"
                 elsif discrepancies.any? { |d| d[:severity] == "critical" }
                   "critical"
                 else
                   "warning"
                 end

      report = ReconciliationReport.create!(
        account: @account,
        status: status,
        severity: severity,
        triggered_by: @triggered_by,
        checks_performed: checks.size,
        discrepancies_count: discrepancies.size,
        checks: checks,
        discrepancies: discrepancies,
        summary: {
          total_debits: ledger_summary[:total_debits].to_s("F"),
          total_credits: ledger_summary[:total_credits].to_s("F"),
          ledger_cash: ledger_summary[:cash].to_s("F"),
          account_cash_projection: ApplicationRecord.round_money(@account.cash_balance).to_s("F"),
          securities_cost: ledger_summary[:securities_cost].to_s("F"),
          equity_capital: ledger_summary[:equity_capital].to_s("F"),
          realized_pnl: ledger_summary[:realized_pnl].to_s("F"),
          trading_fees: ledger_summary[:trading_fees].to_s("F"),
          fills_count: @account.fills.count,
          ledger_entries_count: @account.ledger_entries.count
        },
        executed_at: Time.now.utc
      )

      Audit::EventLogger.log!(
        account: @account,
        entity: report,
        event_type: status == "passed" ? "reconciliation.passed" : "reconciliation.failed",
        severity: status == "passed" ? "info" : severity,
        message: "Reconciliation #{status.upcase}: #{checks.size} checks, #{discrepancies.size} discrepancies",
        payload: { report_id: report.id, discrepancies_count: discrepancies.size }
      )

      report
    end

    private

    def check_trial_balance(summary, discrepancies)
      balanced = summary[:trial_balance_diff].zero?
      unless balanced
        discrepancies << {
          check: "trial_balance",
          severity: "critical",
          message: "Ledger debits (#{summary[:total_debits].to_s('F')}) != credits (#{summary[:total_credits].to_s('F')})",
          diff: summary[:trial_balance_diff].to_s("F")
        }
      end
      { name: "trial_balance", description: "Total debits equal total credits", passed: balanced }
    end

    def check_per_transaction_balance(discrepancies)
      tx_groups = LedgerEntry.where(account_id: @account.id)
                             .group(:transaction_id, :entry_type)
                             .sum(:amount)

      tx_ids = tx_groups.keys.map(&:first).uniq
      unbalanced_txs = []

      tx_ids.each do |tx_id|
        debits = ApplicationRecord.to_decimal(tx_groups[[tx_id, "DEBIT"]])
        credits = ApplicationRecord.to_decimal(tx_groups[[tx_id, "CREDIT"]])
        next if debits == credits

        unbalanced_txs << { transaction_id: tx_id, debits: debits.to_s("F"), credits: credits.to_s("F") }
        discrepancies << {
          check: "per_transaction_balance",
          severity: "critical",
          message: "Transaction #{tx_id} is unbalanced: debits=#{debits.to_s('F')} credits=#{credits.to_s('F')}",
          transaction_id: tx_id
        }
      end

      {
        name: "per_transaction_balance",
        description: "Every individual journal transaction balances",
        passed: unbalanced_txs.empty?,
        transactions_checked: tx_ids.size
      }
    end

    def check_accounting_equation(summary, discrepancies)
      assets = ApplicationRecord.round_money(summary[:cash] + summary[:securities_cost])
      equity = ApplicationRecord.round_money(summary[:equity_capital] + summary[:realized_pnl] - summary[:trading_fees])
      diff = ApplicationRecord.round_money(assets - equity)

      unless diff.zero?
        discrepancies << {
          check: "accounting_equation",
          severity: "critical",
          message: "Assets (#{assets.to_s('F')}) != Equity (#{equity.to_s('F')}), diff=#{diff.to_s('F')}",
          assets: assets.to_s("F"),
          equity: equity.to_s("F")
        }
      end

      { name: "accounting_equation", description: "Assets (Cash + Securities Cost) == Equity (Capital + Realized P&L - Fees)", passed: diff.zero? }
    end

    def check_cash_balance_projection(summary, discrepancies)
      projected = ApplicationRecord.round_money(@account.cash_balance)
      authoritative = summary[:cash]
      diff = ApplicationRecord.round_money(projected - authoritative)

      unless diff.zero?
        discrepancies << {
          check: "cash_balance_projection",
          severity: "critical",
          message: "Account cash_balance (#{projected.to_s('F')}) disagrees with ledger cash (#{authoritative.to_s('F')})",
          diff: diff.to_s("F")
        }
      end

      { name: "cash_balance_projection", description: "Cached cash balance matches authoritative ledger cash", passed: diff.zero? }
    end

    def check_position_quantities(discrepancies)
      expected = Hash.new { |h, k| h[k] = BigDecimal("0") }
      @account.fills.each do |fill|
        qty = ApplicationRecord.to_decimal(fill.quantity)
        expected[fill.symbol] += (fill.side == "BUY" ? qty : -qty)
      end

      actual = {}
      @account.positions.each do |pos|
        actual[pos.symbol] = ApplicationRecord.to_decimal(pos.quantity)
      end

      all_symbols = (expected.keys + actual.keys).uniq
      mismatches = []

      all_symbols.each do |sym|
        exp_qty = ApplicationRecord.round_price(expected[sym])
        act_qty = ApplicationRecord.round_price(actual.fetch(sym, BigDecimal("0")))
        next if exp_qty == act_qty

        mismatches << { symbol: sym, expected: exp_qty.to_s("F"), actual: act_qty.to_s("F") }
        discrepancies << {
          check: "position_quantities",
          severity: "critical",
          message: "Position mismatch for #{sym}: fills net #{exp_qty.to_s('F')} vs position #{act_qty.to_s('F')}",
          symbol: sym
        }
      end

      { name: "position_quantities", description: "Position quantities match cumulative BUY/SELL fills", passed: mismatches.empty? }
    end

    def check_fill_ledger_coverage(discrepancies)
      fill_ids = @account.fills.pluck(:id)
      posted_fill_ids = LedgerEntry.where(account_id: @account.id, reverses_transaction_id: nil)
                                   .where.not(fill_id: nil)
                                   .distinct
                                   .pluck(:fill_id)
      missing = fill_ids - posted_fill_ids

      missing.each do |fid|
        discrepancies << {
          check: "fill_ledger_coverage",
          severity: "critical",
          message: "Fill ##{fid} is missing corresponding double-entry ledger postings",
          fill_id: fid
        }
      end

      { name: "fill_ledger_coverage", description: "Every fill has corresponding ledger entries", passed: missing.empty? }
    end

    def check_duplicate_fill_postings(discrepancies)
      duplicate_fills = LedgerEntry.where(account_id: @account.id, reverses_transaction_id: nil)
                                   .where.not(fill_id: nil)
                                   .group(:fill_id)
                                   .having("COUNT(DISTINCT transaction_id) > 1")
                                   .pluck(:fill_id)

      duplicate_fills.each do |fid|
        discrepancies << {
          check: "duplicate_fill_postings",
          severity: "critical",
          message: "Fill ##{fid} has multiple distinct ledger transactions posted",
          fill_id: fid
        }
      end

      { name: "duplicate_fill_postings", description: "No fill has duplicate ledger transaction postings", passed: duplicate_fills.empty? }
    end
  end
end
