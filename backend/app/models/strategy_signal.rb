class StrategySignal < ApplicationRecord
  SIGNAL_TYPES = %w[BUY SELL].freeze
  STATUSES = %w[generated ordered rejected skipped].freeze

  belongs_to :strategy
  belongs_to :account
  belongs_to :market_datum, optional: true
  has_one :order, dependent: :nullify

  normalizes :symbol, with: ->(s) { s.strip.upcase }

  validates :symbol, presence: true
  validates :signal_type, presence: true, inclusion: { in: SIGNAL_TYPES }
  validates :price, presence: true, numericality: { greater_than: 0 }
  validates :market_timestamp, presence: true
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :signal_type, uniqueness: { scope: %i[strategy_id market_timestamp] }
end
