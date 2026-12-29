class Account < ApplicationRecord
  STATUSES = %w[active suspended closed].freeze

  belongs_to :user
  has_one :risk_setting, dependent: :destroy
  has_many :strategies, dependent: :destroy
  has_many :strategy_signals, dependent: :destroy
  has_many :orders, dependent: :destroy
  has_many :fills, dependent: :destroy
  has_many :ledger_entries, dependent: :restrict_with_error
  has_many :positions, dependent: :destroy
  has_many :reconciliation_reports, dependent: :destroy
  has_many :backtest_runs, dependent: :destroy
  has_many :audit_events, dependent: :destroy

  validates :name, presence: true, length: { minimum: 2, maximum: 80 }
  validates :currency, presence: true, inclusion: { in: %w[USD] }
  validates :initial_cash, presence: true, numericality: { greater_than: 0 }
  validates :cash_balance, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :default_slippage_bps, numericality: { greater_than_or_equal_to: 0, less_than: 500 }
  validates :default_fee_bps, numericality: { greater_than_or_equal_to: 0, less_than: 500 }
  validates :status, presence: true, inclusion: { in: STATUSES }

  scope :active, -> { where(status: "active") }

  def active?
    status == "active"
  end

  def trading_allowed?
    active? && risk_setting&.trading_enabled? && !risk_setting&.kill_switch_active?
  end
end
