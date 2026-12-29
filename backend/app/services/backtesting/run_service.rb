# frozen_string_literal: true

module Backtesting
  class RunService
    def initialize(backtest_run)
      @run = backtest_run
    end

    def call!
      @run.update!(status: "running", error_message: nil)

      bars = MarketDatum.for_symbol(@run.symbol)
                        .where(timeframe: "1d")
                        .where(recorded_at: @run.start_date.beginning_of_day..@run.end_date.end_of_day)
                        .chronological
                        .map do |r|
        {
          recorded_at: r.recorded_at,
          open: r.open,
          high: r.high,
          low: r.low,
          close: r.close,
          volume: r.volume
        }
      end

      if bars.empty?
        raise ArgumentError, "No historical market data found for #{@run.symbol} between #{@run.start_date} and #{@run.end_date}"
      end

      risk = @run.account.risk_setting
      risk_limits = if risk
                      {
                        max_order_quantity: risk.max_order_quantity,
                        max_position_size: risk.max_position_size
                      }
                    else
                      {}
                    end

      result = Engine.new(
        strategy_type: @run.strategy_type,
        symbol: @run.symbol,
        bars: bars,
        initial_capital: @run.initial_capital,
        parameters: @run.parameters,
        slippage_bps: @run.slippage_bps,
        fee_bps: @run.fee_bps,
        risk_limits: risk_limits
      ).run

      @run.update!(
        status: "completed",
        metrics: result[:metrics],
        equity_curve: result[:equity_curve],
        trades: result[:trades],
        completed_at: Time.now.utc
      )

      Audit::EventLogger.log!(
        account: @run.account,
        entity: @run,
        event_type: "backtest.completed",
        message: "Backtest ##{@run.id} completed for #{@run.symbol} (#{@run.strategy_type}): return #{result[:metrics]['total_return_pct']}%",
        payload: result[:metrics]
      )

      @run
    rescue StandardError => e
      @run.update!(status: "failed", error_message: e.message)
      raise
    end
  end
end
