# frozen_string_literal: true

require "rails_helper"

RSpec.describe Strategies::SignalGenerator do
  let(:account) { create(:account, :funded) }

  it "generates a BUY signal on bullish moving average crossover and avoids duplicates" do
    strategy = create(
      :strategy,
      account: account,
      symbol: "AAPL",
      strategy_type: "moving_average_crossover",
      configuration: { "short_window" => 3, "long_window" => 5, "order_quantity" => 10 }
    )

    # Construct prices that dip then sharply rebound to trigger a golden cross on the final bar
    prices = [ 100, 99, 98, 97, 96, 95, 96, 98, 103 ]
    prices.each_with_index do |px, idx|
      create(
        :market_datum,
        symbol: "AAPL",
        open: px,
        high: px + 1,
        low: px - 1,
        close: px,
        recorded_at: Time.utc(2026, 2, 1, 21, 0, 0) + idx.days
      )
    end

    first_signal = described_class.new(strategy: strategy).call
    expect(first_signal).to be_present
    expect(first_signal.signal_type).to eq("BUY")

    # Re-evaluating on the same market bar must NOT emit a duplicate signal
    duplicate = described_class.new(strategy: strategy).call
    expect(duplicate).to be_nil
    expect(strategy.strategy_signals.count).to eq(1)
  end

  it "generates a BUY signal when RSI crosses into oversold territory" do
    strategy = create(
      :strategy,
      account: account,
      symbol: "MSFT",
      strategy_type: "rsi",
      configuration: { "period" => 5, "oversold_threshold" => 30, "overbought_threshold" => 70, "order_quantity" => 5 }
    )

    prices = [ 100, 101, 102, 103, 102, 103, 104, 103, 102, 85 ]
    prices.each_with_index do |px, idx|
      create(
        :market_datum,
        symbol: "MSFT",
        open: px,
        high: px + 1,
        low: px - 1,
        close: px,
        recorded_at: Time.utc(2026, 2, 1, 21, 0, 0) + idx.days
      )
    end

    decision = Strategies::RsiStrategy.new(strategy.configuration).evaluate(
      MarketDatum.for_symbol("MSFT").chronological.map { |r| { close: r.close, recorded_at: r.recorded_at } }
    )
    expect(decision&.signal_type).to eq("BUY")
  end
end
