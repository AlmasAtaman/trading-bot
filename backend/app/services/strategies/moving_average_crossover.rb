# frozen_string_literal: true

module Strategies
  # Moving Average Crossover Strategy:
  # - BUY when short SMA crosses ABOVE long SMA.
  # - SELL when short SMA crosses BELOW long SMA.
  class MovingAverageCrossover < BaseStrategy
    def default_config
      {
        "short_window" => 10,
        "long_window" => 30,
        "order_quantity" => 10
      }
    end

    def self.validate_config(config)
      errors = []
      short_w = config["short_window"].to_i
      long_w = config["long_window"].to_i
      qty = ApplicationRecord.to_decimal(config["order_quantity"] || 10)

      errors << "short_window must be at least 2" if config.key?("short_window") && short_w < 2
      errors << "long_window must be at least 3" if config.key?("long_window") && long_w < 3
      if config.key?("short_window") && config.key?("long_window") && short_w >= long_w
        errors << "short_window must be strictly less than long_window"
      end
      errors << "order_quantity must be positive" if qty <= 0
      errors
    end

    def short_window
      @config["short_window"].to_i
    end

    def long_window
      @config["long_window"].to_i
    end

    def minimum_bars_required
      long_window + 1
    end

    def evaluate(bars)
      return nil if bars.size < minimum_bars_required

      closes = bars.last(long_window + 1).map { |b| ApplicationRecord.to_decimal(b[:close]) }
      prev_closes = closes[0...-1]
      curr_closes = closes[1..]

      prev_short = sma(prev_closes.last(short_window))
      prev_long = sma(prev_closes.last(long_window))
      curr_short = sma(curr_closes.last(short_window))
      curr_long = sma(curr_closes.last(long_window))

      meta = {
        "strategy_type" => "moving_average_crossover",
        "short_window" => short_window,
        "long_window" => long_window,
        "prev_short_ma" => prev_short.round(4).to_s("F"),
        "prev_long_ma" => prev_long.round(4).to_s("F"),
        "short_ma" => curr_short.round(4).to_s("F"),
        "long_ma" => curr_long.round(4).to_s("F")
      }

      if prev_short <= prev_long && curr_short > curr_long
        SignalDecision.new(signal_type: "BUY", metadata: meta.merge("reason" => "Bullish crossover"))
      elsif prev_short >= prev_long && curr_short < curr_long
        SignalDecision.new(signal_type: "SELL", metadata: meta.merge("reason" => "Bearish crossover"))
      end
    end

    private

    def sma(values)
      values.sum(BigDecimal("0")) / BigDecimal(values.size.to_s)
    end
  end
end
