# frozen_string_literal: true

require "rails_helper"

RSpec.describe Risk::ValidationService do
  let(:account) { create(:account, :funded, initial_cash: BigDecimal("100000.00")) }

  before do
    account.risk_setting.update!(
      max_position_size: BigDecimal("10000.00"),
      max_order_quantity: BigDecimal("100"),
      max_daily_loss: BigDecimal("1000.00"),
      max_portfolio_exposure: BigDecimal("0.90"),
      max_open_orders: 5
    )
    create(:market_datum, symbol: "AAPL", close: BigDecimal("200.00"))
  end

  it "rejects orders exceeding max position size and creates an audit event" do
    res = Orders::CreationService.new(
      account: account,
      params: { symbol: "AAPL", side: "BUY", order_type: "MARKET", quantity: 60, idempotency_key: "risk-pos-1" },
      enqueue_execution: false
    ).call

    expect(res.rejected).to be(true)
    expect(res.order.status).to eq("rejected")
    expect(res.error).to match(/max position size/i)
    expect(account.audit_events.where(event_type: "risk.order_rejected")).to exist
  end

  it "blocks trading when kill switch is active" do
    account.risk_setting.update!(kill_switch_active: true, trading_enabled: false, kill_switch_reason: "Emergency halt")

    res = Orders::CreationService.new(
      account: account,
      params: { symbol: "AAPL", side: "BUY", order_type: "MARKET", quantity: 5, idempotency_key: "risk-kill-1" },
      enqueue_execution: false
    ).call

    expect(res.rejected).to be(true)
    expect(res.error).to match(/kill switch/i)
  end

  it "blocks new orders once daily loss limit is breached" do
    order = create(:order, account: account, symbol: "AAPL", side: "SELL", status: "filled")
    Fill.create!(
      order: order,
      account: account,
      symbol: "AAPL",
      side: "SELL",
      quantity: BigDecimal("10"),
      execution_price: BigDecimal("100.00"),
      notional_value: BigDecimal("1000.00"),
      fee: BigDecimal("10.00"),
      slippage: BigDecimal("0"),
      realized_pnl: BigDecimal("-1200.00"),
      execution_key: "loss-fill-1",
      executed_at: Time.now.utc
    )

    res = Orders::CreationService.new(
      account: account,
      params: { symbol: "AAPL", side: "BUY", order_type: "MARKET", quantity: 5, idempotency_key: "risk-loss-1" },
      enqueue_execution: false
    ).call

    expect(res.rejected).to be(true)
    expect(res.error).to match(/daily loss/i)
  end

  it "counts pending buys in other symbols toward portfolio exposure" do
    account.risk_setting.update!(max_portfolio_exposure: BigDecimal("0.10"))
    create(:market_datum, symbol: "MSFT", close: BigDecimal("200.00"))
    results = %w[AAPL MSFT].map do |symbol|
      Orders::CreationService.new(
        account: account,
        params: { symbol: symbol, side: "BUY", order_type: "MARKET", quantity: 30, idempotency_key: "exposure-#{symbol}" },
        enqueue_execution: false
      ).call
    end

    expect(results.map(&:rejected)).to eq([ false, true ])
    expect(results.last.error).to match(/exposure/i)
  end

  it "does not let pending sells commit the same shares twice" do
    Position.create!(account: account, updated_at: Time.now.utc, symbol: "AAPL", quantity: BigDecimal("10"), average_entry_price: BigDecimal("200"))
    results = 2.times.map do |i|
      Orders::CreationService.new(
        account: account,
        params: { symbol: "AAPL", side: "SELL", order_type: "LIMIT", limit_price: "250", quantity: 8, idempotency_key: "sell-#{i}" },
        enqueue_execution: false
      ).call
    end

    expect(results.map(&:rejected)).to eq([ false, true ])
    expect(results.last.error).to match(/only 2.0 available/)
  end

  it "prevents concurrent submissions from bypassing max position size", :truncation do
    # Two threads each request $6,000 against a $10,000 max position size limit.
    # Row-level locking on Account guarantees only ONE can pass.
    barrier = Queue.new
    outcomes = []
    mutex = Mutex.new

    threads = 2.times.map do |i|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          barrier.pop
          res = Orders::CreationService.new(
            account: account,
            params: { symbol: "AAPL", side: "BUY", order_type: "MARKET", quantity: 30, idempotency_key: "race-pos-#{i}" },
            enqueue_execution: false
          ).call
          mutex.synchronize { outcomes << res }
        end
      end
    end

    2.times { barrier.push(:go) }
    threads.each(&:join)

    # First order ($6,000) succeeds; second order ($6,000) brings projected exposure
    # to $12,000 > $10,000 max position size and MUST be rejected.
    expect(outcomes.count { |o| !o.rejected }).to eq(1)
    expect(outcomes.count { |o| o.rejected }).to eq(1)
    expect(account.orders.where(status: "pending").count).to eq(1)
    expect(account.orders.where(status: "rejected").count).to eq(1)
  end
end
