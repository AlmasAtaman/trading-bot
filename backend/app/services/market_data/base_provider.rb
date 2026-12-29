# frozen_string_literal: true

module MarketData
  # Common interface for all market data providers.
  # Each provider returns an Array of normalized OHLCV hashes:
  #   { symbol:, timeframe:, recorded_at:, open:, high:, low:, close:, volume:, source:, is_simulated: }
  class BaseProvider
    class ProviderError < StandardError; end

    def fetch_bars(symbol:, start_date: nil, end_date: nil, timeframe: "1d")
      raise NotImplementedError
    end

    def available_symbols
      []
    end
  end
end
