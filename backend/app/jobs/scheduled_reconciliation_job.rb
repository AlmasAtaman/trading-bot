# frozen_string_literal: true

class ScheduledReconciliationJob < ApplicationJob
  queue_as :reconciliation

  def perform
    Account.active.pluck(:id).each do |account_id|
      ReconciliationJob.perform_later(account_id, "scheduled")
    end
  end
end
