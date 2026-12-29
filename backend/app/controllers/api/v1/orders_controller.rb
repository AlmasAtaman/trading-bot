# frozen_string_literal: true

module Api
  module V1
    class OrdersController < BaseController
      before_action :set_account

      def index
        scope = @account.orders.recent_first
        scope = scope.where(status: params[:status]) if params[:status].present?
        scope = scope.where(symbol: params[:symbol].upcase) if params[:symbol].present?
        scope = scope.where(side: params[:side].upcase) if params[:side].present?

        records, meta = paginate(scope)
        render json: { data: records.map { |o| serialize_order(o) }, meta: meta }
      end

      def show
        order = @account.orders.find(params[:id])
        render json: {
          data: serialize_order(order).merge(
            fills: order.fills.chronological.map { |f| serialize_fill(f) }
          )
        }
      end

      def create
        idempotency_key = request.headers["Idempotency-Key"].presence || params[:idempotency_key].presence
        # Reject references to strategies the account does not own.
        @account.strategies.find(params[:strategy_id]) if params[:strategy_id].present?
        execute_now = ActiveModel::Type::Boolean.new.cast(params.fetch(:execute_immediately, false))

        result = Orders::CreationService.new(
          account: @account,
          params: order_params.merge(idempotency_key: idempotency_key),
          user: current_user,
          enqueue_execution: !execute_now
        ).call

        if result.order.nil?
          return render json: { error: { code: "ORDER_INVALID", message: result.error } }, status: :unprocessable_entity
        end

        if execute_now && result.order.market? && result.order.open?
          Orders::ExecutionService.new(order: result.order).call
          result.order.reload
        end

        status_code = if result.rejected
                        :unprocessable_entity
        elsif result.created
                        :created
        else
                        :ok
        end

        render json: {
          data: serialize_order(result.order),
          idempotent_replay: !result.created,
          rejected: result.rejected,
          message: result.error
        }, status: status_code
      end

      def cancel
        order = @account.orders.find(params[:id])
        result = Orders::CancellationService.new(
          order: order,
          user: current_user,
          reason: params[:reason].presence || "Cancelled by user"
        ).call

        if result.cancelled
          render json: { data: serialize_order(result.order) }
        else
          render json: { error: { code: "INVALID_STATE_TRANSITION", message: result.error } }, status: :unprocessable_entity
        end
      end

      def execute
        order = @account.orders.find(params[:id])
        fill_ratio = params[:fill_ratio].presence || BigDecimal("1")
        result = Orders::ExecutionService.new(
          order: order,
          fill_ratio: fill_ratio
        ).call

        render json: {
          executed: result.executed,
          status: result.status,
          reason: result.reason,
          data: serialize_order(order.reload),
          fill: result.fill ? serialize_fill(result.fill) : nil
        }, status: result.executed ? :ok : :unprocessable_entity
      end

      private

      def order_params
        params.permit(:symbol, :side, :order_type, :quantity, :limit_price, :strategy_id, :idempotency_key)
      end
    end
  end
end
