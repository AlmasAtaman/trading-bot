# frozen_string_literal: true

require "rails_helper"

RSpec.describe Portfolio::ValuationService do
  include ActiveSupport::Testing::TimeHelpers

  let(:account) { create(:account, :funded, default_slippage_bps: 0, default_fee_bps: 10) }

  def buy(quantity, price, at)
    order = create(:order, account: account, symbol: "AAPL", side: "BUY", quantity: quantity)
    Orders::ExecutionService.new(order: order, market_price: BigDecimal(price), executed_at: at).call
  end

  it "includes price moves on held shares and today's trades and fees in the daily return" do
    travel_to Time.utc(2026, 3, 10, 22) do
      create(:market_datum, symbol: "AAPL", close: 100, high: 200, low: 50, recorded_at: Time.utc(2026, 3, 9, 21))
      buy(10, "100", Time.utc(2026, 3, 9, 21))
      expect(described_class.new(account).call[:daily_pnl]).to eq("0.0")

      create(:market_datum, symbol: "AAPL", close: 110, high: 200, low: 50, recorded_at: Time.utc(2026, 3, 10, 21))
      buy(5, "108", Time.utc(2026, 3, 10, 21, 30))

      # 10 held * +10, plus 5 bought at 108 now worth 110, less a 0.54 fee
      result = described_class.new(account).call
      expect(BigDecimal(result[:daily_pnl])).to eq(BigDecimal("109.46"))
      expect(BigDecimal(result[:daily_return_pct])).to eq((BigDecimal("109.46") / BigDecimal("99999") * 100).round(4))
    end
  end
end
