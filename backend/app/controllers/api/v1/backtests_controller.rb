# frozen_string_literal: true

module Api
  module V1
    class BacktestsController < BaseController
      before_action :set_account

      def index
        runs = @account.backtest_runs.recent_first.limit(50)
        render json: { data: runs.map { |r| serialize_run(r, include_series: false) } }
      end

      def show
        run = @account.backtest_runs.find(params[:id])
        render json: { data: serialize_run(run, include_series: true) }
      end

      def create
        # Reject references to strategies the account does not own.
        @account.strategies.find(params[:strategy_id]) if params[:strategy_id].present?
        run_async = ActiveModel::Type::Boolean.new.cast(params.fetch(:async, false))
        run = @account.backtest_runs.create!(
          strategy_id: params[:strategy_id],
          strategy_type: params[:strategy_type],
          symbol: params[:symbol].to_s.upcase,
          start_date: params[:start_date],
          end_date: params[:end_date],
          initial_capital: params[:initial_capital],
          parameters: params[:parameters].respond_to?(:to_unsafe_h) ? params[:parameters].to_unsafe_h : (params[:parameters] || {}),
          slippage_bps: params.fetch(:slippage_bps, @account.default_slippage_bps),
          fee_bps: params.fetch(:fee_bps, @account.default_fee_bps),
          status: "pending"
        )

        if run_async
          BacktestExecutionJob.perform_later(run.id)
          render json: { data: serialize_run(run, include_series: false) }, status: :accepted
        else
          Backtesting::RunService.new(run).call!
          render json: { data: serialize_run(run.reload, include_series: true) }, status: :created
        end
      end

      private

      def serialize_run(run, include_series:)
        base = {
          id: run.id,
          account_id: run.account_id,
          strategy_id: run.strategy_id,
          strategy_type: run.strategy_type,
          symbol: run.symbol,
          start_date: run.start_date.iso8601,
          end_date: run.end_date.iso8601,
          initial_capital: run.initial_capital.to_s("F"),
          parameters: run.parameters,
          slippage_bps: run.slippage_bps.to_s("F"),
          fee_bps: run.fee_bps.to_s("F"),
          status: run.status,
          metrics: run.metrics,
          error_message: run.error_message,
          completed_at: run.completed_at&.utc&.iso8601,
          created_at: run.created_at.utc.iso8601
        }
        return base unless include_series

        base.merge(equity_curve: run.equity_curve, trades: run.trades)
      end
    end
  end
end
