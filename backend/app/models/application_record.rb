class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  MONEY_SCALE = 4
  PRICE_SCALE = 6

  def self.to_decimal(value)
    return BigDecimal("0") if value.nil?
    return value if value.is_a?(BigDecimal)

    BigDecimal(value.to_s)
  end

  def self.round_money(value)
    to_decimal(value).round(MONEY_SCALE, :half_even)
  end

  def self.round_price(value)
    to_decimal(value).round(PRICE_SCALE, :half_even)
  end
end
