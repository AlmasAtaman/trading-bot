# frozen_string_literal: true

module Api
  module V1
    class FillsController < BaseController
      before_action :set_account

      def index
        scope = @account.fills.recent_first
        scope = scope.where(symbol: params[:symbol].upcase) if params[:symbol].present?
        scope = scope.where(side: params[:side].upcase) if params[:side].present?
        if params[:q].present?
          q = params[:q].to_s.strip.upcase
          scope = scope.where("symbol LIKE ? OR execution_key LIKE ?", "%#{q}%", "%#{q}%")
        end

        records, meta = paginate(scope)
        render json: { data: records.map { |f| serialize_fill(f) }, meta: meta }
      end

      def show
        fill = @account.fills.find(params[:id])
        entries = LedgerEntry.where(fill_id: fill.id).chronological.map do |e|
          {
            id: e.id,
            transaction_id: e.transaction_id,
            account_type: e.account_type,
            entry_type: e.entry_type,
            amount: e.amount.to_s("F"),
            debit: e.debit_amount.to_s("F"),
            credit: e.credit_amount.to_s("F"),
            description: e.description,
            created_at: e.created_at.utc.iso8601
          }
        end
        render json: { data: serialize_fill(fill).merge(ledger_entries: entries) }
      end
    end
  end
end
