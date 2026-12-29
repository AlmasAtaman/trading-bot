# frozen_string_literal: true

module MarketData
  class IngestionService
    def self.resolve_provider(provider_name = ENV.fetch("MARKET_DATA_PROVIDER", "local_csv"))
      case provider_name.to_s
      when "local_csv"
        LocalCsvProvider.new
      when "alpha_vantage"
        AlphaVantageProvider.new
      when "synthetic"
        SyntheticProvider.new
      else
        raise ArgumentError, "Unknown market data provider: #{provider_name}"
      end
    end

    def initialize(provider: self.class.resolve_provider)
      @provider = provider
    end

    def ingest!(symbol:, start_date: nil, end_date: nil, timeframe: "1d")
      bars = @provider.fetch_bars(
        symbol: symbol,
        start_date: start_date,
        end_date: end_date,
        timeframe: timeframe
      )
      return { symbol: symbol.to_s.upcase, ingested: 0, skipped: 0 } if bars.empty?

      now = Time.now.utc
      rows = bars.map do |b|
        b.merge(created_at: now, updated_at: now)
      end

      result = MarketDatum.insert_all(
        rows,
        unique_by: :idx_market_data_symbol_tf_time,
        returning: %i[id]
      )
      ingested = result.rows.size
      {
        symbol: symbol.to_s.upcase,
        total_fetched: bars.size,
        ingested: ingested,
        skipped: bars.size - ingested
      }
    end
  end
end
