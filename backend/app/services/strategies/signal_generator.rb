# frozen_string_literal: true

module Strategies
  # Generates deduplicated StrategySignals from historical market data.
  class SignalGenerator
    def initialize(strategy:, as_of: nil)
      @strategy = strategy
      @as_of = as_of
    end

    def call
      scope = MarketDatum.for_symbol(@strategy.symbol).where(timeframe: "1d").chronological
      scope = scope.up_to(@as_of) if @as_of.present?
      records = scope.to_a
      return nil if records.empty?

      latest_bar = records.last
      bars = records.map { |r| { recorded_at: r.recorded_at, close: r.close, open: r.open, high: r.high, low: r.low, volume: r.volume } }

      engine = Strategies::Registry.build(@strategy.strategy_type, @strategy.configuration)
      decision = engine.evaluate(bars)
      return nil unless decision

      # Deduplicate: never emit duplicate signal for the same (strategy, market_timestamp, signal_type)
      existing = StrategySignal.find_by(
        strategy_id: @strategy.id,
        market_timestamp: latest_bar.recorded_at,
        signal_type: decision.signal_type
      )
      return nil if existing

      StrategySignal.create!(
        strategy: @strategy,
        account: @strategy.account,
        market_datum: latest_bar,
        symbol: @strategy.symbol,
        signal_type: decision.signal_type,
        price: latest_bar.close,
        market_timestamp: latest_bar.recorded_at,
        metadata: decision.metadata,
        status: "generated"
      )
    rescue ActiveRecord::RecordNotUnique
      nil
    end
  end
end
