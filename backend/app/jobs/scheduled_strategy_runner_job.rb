# frozen_string_literal: true

class ScheduledStrategyRunnerJob < ApplicationJob
  queue_as :trading

  def perform
    Strategy.active.pluck(:id).each do |strategy_id|
      StrategyEvaluationJob.perform_later(strategy_id)
    end
  end
end
