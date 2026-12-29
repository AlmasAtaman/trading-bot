# frozen_string_literal: true

class OrderExecutionJob < ApplicationJob
  queue_as :critical

  def perform(order_id)
    order = Order.find_by(id: order_id)
    return unless order&.open?

    # Deterministic execution key prevents duplicate fills on concurrent retries
    execution_key = "order_job:#{order.id}:filled_#{order.filled_quantity.to_s('F')}"
    Orders::ExecutionService.new(
      order: order,
      execution_key: execution_key
    ).call
  end
end
