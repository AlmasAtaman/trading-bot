# frozen_string_literal: true

module Strategies
  # Relative Strength Index (RSI) Mean-Reversion Strategy:
  # - BUY when RSI crosses up from oversold or is below oversold threshold.
  # - SELL when RSI crosses down from overbought or is above overbought threshold.
  class RsiStrategy < BaseStrategy
    def default_config
      {
        "period" => 14,
        "oversold_threshold" => 30,
        "overbought_threshold" => 70,
        "order_quantity" => 10
      }
    end

    def self.validate_config(config)
      errors = []
      period = config["period"].to_i
      oversold = ApplicationRecord.to_decimal(config["oversold_threshold"] || 30)
      overbought = ApplicationRecord.to_decimal(config["overbought_threshold"] || 70)
      qty = ApplicationRecord.to_decimal(config["order_quantity"] || 10)

      errors << "period must be at least 2" if config.key?("period") && period < 2
      errors << "oversold_threshold must be between 1 and 99" if oversold <= 0 || oversold >= 100
      errors << "overbought_threshold must be between 1 and 99" if overbought <= 0 || overbought >= 100
      errors << "oversold_threshold must be less than overbought_threshold" if oversold >= overbought
      errors << "order_quantity must be positive" if qty <= 0
      errors
    end

    def period
      @config["period"].to_i
    end

    def oversold_threshold
      ApplicationRecord.to_decimal(@config["oversold_threshold"])
    end

    def overbought_threshold
      ApplicationRecord.to_decimal(@config["overbought_threshold"])
    end

    def minimum_bars_required
      period + 2
    end

    def evaluate(bars)
      return nil if bars.size < minimum_bars_required

      window = bars.last([ bars.size, (period * 3) + 2 ].min).map { |b| ApplicationRecord.to_decimal(b[:close]) }
      curr_rsi = calculate_rsi(window)
      prev_rsi = calculate_rsi(window[0...-1])
      return nil if curr_rsi.nil? || prev_rsi.nil?

      meta = {
        "strategy_type" => "rsi",
        "period" => period,
        "prev_rsi" => prev_rsi.round(4).to_s("F"),
        "rsi" => curr_rsi.round(4).to_s("F"),
        "oversold_threshold" => oversold_threshold.to_s("F"),
        "overbought_threshold" => overbought_threshold.to_s("F")
      }

      if curr_rsi <= oversold_threshold && prev_rsi > oversold_threshold
        SignalDecision.new(signal_type: "BUY", metadata: meta.merge("reason" => "RSI entered oversold territory"))
      elsif curr_rsi >= overbought_threshold && prev_rsi < overbought_threshold
        SignalDecision.new(signal_type: "SELL", metadata: meta.merge("reason" => "RSI entered overbought territory"))
      end
    end

    def calculate_rsi(closes)
      return nil if closes.size < period + 1

      changes = closes.each_cons(2).map { |a, b| b - a }
      initial_changes = changes.first(period)
      avg_gain = initial_changes.sum(BigDecimal("0")) { |c| c.positive? ? c : BigDecimal("0") } / period
      avg_loss = initial_changes.sum(BigDecimal("0")) { |c| c.negative? ? c.abs : BigDecimal("0") } / period

      # Wilder's smoothing for subsequent periods
      changes.drop(period).each do |change|
        gain = change.positive? ? change : BigDecimal("0")
        loss = change.negative? ? change.abs : BigDecimal("0")
        avg_gain = ((avg_gain * (period - 1)) + gain) / period
        avg_loss = ((avg_loss * (period - 1)) + loss) / period
      end

      return BigDecimal("100") if avg_loss.zero? && avg_gain.positive?
      return BigDecimal("50") if avg_loss.zero? && avg_gain.zero?

      rs = avg_gain / avg_loss
      BigDecimal("100") - (BigDecimal("100") / (BigDecimal("1") + rs))
    end
  end
end
