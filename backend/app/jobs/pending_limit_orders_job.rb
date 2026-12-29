# frozen_string_literal: true

class PendingLimitOrdersJob < ApplicationJob
  queue_as :trading

  def perform
    Order.pending_limit.find_each do |order|
      Orders::ExecutionService.new(
        order: order,
        execution_key: "limit_check:#{order.id}:#{Time.now.utc.strftime('%Y%m%d%H%M')}:#{order.filled_quantity.to_s('F')}"
      ).call
    end
  end
end
