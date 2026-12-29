# frozen_string_literal: true

class BacktestExecutionJob < ApplicationJob
  queue_as :backtesting

  def perform(backtest_run_id)
    run = BacktestRun.find_by(id: backtest_run_id)
    return unless run
    return if run.status == "completed"

    Backtesting::RunService.new(run).call!
  end
end
