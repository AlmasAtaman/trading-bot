# frozen_string_literal: true

require "rails_helper"

RSpec.describe Backtesting::Engine do
  let(:bars) do
    MarketData::SyntheticProvider.new.fetch_bars(
      symbol: "AAPL",
      start_date: Date.new(2025, 1, 2),
      end_date: Date.new(2025, 12, 31),
      base_price: 150.0,
      seed: 123
    )
  end

  it "produces strictly deterministic results for identical inputs" do
    run1 = described_class.new(
      strategy_type: "moving_average_crossover",
      symbol: "AAPL",
      bars: bars,
      initial_capital: BigDecimal("50000"),
      parameters: { "short_window" => 5, "long_window" => 15, "order_quantity" => 25 },
      slippage_bps: 5,
      fee_bps: 10
    ).run

    run2 = described_class.new(
      strategy_type: "moving_average_crossover",
      symbol: "AAPL",
      bars: bars,
      initial_capital: BigDecimal("50000"),
      parameters: { "short_window" => 5, "long_window" => 15, "order_quantity" => 25 },
      slippage_bps: 5,
      fee_bps: 10
    ).run

    expect(run1[:metrics]).to eq(run2[:metrics])
    expect(run1[:trades]).to eq(run2[:trades])
  end

  it "prevents look-ahead bias (strategy never sees future bars)" do
    seen_lengths = []
    spy_strategy = instance_double(Strategies::MovingAverageCrossover, order_quantity: BigDecimal("10"))
    allow(spy_strategy).to receive(:evaluate) do |visible_bars|
      seen_lengths << visible_bars.size
      expect(visible_bars.last[:recorded_at]).to eq(bars[visible_bars.size - 1][:recorded_at])
      nil
    end
    allow(Strategies::Registry).to receive(:build).and_return(spy_strategy)

    described_class.new(
      strategy_type: "moving_average_crossover",
      symbol: "AAPL",
      bars: bars.first(20),
      initial_capital: BigDecimal("50000")
    ).run

    expect(seen_lengths).to eq((1..20).to_a)
  end

  it "includes fees and calculates accurate drawdown and profit factor metrics" do
    metrics = Backtesting::MetricsCalculator.compute(
      initial_capital: BigDecimal("10000"),
      final_value: BigDecimal("11500"),
      equity_curve: [ { equity: "10000" }, { equity: "12000" }, { equity: "9600" }, { equity: "11500" } ],
      closed_trades: [
        { realized_pnl: BigDecimal("2000") },
        { realized_pnl: BigDecimal("-500") }
      ],
      total_fees: BigDecimal("25")
    )

    expect(metrics["total_return"]).to eq("1500.0")
    expect(metrics["max_drawdown_pct"]).to eq("20.0")
    expect(metrics["win_rate_pct"]).to eq("50.0")
    expect(metrics["profit_factor"]).to eq("4.0")
    expect(metrics["total_fees"]).to eq("25.0")
  end
end
