# frozen_string_literal: true

class ReconciliationJob < ApplicationJob
  queue_as :reconciliation

  def perform(account_id, triggered_by = "scheduled")
    account = Account.find_by(id: account_id)
    return unless account

    Reconciliation::VerificationService.new(account: account, triggered_by: triggered_by).call!
  end
end
