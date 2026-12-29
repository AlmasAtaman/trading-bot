# frozen_string_literal: true

module Api
  module V1
    class PortfolioController < BaseController
      before_action :set_account

      def show
        render json: { data: Portfolio::ValuationService.new(@account).call }
      end

      def equity_curve
        days = params.fetch(:days, 90).to_i.clamp(7, 365)
        render json: { data: Portfolio::ValuationService.new(@account).equity_curve(days: days) }
      end
    end
  end
end
