# frozen_string_literal: true

module Api
  module V1
    class PositionsController < BaseController
      before_action :set_account

      def index
        snapshot = Portfolio::ValuationService.new(@account).call
        render json: { data: snapshot[:positions] }
      end
    end
  end
end
