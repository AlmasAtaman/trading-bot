class BacktestRun < ApplicationRecord
  STATUSES = %w[pending running completed failed].freeze

  belongs_to :account
  belongs_to :strategy, optional: true

  normalizes :symbol, with: ->(s) { s.strip.upcase }

  validates :strategy_type, presence: true, inclusion: { in: Strategy::STRATEGY_TYPES }
  validates :symbol, presence: true
  validates :start_date, :end_date, presence: true
  validates :initial_capital, presence: true, numericality: { greater_than: 0 }
  validates :slippage_bps, numericality: { greater_than_or_equal_to: 0 }
  validates :fee_bps, numericality: { greater_than_or_equal_to: 0 }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validate :end_date_after_start_date

  scope :recent_first, -> { order(created_at: :desc, id: :desc) }

  private

  def end_date_after_start_date
    return if start_date.blank? || end_date.blank?

    errors.add(:end_date, "must be on or after start_date") if end_date < start_date
  end
end
