class MarketDatum < ApplicationRecord
  self.table_name = "market_data"

  TIMEFRAMES = %w[1d 1h 15m 5m 1m].freeze

  normalizes :symbol, with: ->(s) { s.strip.upcase }

  validates :symbol, presence: true, length: { maximum: 20 }
  validates :timeframe, presence: true, inclusion: { in: TIMEFRAMES }
  validates :open, :high, :low, :close, presence: true, numericality: { greater_than: 0 }
  validates :volume, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :recorded_at, presence: true
  validates :recorded_at, uniqueness: { scope: %i[symbol timeframe] }
  validate :high_at_least_low

  scope :for_symbol, ->(symbol) { where(symbol: symbol.to_s.strip.upcase) }
  scope :chronological, -> { order(recorded_at: :asc) }
  scope :up_to, ->(timestamp) { where("recorded_at <= ?", timestamp) }

  def self.latest_price_for(symbol, timeframe: "1d", as_of: nil)
    scope = for_symbol(symbol).where(timeframe: timeframe)
    scope = scope.up_to(as_of) if as_of.present?
    scope.order(recorded_at: :desc).pick(:close)
  end

  def self.latest_bar_for(symbol, timeframe: "1d", as_of: nil)
    scope = for_symbol(symbol).where(timeframe: timeframe)
    scope = scope.up_to(as_of) if as_of.present?
    scope.order(recorded_at: :desc).first
  end

  private

  def high_at_least_low
    return if high.blank? || low.blank?

    errors.add(:high, "must be greater than or equal to low") if high < low
  end
end
