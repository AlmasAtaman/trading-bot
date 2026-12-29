# frozen_string_literal: true

module Ledger
  class InitialFundingService
    class UnbalancedEntryError < StandardError; end

    def initialize(account)
      @account = account
    end

    def call!
      key_prefix = "initial_funding:#{@account.id}"
      existing = LedgerEntry.where(account_id: @account.id, idempotency_key: "#{key_prefix}:cash:DEBIT").first
      return existing.transaction_id if existing

      amount = ApplicationRecord.round_money(@account.initial_cash)
      raise ArgumentError, "initial_cash must be positive" unless amount.positive?

      tx_id = SecureRandom.uuid
      now = Time.now.utc

      ActiveRecord::Base.transaction do
        @account.lock!
        existing_after_lock = LedgerEntry.where(account_id: @account.id, idempotency_key: "#{key_prefix}:cash:DEBIT").first
        return existing_after_lock.transaction_id if existing_after_lock

        LedgerEntry.create!(
          account: @account,
          transaction_id: tx_id,
          idempotency_key: "#{key_prefix}:cash:DEBIT",
          account_type: "cash",
          entry_type: "DEBIT",
          amount: amount,
          currency: @account.currency,
          description: "Initial simulated capital deposit for #{@account.name}",
          created_at: now
        )

        LedgerEntry.create!(
          account: @account,
          transaction_id: tx_id,
          idempotency_key: "#{key_prefix}:equity_capital:CREDIT",
          account_type: "equity_capital",
          entry_type: "CREDIT",
          amount: amount,
          currency: @account.currency,
          description: "Owner simulated capital contribution for #{@account.name}",
          created_at: now
        )

        @account.update!(cash_balance: amount)

        Audit::EventLogger.log!(
          account: @account,
          entity: @account,
          event_type: "ledger.initial_funding_posted",
          message: "Initial simulated funding of #{amount.to_s('F')} #{@account.currency} posted",
          payload: { transaction_id: tx_id, amount: amount.to_s("F") }
        )
      end

      tx_id
    end
  end
end
