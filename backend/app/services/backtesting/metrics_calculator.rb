# frozen_string_literal: true

module Backtesting
  class MetricsCalculator
    def self.compute(initial_capital:, final_value:, equity_curve:, closed_trades:, total_fees:)
      initial = ApplicationRecord.to_decimal(initial_capital)
      final = ApplicationRecord.to_decimal(final_value)
      fees = ApplicationRecord.to_decimal(total_fees)

      total_return = ApplicationRecord.round_money(final - initial)
      total_return_pct = initial.positive? ? ((total_return / initial) * 100).round(4) : BigDecimal("0")

      max_drawdown_pct = compute_max_drawdown_pct(equity_curve)

      winning = closed_trades.select { |t| ApplicationRecord.to_decimal(t[:realized_pnl]).positive? }
      losing = closed_trades.select { |t| ApplicationRecord.to_decimal(t[:realized_pnl]).negative? }

      gross_profit = winning.sum(BigDecimal("0")) { |t| ApplicationRecord.to_decimal(t[:realized_pnl]) }
      gross_loss = losing.sum(BigDecimal("0")) { |t| ApplicationRecord.to_decimal(t[:realized_pnl]).abs }

      win_rate = closed_trades.any? ? ((BigDecimal(winning.size.to_s) / closed_trades.size) * 100).round(2) : BigDecimal("0")
      profit_factor = gross_loss.positive? ? (gross_profit / gross_loss).round(4).to_s("F") : nil

      {
        "initial_capital" => initial.round(4).to_s("F"),
        "final_portfolio_value" => final.round(4).to_s("F"),
        "total_return" => total_return.to_s("F"),
        "total_return_pct" => total_return_pct.to_s("F"),
        "max_drawdown_pct" => max_drawdown_pct.to_s("F"),
        "number_of_trades" => closed_trades.size,
        "winning_trades" => winning.size,
        "losing_trades" => losing.size,
        "win_rate_pct" => win_rate.to_s("F"),
        "total_fees" => fees.round(4).to_s("F"),
        "gross_profit" => gross_profit.round(4).to_s("F"),
        "gross_loss" => gross_loss.round(4).to_s("F"),
        "profit_factor" => profit_factor
      }
    end

    def self.compute_max_drawdown_pct(equity_curve)
      return BigDecimal("0") if equity_curve.empty?

      peak = BigDecimal("0")
      max_dd = BigDecimal("0")

      equity_curve.each do |point|
        equity = ApplicationRecord.to_decimal(point[:equity] || point["equity"])
        peak = equity if equity > peak
        next unless peak.positive?

        dd = ((peak - equity) / peak) * 100
        max_dd = dd if dd > max_dd
      end

      max_dd.round(4)
    end
  end
end
