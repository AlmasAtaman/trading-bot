# frozen_string_literal: true

module Api
  module V1
    class BaseController < ApplicationController
      before_action :authenticate_user!

      attr_reader :current_user

      private

      def authenticate_user!
        header = request.headers["Authorization"].to_s
        token = header.start_with?("Bearer ") ? header.delete_prefix("Bearer ").strip : nil
        payload = Auth::TokenService.decode(token)

        @current_user = User.find_by(id: payload["sub"]) if payload
        return if @current_user

        render json: { error: { code: "UNAUTHORIZED", message: "Authentication required" } }, status: :unauthorized
      end

      def set_account
        account_id = params[:account_id] || params[:id]
        @account = current_user.accounts.find(account_id)
      end

      def serialize_account(account)
        risk = account.risk_setting
        {
          id: account.id,
          name: account.name,
          currency: account.currency,
          initial_cash: account.initial_cash.to_s("F"),
          cash_balance: account.cash_balance.to_s("F"),
          default_slippage_bps: account.default_slippage_bps.to_s("F"),
          default_fee_bps: account.default_fee_bps.to_s("F"),
          status: account.status,
          trading_allowed: account.trading_allowed?,
          kill_switch_active: risk&.kill_switch_active? || false,
          created_at: account.created_at.utc.iso8601,
          updated_at: account.updated_at.utc.iso8601
        }
      end

      def serialize_order(order)
        {
          id: order.id,
          account_id: order.account_id,
          strategy_id: order.strategy_id,
          strategy_signal_id: order.strategy_signal_id,
          symbol: order.symbol,
          side: order.side,
          order_type: order.order_type,
          quantity: order.quantity.to_s("F"),
          filled_quantity: order.filled_quantity.to_s("F"),
          remaining_quantity: order.remaining_quantity.to_s("F"),
          limit_price: order.limit_price&.to_s("F"),
          status: order.status,
          idempotency_key: order.idempotency_key,
          rejection_reason: order.rejection_reason,
          cancelled_at: order.cancelled_at&.utc&.iso8601,
          filled_at: order.filled_at&.utc&.iso8601,
          created_at: order.created_at.utc.iso8601,
          updated_at: order.updated_at.utc.iso8601
        }
      end

      def serialize_fill(fill)
        tx_id = LedgerEntry.where(fill_id: fill.id, reverses_transaction_id: nil).pick(:transaction_id)
        {
          id: fill.id,
          order_id: fill.order_id,
          account_id: fill.account_id,
          symbol: fill.symbol,
          side: fill.side,
          quantity: fill.quantity.to_s("F"),
          execution_price: fill.execution_price.to_s("F"),
          notional_value: fill.notional_value.to_s("F"),
          fee: fill.fee.to_s("F"),
          slippage: fill.slippage.to_s("F"),
          realized_pnl: fill.realized_pnl.to_s("F"),
          execution_key: fill.execution_key,
          ledger_transaction_id: tx_id,
          executed_at: fill.executed_at.utc.iso8601
        }
      end

      def serialize_strategy(strategy)
        orders_count = strategy.orders.count
        filled_orders = strategy.orders.where(status: "filled").count
        signals_count = strategy.strategy_signals.count
        {
          id: strategy.id,
          account_id: strategy.account_id,
          name: strategy.name,
          strategy_type: strategy.strategy_type,
          symbol: strategy.symbol,
          configuration: strategy.configuration,
          status: strategy.status,
          signals_count: signals_count,
          orders_count: orders_count,
          filled_orders_count: filled_orders,
          last_evaluated_at: strategy.last_evaluated_at&.utc&.iso8601,
          last_signal_at: strategy.last_signal_at&.utc&.iso8601,
          created_at: strategy.created_at.utc.iso8601,
          updated_at: strategy.updated_at.utc.iso8601
        }
      end
    end
  end
end
