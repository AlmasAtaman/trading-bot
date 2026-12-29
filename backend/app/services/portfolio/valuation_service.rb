# frozen_string_literal: true

module Portfolio
  class ValuationService
    def initialize(account)
      @account = account
    end

    def call
      ledger = Ledger::BalanceCalculator.new(@account).call
      cash = ledger[:cash]
      open_positions = @account.positions.open_positions.order(:symbol).to_a

      invested_value = BigDecimal("0")
      cost_basis_total = BigDecimal("0")
      position_snapshots = []

      open_positions.each do |pos|
        qty = ApplicationRecord.to_decimal(pos.quantity)
        avg_price = ApplicationRecord.to_decimal(pos.average_entry_price)
        current_price = ApplicationRecord.to_decimal(MarketDatum.latest_price_for(pos.symbol) || avg_price)
        market_value = ApplicationRecord.round_money(qty * current_price)
        cost_basis = ApplicationRecord.round_money(qty * avg_price)
        unrealized_pnl = ApplicationRecord.round_money(market_value - cost_basis)
        return_pct = cost_basis.positive? ? ((unrealized_pnl / cost_basis) * 100).round(4) : BigDecimal("0")

        invested_value += market_value
        cost_basis_total += cost_basis

        position_snapshots << {
          id: pos.id,
          symbol: pos.symbol,
          quantity: qty.to_s("F"),
          average_entry_price: avg_price.to_s("F"),
          current_price: current_price.to_s("F"),
          cost_basis: cost_basis.to_s("F"),
          market_value: market_value.to_s("F"),
          unrealized_pnl: unrealized_pnl.to_s("F"),
          realized_pnl: ApplicationRecord.round_money(pos.realized_pnl).to_s("F"),
          return_pct: return_pct.to_s("F"),
          updated_at: pos.updated_at.utc.iso8601
        }
      end

      total_value = ApplicationRecord.round_money(cash + invested_value)
      initial_cash = ApplicationRecord.to_decimal(@account.initial_cash)
      unrealized_pnl_total = ApplicationRecord.round_money(invested_value - cost_basis_total)
      total_return = ApplicationRecord.round_money(total_value - initial_cash)
      total_return_pct = initial_cash.positive? ? ((total_return / initial_cash) * 100).round(4) : BigDecimal("0")

      # Daily P&L is the change in portfolio value since 00:00 UTC, so it includes
      # price moves on held shares as well as today's trades and fees.
      opening_value = opening_portfolio_value(cash, open_positions)
      daily_pnl = ApplicationRecord.round_money(total_value - opening_value)
      daily_return_pct = opening_value.positive? ? ((daily_pnl / opening_value) * 100).round(4) : BigDecimal("0")

      exposure_ratio = total_value.positive? ? (invested_value / total_value).round(4) : BigDecimal("0")

      allocation = position_snapshots.map do |p|
        val = ApplicationRecord.to_decimal(p[:market_value])
        pct = total_value.positive? ? ((val / total_value) * 100).round(2) : BigDecimal("0")
        { symbol: p[:symbol], value: val.to_s("F"), percentage: pct.to_s("F") }
      end
      cash_pct = total_value.positive? ? ((cash / total_value) * 100).round(2) : BigDecimal("100")
      allocation << { symbol: "CASH", value: cash.to_s("F"), percentage: cash_pct.to_s("F") }

      {
        account_id: @account.id,
        account_name: @account.name,
        currency: @account.currency,
        trading_status: @account.trading_allowed? ? "enabled" : "halted",
        kill_switch_active: @account.risk_setting&.kill_switch_active? || false,
        initial_cash: initial_cash.to_s("F"),
        cash_balance: cash.to_s("F"),
        invested_value: ApplicationRecord.round_money(invested_value).to_s("F"),
        cost_basis_total: ApplicationRecord.round_money(cost_basis_total).to_s("F"),
        total_value: total_value.to_s("F"),
        unrealized_pnl: unrealized_pnl_total.to_s("F"),
        realized_pnl: ledger[:realized_pnl].to_s("F"),
        total_fees: ledger[:trading_fees].to_s("F"),
        total_return: total_return.to_s("F"),
        total_return_pct: total_return_pct.to_s("F"),
        daily_pnl: daily_pnl.to_s("F"),
        daily_return_pct: daily_return_pct.to_s("F"),
        exposure_ratio: exposure_ratio.to_s("F"),
        ledger_balanced: ledger[:balanced],
        open_orders_count: @account.orders.open_orders.count,
        active_strategies_count: @account.strategies.active.count,
        positions: position_snapshots,
        allocation: allocation,
        data_notice: "Historical/simulated market data — paper trading only."
      }
    end

    # Builds a historical portfolio equity curve reconstructed from ledger transactions and fills.
    def equity_curve(days: 90)
      cutoff = days.days.ago.utc.beginning_of_day
      initial = ApplicationRecord.to_decimal(@account.initial_cash)
      fills = @account.fills.chronological.to_a

      if fills.empty?
        return [
          { date: cutoff.to_date.iso8601, equity: initial.to_s("F"), cash: initial.to_s("F"), invested: "0.0" },
          { date: Time.now.utc.to_date.iso8601, equity: initial.to_s("F"), cash: initial.to_s("F"), invested: "0.0" }
        ]
      end

      symbols = fills.map(&:symbol).uniq
      start_date = [ fills.first.executed_at.utc.to_date, cutoff.to_date ].max
      end_date = Time.now.utc.to_date

      bars_by_symbol_date = {}
      MarketDatum.where(symbol: symbols, timeframe: "1d")
                 .where("recorded_at >= ?", start_date.beginning_of_day - 10.days)
                 .chronological
                 .each do |bar|
        bars_by_symbol_date[bar.symbol] ||= {}
        bars_by_symbol_date[bar.symbol][bar.recorded_at.utc.to_date] = bar.close
      end

      cash = initial
      holdings = Hash.new { |h, k| h[k] = BigDecimal("0") }
      last_prices = {}
      fill_idx = 0

      # Replay fills prior to start_date to get opening holdings/cash
      while fill_idx < fills.size && fills[fill_idx].executed_at.utc.to_date < start_date
        f = fills[fill_idx]
        if f.side == "BUY"
          cash -= (ApplicationRecord.to_decimal(f.notional_value) + ApplicationRecord.to_decimal(f.fee))
          holdings[f.symbol] += ApplicationRecord.to_decimal(f.quantity)
        else
          cash += (ApplicationRecord.to_decimal(f.notional_value) - ApplicationRecord.to_decimal(f.fee))
          holdings[f.symbol] -= ApplicationRecord.to_decimal(f.quantity)
        end
        last_prices[f.symbol] = ApplicationRecord.to_decimal(f.execution_price)
        fill_idx += 1
      end

      curve = []
      (start_date..end_date).each do |date|
        while fill_idx < fills.size && fills[fill_idx].executed_at.utc.to_date <= date
          f = fills[fill_idx]
          if f.side == "BUY"
            cash -= (ApplicationRecord.to_decimal(f.notional_value) + ApplicationRecord.to_decimal(f.fee))
            holdings[f.symbol] += ApplicationRecord.to_decimal(f.quantity)
          else
            cash += (ApplicationRecord.to_decimal(f.notional_value) - ApplicationRecord.to_decimal(f.fee))
            holdings[f.symbol] -= ApplicationRecord.to_decimal(f.quantity)
          end
          last_prices[f.symbol] = ApplicationRecord.to_decimal(f.execution_price)
          fill_idx += 1
        end

        symbols.each do |sym|
          price = bars_by_symbol_date.dig(sym, date)
          last_prices[sym] = ApplicationRecord.to_decimal(price) if price
        end

        invested = holdings.sum(BigDecimal("0")) do |sym, qty|
          next BigDecimal("0") if qty <= 0

          px = last_prices[sym] || ApplicationRecord.to_decimal(MarketDatum.latest_price_for(sym) || 0)
          qty * px
        end

        equity = ApplicationRecord.round_money(cash + invested)
        curve << {
          date: date.iso8601,
          equity: equity.to_s("F"),
          cash: ApplicationRecord.round_money(cash).to_s("F"),
          invested: ApplicationRecord.round_money(invested).to_s("F")
        }
      end

      curve
    end

    private

    # Rewinds today's fills to recover opening cash and holdings, valued at the last price before today.
    def opening_portfolio_value(cash, open_positions)
      day_start = Time.now.utc.beginning_of_day
      holdings = Hash.new(BigDecimal("0"))
      open_positions.each { |pos| holdings[pos.symbol] = ApplicationRecord.to_decimal(pos.quantity) }

      Fill.where(account_id: @account.id).where("executed_at >= ?", day_start).each do |fill|
        if fill.side == "BUY"
          cash += fill.notional_value + fill.fee
          holdings[fill.symbol] -= fill.quantity
        else
          cash -= fill.notional_value - fill.fee
          holdings[fill.symbol] += fill.quantity
        end
      end

      average_costs = open_positions.to_h { |pos| [ pos.symbol, pos.average_entry_price ] }
      invested = holdings.sum(BigDecimal("0")) do |symbol, qty|
        next BigDecimal("0") if qty.zero?

        price = MarketDatum.latest_price_for(symbol, as_of: day_start - 1.second) ||
                average_costs[symbol] || MarketDatum.latest_price_for(symbol)
        qty * ApplicationRecord.to_decimal(price)
      end
      ApplicationRecord.round_money(cash + invested)
    end
  end
end
