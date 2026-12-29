class Strategy < ApplicationRecord
  STRATEGY_TYPES = %w[moving_average_crossover rsi].freeze
  STATUSES = %w[active paused archived].freeze

  belongs_to :account
  has_many :strategy_signals, dependent: :destroy
  has_many :orders, dependent: :nullify
  has_many :backtest_runs, dependent: :nullify

  normalizes :symbol, with: ->(s) { s.strip.upcase }

  validates :name, presence: true, length: { minimum: 2, maximum: 100 }
  validates :strategy_type, presence: true, inclusion: { in: STRATEGY_TYPES }
  validates :symbol, presence: true, length: { maximum: 20 }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validate :valid_configuration

  scope :active, -> { where(status: "active") }

  def active?
    status == "active"
  end

  def config_value(key, default = nil)
    (configuration || {}).fetch(key.to_s, default)
  end

  private

  def valid_configuration
    return unless strategy_type.present?

    klass = Strategies::Registry.resolve(strategy_type)
    validation_errors = klass.validate_config(configuration || {})
    validation_errors.each { |err| errors.add(:configuration, err) }
  rescue ArgumentError => e
    errors.add(:strategy_type, e.message)
  end
end
