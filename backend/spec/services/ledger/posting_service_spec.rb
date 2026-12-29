# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ledger::PostingService do
  let(:account) { create(:account, :funded, initial_cash: BigDecimal("100000.00")) }
  let(:order) { create(:order, account: account, symbol: "AAPL", side: "BUY", quantity: BigDecimal("10")) }

  def build_buy_fill(qty: "10", price: "200.00", fee: "2.00")
    q = BigDecimal(qty)
    p = BigDecimal(price)
    Fill.create!(
      order: order,
      account: account,
      symbol: "AAPL",
      side: "BUY",
      quantity: q,
      execution_price: p,
      notional_value: q * p,
      fee: BigDecimal(fee),
      slippage: BigDecimal("1.00"),
      realized_pnl: BigDecimal("0"),
      execution_key: "exec-#{SecureRandom.hex(6)}",
      executed_at: Time.now.utc
    )
  end

  it "posts balanced debit and credit entries for BUY fills" do
    fill = build_buy_fill(qty: "10", price: "200.00", fee: "2.00")
    tx_id = described_class.new(fill: fill).call!

    entries = LedgerEntry.where(transaction_id: tx_id)
    debits = entries.where(entry_type: "DEBIT").sum(:amount)
    credits = entries.where(entry_type: "CREDIT").sum(:amount)

    expect(debits).to eq(BigDecimal("2002.00"))
    expect(credits).to eq(BigDecimal("2002.00"))
    expect(account.reload.cash_balance).to eq(BigDecimal("97998.00"))
  end

  it "posts balanced entries with realized gain and loss on SELL fills" do
    buy_fill = build_buy_fill(qty: "10", price: "200.00", fee: "2.00")
    described_class.new(fill: buy_fill).call!

    sell_order = create(:order, account: account, symbol: "AAPL", side: "SELL", quantity: BigDecimal("10"))
    sell_fill = Fill.create!(
      order: sell_order,
      account: account,
      symbol: "AAPL",
      side: "SELL",
      quantity: BigDecimal("10"),
      execution_price: BigDecimal("250.00"),
      notional_value: BigDecimal("2500.00"),
      fee: BigDecimal("2.50"),
      slippage: BigDecimal("0.50"),
      realized_pnl: BigDecimal("500.00"),
      execution_key: "exec-sell-#{SecureRandom.hex(6)}",
      executed_at: Time.now.utc
    )

    tx_id = described_class.new(fill: sell_fill, cost_basis: BigDecimal("2000.00")).call!
    entries = LedgerEntry.where(transaction_id: tx_id)

    expect(entries.where(entry_type: "DEBIT").sum(:amount)).to eq(entries.where(entry_type: "CREDIT").sum(:amount))
    expect(entries.find_by(account_type: "realized_pnl", entry_type: "CREDIT").amount).to eq(BigDecimal("500.00"))

    summary = Ledger::BalanceCalculator.new(account).call
    expect(summary[:balanced]).to be(true)
    expect(summary[:cash]).to eq(BigDecimal("100495.50"))
  end

  it "prevents duplicate ledger posting for the same fill" do
    fill = build_buy_fill
    tx1 = described_class.new(fill: fill).call!
    tx2 = described_class.new(fill: fill).call!

    expect(tx2).to eq(tx1)
    expect(LedgerEntry.where(fill_id: fill.id).count).to eq(3)
  end

  it "rolls back the entire transaction if posting fails with insufficient cash" do
    fill = build_buy_fill(qty: "1000", price: "200.00", fee: "200.00")

    expect {
      described_class.new(fill: fill).call!
    }.to raise_error(Ledger::PostingService::InsufficientCashError)

    expect(LedgerEntry.where(fill_id: fill.id)).to be_empty
    expect(account.reload.cash_balance).to eq(BigDecimal("100000.00"))
  end

  it "forbids updating or deleting posted ledger entries at both model and DB layers" do
    entry = account.ledger_entries.first

    expect { entry.update!(amount: BigDecimal("999.00")) }.to raise_error(ActiveRecord::ReadOnlyRecord)
    expect { entry.destroy! }.to raise_error(ActiveRecord::ReadOnlyRecord)

    expect {
      ActiveRecord::Base.transaction(requires_new: true) do
        ActiveRecord::Base.connection.execute("UPDATE ledger_entries SET amount = 1 WHERE id = #{entry.id}")
      end
    }.to raise_error(ActiveRecord::StatementInvalid, /append-only/)

    expect {
      ActiveRecord::Base.transaction(requires_new: true) do
        ActiveRecord::Base.connection.execute("DELETE FROM ledger_entries WHERE id = #{entry.id}")
      end
    }.to raise_error(ActiveRecord::StatementInvalid, /append-only/)
  end

  it "creates balanced compensating reversal entries instead of mutating originals" do
    fill = build_buy_fill
    tx_id = described_class.new(fill: fill).call!
    reversal_tx_id = Ledger::ReversalService.new(transaction_id: tx_id, reason: "Test adjustment").call!

    expect(reversal_tx_id).not_to eq(tx_id)
    summary = Ledger::BalanceCalculator.new(account).call
    expect(summary[:balanced]).to be(true)
    expect(summary[:cash]).to eq(BigDecimal("100000.00"))
    expect(summary[:securities_cost]).to eq(BigDecimal("0"))
  end
end
