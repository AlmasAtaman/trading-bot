# frozen_string_literal: true

module Api
  module V1
    class ReconciliationsController < BaseController
      before_action :set_account

      def index
        reports = @account.reconciliation_reports.recent_first.limit(50)
        render json: { data: reports.map { |r| serialize_report(r) } }
      end

      def show
        report = @account.reconciliation_reports.find(params[:id])
        render json: { data: serialize_report(report) }
      end

      def create
        report = Reconciliation::VerificationService.new(
          account: @account,
          triggered_by: "manual"
        ).call!
        render json: { data: serialize_report(report) }, status: :created
      end

      private

      def serialize_report(report)
        {
          id: report.id,
          account_id: report.account_id,
          status: report.status,
          severity: report.severity,
          triggered_by: report.triggered_by,
          checks_performed: report.checks_performed,
          discrepancies_count: report.discrepancies_count,
          checks: report.checks,
          discrepancies: report.discrepancies,
          summary: report.summary,
          executed_at: report.executed_at.utc.iso8601
        }
      end
    end
  end
end
