class AuditEvent < ApplicationRecord
  SEVERITIES = %w[info warning error critical].freeze

  belongs_to :account, optional: true
  belongs_to :user, optional: true

  validates :event_type, presence: true
  validates :severity, presence: true, inclusion: { in: SEVERITIES }
  validates :message, presence: true

  scope :recent_first, -> { order(created_at: :desc, id: :desc) }
end
