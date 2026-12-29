FactoryBot.define do
  factory :user do
    sequence(:email) { |n| "trader#{n}@meridian.test" }
    full_name { "Test Trader" }
    password { "Password123!" }
    password_confirmation { "Password123!" }
  end

  factory :account do
    association :user
    sequence(:name) { |n| "Paper Account #{n}" }
    currency { "USD" }
    initial_cash { BigDecimal("100000.00") }
    cash_balance { BigDecimal("0.00") }
    default_slippage_bps { BigDecimal("5.0") }
    default_fee_bps { BigDecimal("10.0") }
    status { "active" }

    trait :funded do
      after(:create) do |account|
        account.risk_setting || create(:risk_setting, account: account)
        Ledger::InitialFundingService.new(account).call!
        account.reload
      end
    end
  end

  factory :risk_setting do
    association :account
    max_position_size { BigDecimal("50000.00") }
    max_order_quantity { BigDecimal("1000") }
    max_daily_loss { BigDecimal("5000.00") }
    max_portfolio_exposure { BigDecimal("0.95") }
    max_open_orders { 20 }
    trading_enabled { true }
    kill_switch_active { false }
  end

  factory :market_datum do
    symbol { "AAPL" }
    timeframe { "1d" }
    open { BigDecimal("190.00") }
    high { BigDecimal("192.00") }
    low { BigDecimal("188.00") }
    close { BigDecimal("191.00") }
    volume { BigDecimal("1000000") }
    sequence(:recorded_at) { |n| Time.utc(2026, 1, 1, 21, 0, 0) + n.days }
    source { "local_csv" }
    is_simulated { true }
  end

  factory :strategy do
    association :account, :funded
    name { "SMA Crossover Strategy" }
    strategy_type { "moving_average_crossover" }
    symbol { "AAPL" }
    status { "active" }
    configuration { { "short_window" => 5, "long_window" => 10, "order_quantity" => 10 } }
  end

  factory :order do
    association :account, :funded
    symbol { "AAPL" }
    side { "BUY" }
    order_type { "MARKET" }
    quantity { BigDecimal("10") }
    filled_quantity { BigDecimal("0") }
    status { "pending" }
    sequence(:idempotency_key) { |n| "idem-key-#{n}-#{SecureRandom.hex(4)}" }
  end
end
