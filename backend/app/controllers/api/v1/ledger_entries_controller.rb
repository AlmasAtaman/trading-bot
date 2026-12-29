# frozen_string_literal: true

module Api
  module V1
    class LedgerEntriesController < BaseController
      before_action :set_account

      def index
        scope = @account.ledger_entries.recent_first
        scope = scope.where(account_type: params[:account_type]) if params[:account_type].present?
        scope = scope.where(transaction_id: params[:transaction_id]) if params[:transaction_id].present?
        scope = scope.where(fill_id: params[:fill_id]) if params[:fill_id].present?

        records, meta = paginate(scope)
        render json: {
          data: records.map do |e|
            {
              id: e.id,
              account_id: e.account_id,
              fill_id: e.fill_id,
              transaction_id: e.transaction_id,
              account_type: e.account_type,
              entry_type: e.entry_type,
              amount: e.amount.to_s("F"),
              debit: e.debit_amount.to_s("F"),
              credit: e.credit_amount.to_s("F"),
              currency: e.currency,
              description: e.description,
              reverses_transaction_id: e.reverses_transaction_id,
              created_at: e.created_at.utc.iso8601
            }
          end,
          meta: meta
        }
      end

      def summary
        summary = Ledger::BalanceCalculator.new(@account).call
        render json: { data: summary.transform_values { |v| v.is_a?(BigDecimal) ? v.to_s("F") : v } }
      end
    end
  end
end
