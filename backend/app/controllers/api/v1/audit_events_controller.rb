# frozen_string_literal: true

module Api
  module V1
    class AuditEventsController < BaseController
      before_action :set_account

      def index
        scope = @account.audit_events.recent_first
        scope = scope.where(severity: params[:severity]) if params[:severity].present?
        scope = scope.where("event_type LIKE ?", "#{params[:prefix]}%") if params[:prefix].present?

        records, meta = paginate(scope)
        render json: {
          data: records.map do |e|
            {
              id: e.id,
              event_type: e.event_type,
              severity: e.severity,
              entity_type: e.entity_type,
              entity_id: e.entity_id,
              message: e.message,
              payload: e.payload,
              created_at: e.created_at.utc.iso8601
            }
          end,
          meta: meta
        }
      end
    end
  end
end
