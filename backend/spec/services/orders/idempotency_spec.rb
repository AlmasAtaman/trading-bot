# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Order Idempotency and Concurrency", :truncation do
  let(:account) { create(:account, :funded, initial_cash: BigDecimal("100000.00")) }

  before do
    create(:market_datum, symbol: "AAPL", close: BigDecimal("200.00"))
  end

  it "returns the original order for repeated identical idempotency keys" do
    params = {
      symbol: "AAPL",
      side: "BUY",
      order_type: "MARKET",
      quantity: 10,
      idempotency_key: "unique-order-key-123"
    }

    first = Orders::CreationService.new(account: account, params: params, enqueue_execution: false).call
    second = Orders::CreationService.new(account: account, params: params, enqueue_execution: false).call

    expect(first.created).to be(true)
    expect(second.created).to be(false)
    expect(second.order.id).to eq(first.order.id)
    expect(account.orders.count).to eq(1)
  end

  it "creates exactly one order when multiple threads submit the same idempotency key simultaneously" do
    key = "concurrent-key-#{SecureRandom.hex(6)}"
    barrier = Queue.new
    results = []
    mutex = Mutex.new

    threads = 5.times.map do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          barrier.pop
          res = Orders::CreationService.new(
            account: account,
            params: { symbol: "AAPL", side: "BUY", order_type: "MARKET", quantity: 5, idempotency_key: key },
            enqueue_execution: false
          ).call
          mutex.synchronize { results << res }
        end
      end
    end

    5.times { barrier.push(:go) }
    threads.each(&:join)

    expect(account.orders.where(idempotency_key: key).count).to eq(1)
    expect(results.map { |r| r.order.id }.uniq.size).to eq(1)
  end

  it "does not duplicate fills or ledger entries when OrderExecutionJob is retried" do
    res = Orders::CreationService.new(
      account: account,
      params: { symbol: "AAPL", side: "BUY", order_type: "MARKET", quantity: 5, idempotency_key: "job-retry-1" },
      enqueue_execution: false
    ).call

    3.times { OrderExecutionJob.perform_now(res.order.id) }

    expect(res.order.reload.status).to eq("filled")
    expect(res.order.fills.count).to eq(1)
    expect(LedgerEntry.where(fill_id: res.order.fills.first.id).count).to eq(3)
  end
end
