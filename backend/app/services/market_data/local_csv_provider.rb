# frozen_string_literal: true

require "csv"
require "time"

module MarketData
  class LocalCsvProvider < BaseProvider
    def initialize(data_dir: Rails.root.join("db", "data"))
      @data_dir = Pathname.new(data_dir)
    end

    def available_symbols
      return [] unless @data_dir.exist?

      Dir.glob(@data_dir.join("*.csv")).map { |p| File.basename(p, ".csv").upcase }.sort
    end

    def fetch_bars(symbol:, start_date: nil, end_date: nil, timeframe: "1d")
      sym = symbol.to_s.strip.upcase
      file_path = @data_dir.join("#{sym}.csv")
      raise ProviderError, "No local CSV dataset found for symbol #{sym}" unless file_path.exist?

      bars = []
      seen_timestamps = Set.new

      CSV.foreach(file_path, headers: true) do |row|
        timestamp = Time.iso8601(row["timestamp"].to_s.strip).utc
        next if start_date && timestamp.to_date < start_date.to_date
        next if end_date && timestamp.to_date > end_date.to_date
        next if seen_timestamps.include?(timestamp)

        open_p = parse_positive_decimal(row["open"])
        high_p = parse_positive_decimal(row["high"])
        low_p = parse_positive_decimal(row["low"])
        close_p = parse_positive_decimal(row["close"])
        volume = parse_non_negative_decimal(row["volume"])

        next if [ open_p, high_p, low_p, close_p ].any?(&:nil?) || volume.nil?
        next if high_p < low_p

        seen_timestamps.add(timestamp)
        bars << {
          symbol: sym,
          timeframe: timeframe,
          recorded_at: timestamp,
          open: open_p,
          high: high_p,
          low: low_p,
          close: close_p,
          volume: volume,
          source: "local_csv",
          is_simulated: true
        }
      rescue ArgumentError
        next
      end

      bars.sort_by { |b| b[:recorded_at] }
    end

    private

    def parse_positive_decimal(raw)
      return nil if raw.nil? || raw.to_s.strip.empty?

      val = BigDecimal(raw.to_s.strip)
      val.positive? ? val : nil
    rescue ArgumentError
      nil
    end

    def parse_non_negative_decimal(raw)
      return BigDecimal("0") if raw.nil? || raw.to_s.strip.empty?

      val = BigDecimal(raw.to_s.strip)
      val >= 0 ? val : nil
    rescue ArgumentError
      nil
    end
  end
end
