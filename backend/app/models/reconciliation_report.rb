class ReconciliationReport < ApplicationRecord
  STATUSES = %w[passed failed].freeze
  SEVERITIES = %w[none warning critical].freeze

  belongs_to :account

  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :severity, presence: true, inclusion: { in: SEVERITIES }
  validates :executed_at, presence: true

  scope :recent_first, -> { order(executed_at: :desc, id: :desc) }
end
