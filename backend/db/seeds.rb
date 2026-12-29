# frozen_string_literal: true

puts "==> Seeding Meridian Paper Trading Platform (simulation only)..."

# 1. Demo User
demo_user = User.find_or_initialize_by(email: "demo@meridian.local")
if demo_user.new_record?
  demo_user.full_name = "Alex Rivera"
  demo_user.password = "DemoPass123!"
  demo_user.password_confirmation = "DemoPass123!"
  demo_user.save!
  puts "    Created demo user: demo@meridian.local / DemoPass123!"
else
  puts "    Demo user already exists: demo@meridian.local"
end

# 2. Ingest bundled historical/simulated OHLCV CSV datasets
provider = MarketData::LocalCsvProvider.new
provider.available_symbols.each do |sym|
  res = MarketData::IngestionService.new(provider: provider).ingest!(symbol: sym)
  puts "    Market data #{sym}: #{res[:total_fetched]} bars (#{res[:ingested]} inserted)"
end

# 3. Primary Paper Trading Account with balanced initial ledger funding
account = demo_user.accounts.find_or_initialize_by(name: "Alpha Quant Paper")
if account.new_record?
  account.currency = "USD"
  account.initial_cash = BigDecimal("100000.00")
  account.cash_balance = BigDecimal("0.00")
  account.default_slippage_bps = BigDecimal("5.0")
  account.default_fee_bps = BigDecimal("10.0")
  account.status = "active"
  account.save!
end

account.risk_setting || account.create_risk_setting!(
  max_position_size: BigDecimal("35000.00"),
  max_order_quantity: BigDecimal("500"),
  max_daily_loss: BigDecimal("5000.00"),
  max_portfolio_exposure: BigDecimal("0.90"),
  max_open_orders: 25,
  trading_enabled: true,
  kill_switch_active: false
)

Ledger::InitialFundingService.new(account).call!

# 4. Example Strategies (Moving Average Crossover + RSI)
ma_aapl = account.strategies.find_or_create_by!(name: "AAPL SMA 10/30 Trend") do |s|
  s.strategy_type = "moving_average_crossover"
  s.symbol = "AAPL"
  s.status = "active"
  s.configuration = { "short_window" => 10, "long_window" => 30, "order_quantity" => 25 }
end

ma_nvda = account.strategies.find_or_create_by!(name: "NVDA SMA 8/21 Momentum") do |s|
  s.strategy_type = "moving_average_crossover"
  s.symbol = "NVDA"
  s.status = "active"
  s.configuration = { "short_window" => 8, "long_window" => 21, "order_quantity" => 20 }
end

account.strategies.find_or_create_by!(name: "MSFT RSI-14 Mean Reversion") do |s|
  s.strategy_type = "rsi"
  s.symbol = "MSFT"
  s.status = "paused"
  s.configuration = { "period" => 14, "oversold_threshold" => 32, "overbought_threshold" => 68, "order_quantity" => 15 }
end

# 5. Realistic example orders & fills processed strictly through the Trading Engine + Double-Entry Ledger
seed_trades = [
  { key: "seed-buy-aapl-1", symbol: "AAPL", side: "BUY", type: "MARKET", qty: 40, strategy: ma_aapl, days_ago: 45 },
  { key: "seed-buy-msft-1", symbol: "MSFT", side: "BUY", type: "MARKET", qty: 20, strategy: nil, days_ago: 38 },
  { key: "seed-buy-nvda-1", symbol: "NVDA", side: "BUY", type: "MARKET", qty: 60, strategy: ma_nvda, days_ago: 28 },
  { key: "seed-buy-spy-1",  symbol: "SPY",  side: "BUY", type: "MARKET", qty: 20, strategy: nil, days_ago: 21 },
  { key: "seed-sell-aapl-1", symbol: "AAPL", side: "SELL", type: "MARKET", qty: 15, strategy: ma_aapl, days_ago: 12 },
  { key: "seed-sell-nvda-1", symbol: "NVDA", side: "SELL", type: "MARKET", qty: 20, strategy: ma_nvda, days_ago: 5 }
]

seed_trades.each do |t|
  next if account.orders.exists?(idempotency_key: t[:key])

  target_time = t[:days_ago].days.ago.utc
  bar = MarketDatum.latest_bar_for(t[:symbol], as_of: target_time) || MarketDatum.latest_bar_for(t[:symbol])
  next unless bar

  creation = Orders::CreationService.new(
    account: account,
    user: demo_user,
    params: {
      strategy_id: t[:strategy]&.id,
      symbol: t[:symbol],
      side: t[:side],
      order_type: t[:type],
      quantity: t[:qty],
      idempotency_key: t[:key]
    },
    reference_price: bar.close,
    as_of: bar.recorded_at,
    enqueue_execution: false
  ).call

  if creation.order&.open?
    Orders::ExecutionService.new(
      order: creation.order,
      market_price: bar.close,
      executed_at: bar.recorded_at,
      execution_key: "seed-exec:#{t[:key]}"
    ).call
    creation.order.update_columns(created_at: bar.recorded_at, updated_at: bar.recorded_at)
  end
end

# Add one pending LIMIT order so the Orders page shows an open cancellable order
unless account.orders.exists?(idempotency_key: "seed-limit-qqq-1")
  qqq_price = MarketDatum.latest_price_for("QQQ")
  if qqq_price
    limit_px = ApplicationRecord.round_price(qqq_price * BigDecimal("0.92"))
    Orders::CreationService.new(
      account: account,
      user: demo_user,
      params: {
        symbol: "QQQ",
        side: "BUY",
        order_type: "LIMIT",
        quantity: 10,
        limit_price: limit_px,
        idempotency_key: "seed-limit-qqq-1"
      },
      enqueue_execution: false
    ).call
  end
end

# 6. Initial passing Reconciliation Report
if account.reconciliation_reports.empty?
  report = Reconciliation::VerificationService.new(account: account, triggered_by: "seed").call!
  puts "    Reconciliation status: #{report.status.upcase} (#{report.checks_performed} checks, #{report.discrepancies_count} discrepancies)"
end

# 7. Example Historical Backtest Run
if account.backtest_runs.empty?
  bars = MarketDatum.for_symbol("NVDA").chronological
  if bars.size >= 60
    run = account.backtest_runs.create!(
      strategy: ma_nvda,
      strategy_type: "moving_average_crossover",
      symbol: "NVDA",
      start_date: bars.first.recorded_at.to_date,
      end_date: bars.last.recorded_at.to_date,
      initial_capital: BigDecimal("50000.00"),
      parameters: { "short_window" => 8, "long_window" => 21, "order_quantity" => 40 },
      slippage_bps: BigDecimal("5.0"),
      fee_bps: BigDecimal("10.0"),
      status: "pending"
    )
    Backtesting::RunService.new(run).call!
    puts "    Seeded backtest ##{run.id}: NVDA return #{run.metrics['total_return_pct']}%"
  end
end

puts "==> Seed complete! Cash balance: $#{account.reload.cash_balance.to_s('F')}"
