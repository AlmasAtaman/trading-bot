# frozen_string_literal: true

module MarketData
  # Deterministic synthetic historical data generator for tests or additional symbols.
  class SyntheticProvider < BaseProvider
    def fetch_bars(symbol:, start_date: 260.days.ago.to_date, end_date: Date.current, timeframe: "1d", base_price: 150.0, seed: 42)
      rng = Random.new(seed)
      sym = symbol.to_s.strip.upcase
      price = BigDecimal(base_price.to_s)
      bars = []

      (start_date.to_date..end_date.to_date).each_with_index do |date, idx|
        next if date.saturday? || date.sunday?

        wave = Math.sin(idx / 9.0) * 0.012
        noise = (rng.rand - 0.49) * 0.025
        drift = BigDecimal((wave + noise).round(6).to_s)
        open_p = ApplicationRecord.round_price(price)
        close_p = ApplicationRecord.round_price([ price * (1 + drift), BigDecimal("1") ].max)
        high_p = ApplicationRecord.round_price([ open_p, close_p ].max * (1 + BigDecimal(rng.rand(0.002..0.015).round(6).to_s)))
        low_p = ApplicationRecord.round_price([ open_p, close_p ].min * (1 - BigDecimal(rng.rand(0.002..0.015).round(6).to_s)))
        volume = BigDecimal(rng.rand(1_000_000..12_000_000).to_s)

        bars << {
          symbol: sym,
          timeframe: timeframe,
          recorded_at: Time.utc(date.year, date.month, date.day, 21, 0, 0),
          open: open_p,
          high: high_p,
          low: low_p,
          close: close_p,
          volume: volume,
          source: "synthetic",
          is_simulated: true
        }
        price = close_p
      end

      bars
    end
  end
end
