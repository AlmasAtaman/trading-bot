# frozen_string_literal: true

module Orders
  class CancellationService
    Result = Data.define(:order, :cancelled, :error)

    def initialize(order:, user: nil, reason: "Cancelled by user")
      @order = order
      @user = user
      @reason = reason
    end

    def call
      ActiveRecord::Base.transaction do
        @order.lock!

        unless @order.open?
          return Result.new(
            order: @order,
            cancelled: false,
            error: "Order ##{@order.id} cannot be cancelled from status '#{@order.status}'"
          )
        end

        @order.transition_to!("cancelled", cancelled_at: Time.now.utc, rejection_reason: @reason)

        Audit::EventLogger.log!(
          account: @order.account,
          user: @user,
          entity: @order,
          event_type: "order.cancelled",
          message: "Cancelled order ##{@order.id} (#{@order.side} #{@order.remaining_quantity.to_s('F')} #{@order.symbol} remaining)",
          payload: { reason: @reason }
        )
      end

      Result.new(order: @order, cancelled: true, error: nil)
    rescue Order::InvalidTransitionError => e
      Result.new(order: @order, cancelled: false, error: e.message)
    end
  end
end
