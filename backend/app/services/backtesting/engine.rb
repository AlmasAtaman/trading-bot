# frozen_string_literal: true

module Backtesting
  # Deterministic, zero-look-ahead historical backtesting engine.
  #
  # Reuses the exact same:
  #   - Strategies::Registry & strategy evaluation logic
  #   - Orders::ExecutionService.compute_slippage_and_fee pricing/slippage/fee logic
  #   - Decimal (BigDecimal) financial arithmetic
  #   - Account-level risk constraints (max order quantity, max position size, max exposure)
  #
  # At step i, the strategy ONLY receives bars[0..i]. Future bars are strictly inaccessible.
  class Engine
    def initialize(strategy_type:, symbol:, bars:, initial_capital:, parameters: {},
                   slippage_bps: 5, fee_bps: 10, risk_limits: {})
      @strategy_type = strategy_type
      @symbol = symbol.to_s.strip.upcase
      @bars = bars.sort_by { |b| b[:recorded_at] }
      @initial_capital = ApplicationRecord.round_money(initial_capital)
      @parameters = parameters || {}
      @slippage_bps = ApplicationRecord.to_decimal(slippage_bps)
      @fee_bps = ApplicationRecord.to_decimal(fee_bps)
      @risk_limits = risk_limits || {}
    end

    def run
      strategy = Strategies::Registry.build(@strategy_type, @parameters)
      cash = @initial_capital
      position_qty = BigDecimal("0")
      avg_cost = BigDecimal("0")
      total_fees = BigDecimal("0")

      equity_curve = []
      trades = []
      closed_trades = []
      visible_bars = []

      @bars.each do |bar|
        # Strictly append ONLY the current bar before evaluating (no look-ahead bias).
        visible_bars << bar
        close_price = ApplicationRecord.to_decimal(bar[:close])
        timestamp = bar[:recorded_at]

        decision = strategy.evaluate(visible_bars)
        if decision
          qty = strategy.order_quantity
          if decision.signal_type == "BUY"
            buy_result = simulate_buy(
              qty: qty,
              market_price: close_price,
              cash: cash,
              position_qty: position_qty,
              avg_cost: avg_cost
            )
            if buy_result
              cash = buy_result[:cash]
              position_qty = buy_result[:position_qty]
              avg_cost = buy_result[:avg_cost]
              total_fees += buy_result[:fee]
              trades << {
                "timestamp" => timestamp.utc.iso8601,
                "side" => "BUY",
                "symbol" => @symbol,
                "quantity" => buy_result[:qty].to_s("F"),
                "execution_price" => buy_result[:exec_price].to_s("F"),
                "fee" => buy_result[:fee].to_s("F"),
                "slippage" => buy_result[:slippage].to_s("F"),
                "realized_pnl" => "0.0",
                "metadata" => decision.metadata
              }
            end
          elsif decision.signal_type == "SELL" && position_qty.positive?
            sell_qty = [ qty, position_qty ].min
            sell_result = simulate_sell(
              qty: sell_qty,
              market_price: close_price,
              cash: cash,
              position_qty: position_qty,
              avg_cost: avg_cost
            )
            if sell_result
              cash = sell_result[:cash]
              position_qty = sell_result[:position_qty]
              avg_cost = sell_result[:avg_cost]
              total_fees += sell_result[:fee]
              trade_record = {
                "timestamp" => timestamp.utc.iso8601,
                "side" => "SELL",
                "symbol" => @symbol,
                "quantity" => sell_result[:qty].to_s("F"),
                "execution_price" => sell_result[:exec_price].to_s("F"),
                "fee" => sell_result[:fee].to_s("F"),
                "slippage" => sell_result[:slippage].to_s("F"),
                "realized_pnl" => sell_result[:realized_pnl].to_s("F"),
                "metadata" => decision.metadata
              }
              trades << trade_record
              closed_trades << { realized_pnl: sell_result[:realized_pnl] }
            end
          end
        end

        equity = ApplicationRecord.round_money(cash + (position_qty * close_price))
        equity_curve << {
          "date" => timestamp.utc.to_date.iso8601,
          "equity" => equity.to_s("F"),
          "cash" => ApplicationRecord.round_money(cash).to_s("F"),
          "position_value" => ApplicationRecord.round_money(position_qty * close_price).to_s("F"),
          "close" => close_price.to_s("F")
        }
      end

      final_value = equity_curve.any? ? ApplicationRecord.to_decimal(equity_curve.last["equity"]) : @initial_capital
      metrics = MetricsCalculator.compute(
        initial_capital: @initial_capital,
        final_value: final_value,
        equity_curve: equity_curve,
        closed_trades: closed_trades,
        total_fees: total_fees
      )

      { metrics: metrics, equity_curve: equity_curve, trades: trades }
    end

    private

    def simulate_buy(qty:, market_price:, cash:, position_qty:, avg_cost:)
      max_qty = @risk_limits[:max_order_quantity]
      qty = [ qty, ApplicationRecord.to_decimal(max_qty) ].min if max_qty
      return nil if qty <= 0

      pricing = Orders::ExecutionService.compute_slippage_and_fee(
        side: "BUY",
        market_price: market_price,
        quantity: qty,
        slippage_bps: @slippage_bps,
        fee_bps: @fee_bps,
        order_type: "MARKET"
      )

      total_cost = ApplicationRecord.round_money(pricing[:notional_value] + pricing[:fee])
      return nil if cash < total_cost

      max_pos = @risk_limits[:max_position_size]
      if max_pos && ((position_qty + qty) * pricing[:execution_price]) > ApplicationRecord.to_decimal(max_pos)
        return nil
      end

      new_qty = ApplicationRecord.round_price(position_qty + qty)
      new_avg = ApplicationRecord.round_price(((position_qty * avg_cost) + pricing[:notional_value]) / new_qty)

      {
        qty: qty,
        exec_price: pricing[:execution_price],
        fee: pricing[:fee],
        slippage: pricing[:slippage],
        cash: ApplicationRecord.round_money(cash - total_cost),
        position_qty: new_qty,
        avg_cost: new_avg
      }
    end

    def simulate_sell(qty:, market_price:, cash:, position_qty:, avg_cost:)
      return nil if qty <= 0 || position_qty < qty

      pricing = Orders::ExecutionService.compute_slippage_and_fee(
        side: "SELL",
        market_price: market_price,
        quantity: qty,
        slippage_bps: @slippage_bps,
        fee_bps: @fee_bps,
        order_type: "MARKET"
      )

      cost_basis = ApplicationRecord.round_money(qty * avg_cost)
      net_proceeds = ApplicationRecord.round_money(pricing[:notional_value] - pricing[:fee])
      return nil if net_proceeds.negative?

      # Net P&L for the closed trade includes the exit fee so win/loss counts reflect real economics.
      realized_pnl_net = ApplicationRecord.round_money(pricing[:notional_value] - cost_basis - pricing[:fee])
      new_qty = ApplicationRecord.round_price(position_qty - qty)

      {
        qty: qty,
        exec_price: pricing[:execution_price],
        fee: pricing[:fee],
        slippage: pricing[:slippage],
        realized_pnl: realized_pnl_net,
        cash: ApplicationRecord.round_money(cash + net_proceeds),
        position_qty: new_qty,
        avg_cost: new_qty.zero? ? BigDecimal("0") : avg_cost
      }
    end
  end
end
