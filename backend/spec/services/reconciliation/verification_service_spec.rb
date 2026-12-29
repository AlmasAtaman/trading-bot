# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reconciliation::VerificationService do
  let(:account) { create(:account, :funded, initial_cash: BigDecimal("100000.00")) }

  before do
    res = Orders::CreationService.new(
      account: account,
      params: { symbol: "AAPL", side: "BUY", order_type: "MARKET", quantity: 10, idempotency_key: "recon-buy-1" },
      reference_price: BigDecimal("200.00"),
      enqueue_execution: false
    ).call
    Orders::ExecutionService.new(order: res.order, market_price: BigDecimal("200.00")).call
  end

  it "passes reconciliation for a healthy account" do
    report = described_class.new(account: account).call!

    expect(report.status).to eq("passed")
    expect(report.severity).to eq("none")
    expect(report.discrepancies_count).to eq(0)
    expect(report.checks_performed).to eq(7)
  end

  it "detects cash balance projection mismatch" do
    account.update_column(:cash_balance, BigDecimal("50000.00"))
    report = described_class.new(account: account).call!

    expect(report.status).to eq("failed")
    expect(report.discrepancies.map { |d| d["check"] }).to include("cash_balance_projection")
  end

  it "detects position quantity mismatch" do
    pos = account.positions.find_by!(symbol: "AAPL")
    pos.update_column(:quantity, BigDecimal("999"))

    report = described_class.new(account: account).call!
    expect(report.status).to eq("failed")
    expect(report.discrepancies.map { |d| d["check"] }).to include("position_quantities")
  end

  it "detects fills missing corresponding ledger postings" do
    order = create(:order, account: account, symbol: "MSFT", side: "BUY", status: "filled")
    Fill.create!(
      order: order,
      account: account,
      symbol: "MSFT",
      side: "BUY",
      quantity: BigDecimal("5"),
      execution_price: BigDecimal("400.00"),
      notional_value: BigDecimal("2000.00"),
      fee: BigDecimal("2.00"),
      slippage: BigDecimal("0"),
      realized_pnl: BigDecimal("0"),
      execution_key: "unposted-fill-1",
      executed_at: Time.now.utc
    )

    report = described_class.new(account: account).call!
    expect(report.status).to eq("failed")
    expect(report.discrepancies.map { |d| d["check"] }).to include("fill_ledger_coverage")
  end

  it "detects unbalanced ledger entries corrupted in a controlled test fixture" do
    entry = account.ledger_entries.first
    with_ledger_trigger_disabled do
      ActiveRecord::Base.connection.execute("UPDATE ledger_entries SET amount = amount + 42 WHERE id = #{entry.id}")
    end

    report = described_class.new(account: account).call!
    expect(report.status).to eq("failed")
    checks = report.discrepancies.map { |d| d["check"] }
    expect(checks).to include("trial_balance")
    expect(checks).to include("per_transaction_balance")
  end
end
