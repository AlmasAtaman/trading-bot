class Order < ApplicationRecord
  class InvalidTransitionError < StandardError; end

  SIDES = %w[BUY SELL].freeze
  ORDER_TYPES = %w[MARKET LIMIT].freeze
  STATUSES = %w[pending partially_filled filled cancelled rejected].freeze
  OPEN_STATUSES = %w[pending partially_filled].freeze
  TERMINAL_STATUSES = %w[filled cancelled rejected].freeze

  ALLOWED_TRANSITIONS = {
    "pending" => %w[partially_filled filled cancelled rejected],
    "partially_filled" => %w[partially_filled filled cancelled],
    "filled" => [],
    "cancelled" => [],
    "rejected" => []
  }.freeze

  belongs_to :account
  belongs_to :strategy, optional: true
  belongs_to :strategy_signal, optional: true
  has_many :fills, dependent: :restrict_with_error

  normalizes :symbol, with: ->(s) { s.strip.upcase }

  validates :symbol, presence: true, length: { maximum: 20 }
  validates :side, presence: true, inclusion: { in: SIDES }
  validates :order_type, presence: true, inclusion: { in: ORDER_TYPES }
  validates :quantity, presence: true, numericality: { greater_than: 0 }
  validates :filled_quantity, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :limit_price, presence: true, numericality: { greater_than: 0 }, if: :limit?
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :idempotency_key, presence: true, length: { maximum: 128 },
                              uniqueness: { scope: :account_id }
  validate :filled_quantity_within_quantity
  validate :validate_status_transition, on: :update

  scope :open_orders, -> { where(status: OPEN_STATUSES) }
  scope :pending_limit, -> { where(status: OPEN_STATUSES, order_type: "LIMIT") }
  scope :recent_first, -> { order(created_at: :desc, id: :desc) }

  def limit?
    order_type == "LIMIT"
  end

  def market?
    order_type == "MARKET"
  end

  def buy?
    side == "BUY"
  end

  def sell?
    side == "SELL"
  end

  def open?
    OPEN_STATUSES.include?(status)
  end

  def terminal?
    TERMINAL_STATUSES.include?(status)
  end

  def remaining_quantity
    (ApplicationRecord.to_decimal(quantity) - ApplicationRecord.to_decimal(filled_quantity)).round(PRICE_SCALE, :half_even)
  end

  def can_transition_to?(new_status)
    ALLOWED_TRANSITIONS.fetch(status, []).include?(new_status.to_s)
  end

  def transition_to!(new_status, **attrs)
    target = new_status.to_s
    unless can_transition_to?(target)
      raise InvalidTransitionError, "Cannot transition order ##{id} from '#{status}' to '#{target}'"
    end

    update!(attrs.merge(status: target))
  end

  private

  def filled_quantity_within_quantity
    return if filled_quantity.blank? || quantity.blank?

    errors.add(:filled_quantity, "cannot exceed order quantity") if filled_quantity > quantity
  end

  def validate_status_transition
    return unless will_save_change_to_status?

    old_status, new_status = status_change_to_be_saved
    allowed = ALLOWED_TRANSITIONS.fetch(old_status, [])
    return if allowed.include?(new_status)

    errors.add(:status, "invalid transition from '#{old_status}' to '#{new_status}'")
  end
end
