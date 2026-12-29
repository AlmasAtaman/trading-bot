# frozen_string_literal: true

class StrategyEvaluationJob < ApplicationJob
  queue_as :trading

  def perform(strategy_id)
    strategy = Strategy.find_by(id: strategy_id)
    return unless strategy&.active?

    Strategies::ExecutionService.new(strategy: strategy).call
  end
end
