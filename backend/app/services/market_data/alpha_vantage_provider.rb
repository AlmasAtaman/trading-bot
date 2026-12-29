# frozen_string_literal: true

module MarketData
  # Optional external historical market data provider (Alpha Vantage free tier).
  # Requires ALPHA_VANTAGE_API_KEY; gracefully raises ProviderError when unconfigured.
  class AlphaVantageProvider < BaseProvider
    ENDPOINT = "https://www.alphavantage.co/query"

    def initialize(api_key: ENV["ALPHA_VANTAGE_API_KEY"])
      @api_key = api_key
    end

    def fetch_bars(symbol:, start_date: nil, end_date: nil, timeframe: "1d")
      raise ProviderError, "ALPHA_VANTAGE_API_KEY is not configured" if @api_key.blank?
      raise ProviderError, "Only '1d' timeframe is supported by AlphaVantageProvider" unless timeframe == "1d"

      sym = symbol.to_s.strip.upcase
      response = Faraday.get(ENDPOINT, {
        function: "TIME_SERIES_DAILY",
        symbol: sym,
        outputsize: "compact",
        apikey: @api_key
      })

      raise ProviderError, "HTTP #{response.status} from Alpha Vantage" unless response.success?

      body = JSON.parse(response.body)
      series = body["Time Series (Daily)"]
      raise ProviderError, body["Note"] || body["Error Message"] || "Missing time series payload" unless series.is_a?(Hash)

      bars = []
      series.each do |date_str, ohlcv|
        timestamp = Time.utc(*date_str.split("-").map(&:to_i), 21, 0, 0)
        next if start_date && timestamp.to_date < start_date.to_date
        next if end_date && timestamp.to_date > end_date.to_date

        open_p = BigDecimal(ohlcv["1. open"].to_s)
        high_p = BigDecimal(ohlcv["2. high"].to_s)
        low_p = BigDecimal(ohlcv["3. low"].to_s)
        close_p = BigDecimal(ohlcv["4. close"].to_s)
        volume = BigDecimal(ohlcv["5. volume"].to_s)
        next if [ open_p, high_p, low_p, close_p ].any? { |p| p <= 0 } || high_p < low_p

        bars << {
          symbol: sym,
          timeframe: timeframe,
          recorded_at: timestamp,
          open: open_p,
          high: high_p,
          low: low_p,
          close: close_p,
          volume: volume,
          source: "alpha_vantage",
          is_simulated: false
        }
      rescue ArgumentError, KeyError
        next
      end

      bars.sort_by { |b| b[:recorded_at] }
    rescue Faraday::Error, JSON::ParserError => e
      raise ProviderError, "Alpha Vantage fetch failed: #{e.message}"
    end
  end
end
