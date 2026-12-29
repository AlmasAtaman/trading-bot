class LedgerEntry < ApplicationRecord
  ACCOUNT_TYPES = %w[cash securities trading_fees realized_pnl equity_capital].freeze
  ENTRY_TYPES = %w[DEBIT CREDIT].freeze

  belongs_to :account
  belongs_to :fill, optional: true

  validates :transaction_id, presence: true
  validates :idempotency_key, presence: true, uniqueness: true
  validates :account_type, presence: true, inclusion: { in: ACCOUNT_TYPES }
  validates :entry_type, presence: true, inclusion: { in: ENTRY_TYPES }
  validates :amount, presence: true, numericality: { greater_than: 0 }
  validates :currency, presence: true, inclusion: { in: %w[USD] }

  before_update :prevent_mutation
  before_destroy :prevent_mutation

  scope :debits, -> { where(entry_type: "DEBIT") }
  scope :credits, -> { where(entry_type: "CREDIT") }
  scope :for_account_type, ->(type) { where(account_type: type) }
  scope :chronological, -> { order(created_at: :asc, id: :asc) }
  scope :recent_first, -> { order(created_at: :desc, id: :desc) }

  def readonly?
    persisted?
  end

  def debit_amount
    entry_type == "DEBIT" ? amount : BigDecimal("0")
  end

  def credit_amount
    entry_type == "CREDIT" ? amount : BigDecimal("0")
  end

  private

  def prevent_mutation
    raise ActiveRecord::ReadOnlyRecord, "Ledger entries are append-only and cannot be modified or deleted"
  end
end
