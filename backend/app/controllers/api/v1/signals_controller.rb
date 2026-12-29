# frozen_string_literal: true

module Api
  module V1
    class SignalsController < BaseController
      before_action :set_account

      def index
        scope = @account.strategy_signals.includes(:strategy).order(market_timestamp: :desc, id: :desc)
        scope = scope.where(strategy_id: params[:strategy_id]) if params[:strategy_id].present?
        scope = scope.where(symbol: params[:symbol].upcase) if params[:symbol].present?

        records, meta = paginate(scope)
        render json: {
          data: records.map do |s|
            {
              id: s.id,
              strategy_id: s.strategy_id,
              strategy_name: s.strategy.name,
              symbol: s.symbol,
              signal_type: s.signal_type,
              price: s.price.to_s("F"),
              status: s.status,
              rejection_reason: s.rejection_reason,
              metadata: s.metadata,
              market_timestamp: s.market_timestamp.utc.iso8601,
              created_at: s.created_at.utc.iso8601
            }
          end,
          meta: meta
        }
      end
    end
  end
end
