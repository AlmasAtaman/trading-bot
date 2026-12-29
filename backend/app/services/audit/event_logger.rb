# frozen_string_literal: true

module Audit
  class EventLogger
    def self.log!(event_type:, message:, account: nil, user: nil, entity: nil, severity: "info", payload: {})
      AuditEvent.create!(
        account: account,
        user: user || account&.user,
        event_type: event_type.to_s,
        severity: severity.to_s,
        entity_type: entity&.class&.name,
        entity_id: entity&.id,
        message: message,
        payload: payload,
        created_at: Time.now.utc
      )
    end
  end
end
