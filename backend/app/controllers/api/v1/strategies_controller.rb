# frozen_string_literal: true

module Api
  module V1
    class StrategiesController < BaseController
      before_action :set_account

      def index
        strategies = @account.strategies.order(created_at: :desc)
        render json: { data: strategies.map { |s| serialize_strategy(s).merge(performance: performance_for(s)) } }
      end

      def show
        strategy = @account.strategies.find(params[:id])
        render json: { data: serialize_strategy(strategy) }
      end

      def create
        strategy = @account.strategies.create!(strategy_params)
        Audit::EventLogger.log!(
          account: @account,
          user: current_user,
          entity: strategy,
          event_type: "strategy.created",
          message: "Created #{strategy.strategy_type} strategy '#{strategy.name}' for #{strategy.symbol}"
        )
        render json: { data: serialize_strategy(strategy) }, status: :created
      end

      def update
        strategy = @account.strategies.find(params[:id])
        strategy.update!(strategy_params)
        Audit::EventLogger.log!(
          account: @account,
          user: current_user,
          entity: strategy,
          event_type: "strategy.updated",
          message: "Updated strategy '#{strategy.name}'"
        )
        render json: { data: serialize_strategy(strategy) }
      end

      def destroy
        strategy = @account.strategies.find(params[:id])
        strategy.update!(status: "archived")
        render json: { data: serialize_strategy(strategy) }
      end

      def enable
        strategy = @account.strategies.find(params[:id])
        strategy.update!(status: "active")
        Audit::EventLogger.log!(
          account: @account,
          user: current_user,
          entity: strategy,
          event_type: "strategy.enabled",
          message: "Enabled strategy '#{strategy.name}'"
        )
        render json: { data: serialize_strategy(strategy) }
      end

      def disable
        strategy = @account.strategies.find(params[:id])
        strategy.update!(status: "paused")
        Audit::EventLogger.log!(
          account: @account,
          user: current_user,
          entity: strategy,
          event_type: "strategy.disabled",
          message: "Paused strategy '#{strategy.name}'"
        )
        render json: { data: serialize_strategy(strategy) }
      end

      def evaluate
        strategy = @account.strategies.find(params[:id])
        as_of = params[:as_of].present? ? Time.iso8601(params[:as_of]) : nil
        result = Strategies::ExecutionService.new(strategy: strategy, as_of: as_of).call

        render json: {
          evaluated: result.evaluated,
          message: result.message,
          signal: result.signal ? {
            id: result.signal.id,
            signal_type: result.signal.signal_type,
            price: result.signal.price.to_s("F"),
            status: result.signal.status,
            market_timestamp: result.signal.market_timestamp.utc.iso8601,
            metadata: result.signal.metadata
          } : nil,
          order: result.order ? serialize_order(result.order) : nil,
          fill: result.fill ? serialize_fill(result.fill) : nil
        }
      end

      def performance
        strategy = @account.strategies.find(params[:id])
        render json: { data: performance_for(strategy) }
      end

      private

      def performance_for(strategy)
        fills = Fill.where(order_id: strategy.orders.select(:id))
        sells = fills.where(side: "SELL")
        sells_count = sells.count
        wins = sells.where("realized_pnl > 0").count
        win_rate = sells_count.positive? ? ((wins.to_d / sells_count) * 100).round(2) : BigDecimal("0")

        {
          strategy_id: strategy.id,
          signals_count: strategy.strategy_signals.count,
          orders_count: strategy.orders.count,
          fills_count: fills.count,
          realized_pnl: ApplicationRecord.round_money(fills.sum(:realized_pnl)).to_s("F"),
          total_fees: ApplicationRecord.round_money(fills.sum(:fee)).to_s("F"),
          winning_trades: wins,
          losing_trades: sells.where("realized_pnl < 0").count,
          win_rate_pct: win_rate.to_s("F")
        }
      end

      def strategy_params
        permitted = params.permit(:name, :strategy_type, :symbol, :status, configuration: {})
        permitted
      end
    end
  end
end
