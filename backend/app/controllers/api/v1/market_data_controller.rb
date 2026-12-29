# frozen_string_literal: true

module Api
  module V1
    class MarketDataController < BaseController
      def symbols
        rows = MarketDatum.group(:symbol).select(
          "symbol, COUNT(*) AS bars_count, MIN(recorded_at) AS start_at, MAX(recorded_at) AS end_at"
        ).order(:symbol)

        data = rows.map do |row|
          latest = MarketDatum.latest_bar_for(row.symbol)
          {
            symbol: row.symbol,
            bars_count: row.bars_count.to_i,
            latest_close: latest&.close&.to_s("F"),
            latest_timestamp: latest&.recorded_at&.utc&.iso8601,
            source: latest&.source || "local_csv",
            is_simulated: latest.nil? ? true : latest.is_simulated,
            start_at: row.start_at&.utc&.iso8601,
            end_at: row.end_at&.utc&.iso8601
          }
        end

        render json: {
          data: data,
          notice: "Historical / simulated market data — not live exchange quotes."
        }
      end

      def show
        symbol = params[:symbol].to_s.strip.upcase
        scope = MarketDatum.for_symbol(symbol).where(timeframe: params.fetch(:timeframe, "1d")).chronological
        scope = scope.where("recorded_at >= ?", Date.parse(params[:start_date]).beginning_of_day) if params[:start_date].present?
        scope = scope.where("recorded_at <= ?", Date.parse(params[:end_date]).end_of_day) if params[:end_date].present?

        bars = scope.map do |b|
          {
            timestamp: b.recorded_at.utc.iso8601,
            date: b.recorded_at.utc.to_date.iso8601,
            open: b.open.to_s("F"),
            high: b.high.to_s("F"),
            low: b.low.to_s("F"),
            close: b.close.to_s("F"),
            volume: b.volume.to_s("F"),
            source: b.source,
            is_simulated: b.is_simulated
          }
        end

        render json: {
          symbol: symbol,
          count: bars.size,
          is_simulated: bars.first ? bars.first[:is_simulated] : true,
          data: bars
        }
      end

      def ingest
        provider_name = params[:provider].presence || ENV.fetch("MARKET_DATA_PROVIDER", "local_csv")
        provider = MarketData::IngestionService.resolve_provider(provider_name)
        result = MarketData::IngestionService.new(provider: provider).ingest!(
          symbol: params.require(:symbol),
          start_date: params[:start_date],
          end_date: params[:end_date]
        )
        render json: { data: result }, status: :ok
      rescue MarketData::BaseProvider::ProviderError, ArgumentError => e
        render json: { error: { code: "PROVIDER_ERROR", message: e.message } }, status: :unprocessable_entity
      end
    end
  end
end
