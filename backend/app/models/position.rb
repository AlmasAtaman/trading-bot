class Position < ApplicationRecord
  belongs_to :account

  normalizes :symbol, with: ->(s) { s.strip.upcase }

  validates :symbol, presence: true, uniqueness: { scope: :account_id }
  validates :quantity, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :average_entry_price, presence: true, numericality: { greater_than_or_equal_to: 0 }

  scope :open_positions, -> { where("quantity > 0") }

  def cost_basis
    ApplicationRecord.round_money(ApplicationRecord.to_decimal(quantity) * ApplicationRecord.to_decimal(average_entry_price))
  end
end
