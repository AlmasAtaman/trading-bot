# frozen_string_literal: true

require "rails_helper"

RSpec.describe Orders::ExecutionService do
  let(:account) { create(:account, :funded, initial_cash: BigDecimal("100000.00"), default_slippage_bps: BigDecimal("10"), default_fee_bps: BigDecimal("20")) }

  it "executes MARKET BUY orders with slippage and fees applied using BigDecimal" do
    res = Orders::CreationService.new(
      account: account,
      params: { symbol: "AAPL", side: "BUY", order_type: "MARKET", quantity: 10, idempotency_key: "mkt-1" },
      reference_price: BigDecimal("100.00"),
      enqueue_execution: false
    ).call

    exec = described_class.new(order: res.order, market_price: BigDecimal("100.00")).call

    expect(exec.executed).to be(true)
    expect(exec.fill.execution_price).to eq(BigDecimal("100.10")) # +10 bps slippage
    expect(exec.fill.notional_value).to eq(BigDecimal("1001.00"))
    expect(exec.fill.slippage).to eq(BigDecimal("1.00"))
    expect(exec.fill.fee).to eq(BigDecimal("2.0020")) # 20 bps of 1001.00
    expect(res.order.reload.status).to eq("filled")
  end

  it "executes LIMIT BUY orders only when market price <= limit price" do
    res = Orders::CreationService.new(
      account: account,
      params: { symbol: "AAPL", side: "BUY", order_type: "LIMIT", quantity: 10, limit_price: BigDecimal("195.00"), idempotency_key: "lim-1" },
      reference_price: BigDecimal("200.00"),
      enqueue_execution: false
    ).call

    blocked = described_class.new(order: res.order, market_price: BigDecimal("200.00")).call
    expect(blocked.executed).to be(false)
    expect(res.order.reload.status).to eq("pending")

    filled = described_class.new(order: res.order, market_price: BigDecimal("194.50")).call
    expect(filled.executed).to be(true)
    expect(res.order.reload.status).to eq("filled")
    expect(filled.fill.slippage).to eq(BigDecimal("0"))
  end

  it "supports partial fills across multiple executions" do
    res = Orders::CreationService.new(
      account: account,
      params: { symbol: "AAPL", side: "BUY", order_type: "MARKET", quantity: 10, idempotency_key: "part-1" },
      reference_price: BigDecimal("100.00"),
      enqueue_execution: false
    ).call

    first = described_class.new(order: res.order, market_price: BigDecimal("100.00"), fill_ratio: BigDecimal("0.4"), execution_key: "p1").call
    expect(first.executed).to be(true)
    expect(res.order.reload.status).to eq("partially_filled")
    expect(res.order.filled_quantity).to eq(BigDecimal("4"))

    second = described_class.new(order: res.order, market_price: BigDecimal("101.00"), fill_ratio: BigDecimal("1"), execution_key: "p2").call
    expect(second.executed).to be(true)
    expect(res.order.reload.status).to eq("filled")
    expect(res.order.fills.count).to eq(2)
  end

  it "rejects invalid order state transitions" do
    order = create(:order, account: account, status: "cancelled")
    expect {
      order.transition_to!("filled")
    }.to raise_error(Order::InvalidTransitionError)
  end
end
