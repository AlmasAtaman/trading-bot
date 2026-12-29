class RiskSetting < ApplicationRecord
  belongs_to :account

  validates :max_position_size, presence: true, numericality: { greater_than: 0 }
  validates :max_order_quantity, presence: true, numericality: { greater_than: 0 }
  validates :max_daily_loss, presence: true, numericality: { greater_than: 0 }
  validates :max_portfolio_exposure, presence: true, numericality: { greater_than: 0, less_than_or_equal_to: 1 }
  validates :max_open_orders, presence: true, numericality: { only_integer: true, greater_than: 0 }
end
