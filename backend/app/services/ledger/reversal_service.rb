# frozen_string_literal: true

module Ledger
  # Creates compensating reversal entries instead of mutating or deleting posted ledger entries.
  class ReversalService
    def initialize(transaction_id:, reason:)
      @transaction_id = transaction_id
      @reason = reason
    end

    def call!
      originals = LedgerEntry.where(transaction_id: @transaction_id).to_a
      raise ActiveRecord::RecordNotFound, "Transaction #{@transaction_id} not found" if originals.empty?

      account = originals.first.account
      reversal_tx_id = SecureRandom.uuid
      now = Time.now.utc

      ActiveRecord::Base.transaction do
        account.lock!

        existing_reversal = LedgerEntry.where(reverses_transaction_id: @transaction_id).limit(1).first
        return existing_reversal.transaction_id if existing_reversal

        originals.each_with_index do |entry, idx|
          opposite = entry.entry_type == "DEBIT" ? "CREDIT" : "DEBIT"
          LedgerEntry.create!(
            account: account,
            fill_id: entry.fill_id,
            transaction_id: reversal_tx_id,
            idempotency_key: "reversal:#{@transaction_id}:#{entry.id}:#{idx}",
            account_type: entry.account_type,
            entry_type: opposite,
            amount: entry.amount,
            currency: entry.currency,
            description: "REVERSAL of #{@transaction_id}: #{@reason}",
            reverses_transaction_id: @transaction_id,
            created_at: now
          )
        end

        account.update!(cash_balance: Ledger::BalanceCalculator.cash_balance_for(account))

        Audit::EventLogger.log!(
          account: account,
          event_type: "ledger.transaction_reversed",
          severity: "warning",
          message: "Reversed ledger transaction #{@transaction_id}: #{@reason}",
          payload: { reversed_transaction_id: @transaction_id, reversal_transaction_id: reversal_tx_id }
        )
      end

      reversal_tx_id
    end
  end
end
