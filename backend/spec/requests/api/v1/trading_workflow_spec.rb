# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Trading API End-to-End Workflow", type: :request do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  let(:account) { create(:account, :funded, user: user, initial_cash: BigDecimal("100000.00")) }
  let(:headers) { { "Authorization" => "Bearer #{Auth::TokenService.encode(user)}", "CONTENT_TYPE" => "application/json" } }

  before do
    create(:market_datum, symbol: "AAPL", close: BigDecimal("200.00"))
  end

  it "executes full order -> fill -> double-entry ledger -> reconciliation flow" do
    post "/api/v1/accounts/#{account.id}/orders",
         params: {
           symbol: "AAPL",
           side: "BUY",
           order_type: "MARKET",
           quantity: 10,
           execute_immediately: true
         }.to_json,
         headers: headers.merge("Idempotency-Key" => "api-e2e-order-1")

    expect(response).to have_http_status(:created)
    body = JSON.parse(response.body)
    expect(body.dig("data", "status")).to eq("filled")

    # Replaying with same Idempotency-Key returns original order
    post "/api/v1/accounts/#{account.id}/orders",
         params: {
           symbol: "AAPL",
           side: "BUY",
           order_type: "MARKET",
           quantity: 10
         }.to_json,
         headers: headers.merge("Idempotency-Key" => "api-e2e-order-1")

    expect(response).to have_http_status(:ok)
    replay = JSON.parse(response.body)
    expect(replay["idempotent_replay"]).to be(true)
    expect(replay.dig("data", "id")).to eq(body.dig("data", "id"))

    # Run reconciliation
    post "/api/v1/accounts/#{account.id}/reconciliations", headers: headers
    expect(response).to have_http_status(:created)
    recon = JSON.parse(response.body)
    expect(recon.dig("data", "status")).to eq("passed")
  end

  it "prevents accessing another user's trading account" do
    other_account = create(:account, :funded, user: other_user)
    get "/api/v1/accounts/#{other_account.id}/portfolio", headers: headers
    expect(response).to have_http_status(:not_found)
  end

  it "ignores a client-supplied execution price" do
    order = create(:order, account: account, symbol: "AAPL", side: "BUY", quantity: BigDecimal("1"))
    post "/api/v1/accounts/#{account.id}/orders/#{order.id}/execute", params: { market_price: "0.01" }.to_json, headers: headers

    expect(response).to have_http_status(:ok)
    expect(order.fills.first.execution_price).to be >= BigDecimal("200")
  end

  it "rejects orders and backtests that reference another user's strategy" do
    foreign = create(:strategy, account: create(:account, :funded, user: other_user))
    post "/api/v1/accounts/#{account.id}/orders",
         params: { symbol: "AAPL", side: "BUY", quantity: 1, strategy_id: foreign.id }.to_json,
         headers: headers.merge("Idempotency-Key" => "foreign-strategy")
    expect(response).to have_http_status(:not_found)

    post "/api/v1/accounts/#{account.id}/backtests",
         params: { symbol: "AAPL", strategy_type: "rsi", strategy_id: foreign.id }.to_json, headers: headers
    expect(response).to have_http_status(:not_found)
    expect(account.orders.count + account.backtest_runs.count).to eq(0)
  end

  it "lists strategies with their trading performance" do
    strategy = create(:strategy, account: account)
    { "BUY" => "200", "SELL" => "210" }.each do |side, price|
      order = create(:order, account: account, strategy: strategy, side: side, quantity: 2)
      Orders::ExecutionService.new(order: order, market_price: BigDecimal(price), slippage_bps: 0).call
    end

    get "/api/v1/accounts/#{account.id}/strategies", headers: headers
    performance = JSON.parse(response.body).dig("data", 0, "performance")
    expect(performance).to include("realized_pnl" => "20.0", "winning_trades" => 1, "losing_trades" => 0, "win_rate_pct" => "100.0")
  end

  it "requires authentication for protected endpoints" do
    get "/api/v1/accounts"
    expect(response).to have_http_status(:unauthorized)
  end
end
