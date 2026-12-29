class Fill < ApplicationRecord
  belongs_to :order
  belongs_to :account
  has_many :ledger_entries, dependent: :restrict_with_error

  normalizes :symbol, with: ->(s) { s.strip.upcase }

  validates :symbol, presence: true
  validates :side, presence: true, inclusion: { in: Order::SIDES }
  validates :quantity, presence: true, numericality: { greater_than: 0 }
  validates :execution_price, presence: true, numericality: { greater_than: 0 }
  validates :notional_value, presence: true, numericality: { greater_than: 0 }
  validates :fee, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :slippage, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :execution_key, presence: true, uniqueness: true
  validates :executed_at, presence: true

  scope :recent_first, -> { order(executed_at: :desc, id: :desc) }
  scope :chronological, -> { order(executed_at: :asc, id: :asc) }
end
