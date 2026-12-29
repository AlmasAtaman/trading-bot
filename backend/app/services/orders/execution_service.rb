# frozen_string_literal: true

module Orders
  # Simulated order execution engine supporting MARKET and LIMIT orders,
  # partial fills, configurable slippage (bps), and commission fees (bps).
  class ExecutionService
    Result = Data.define(:executed, :fill, :status, :reason)

    def initialize(order:, market_price: nil, executed_at: nil, fill_ratio: BigDecimal("1"),
                   slippage_bps: nil, fee_bps: nil, execution_key: nil)
      @order = order
      @account = order.account
      @explicit_market_price = market_price
      @executed_at = executed_at || Time.now.utc
      @fill_ratio = ApplicationRecord.to_decimal(fill_ratio)
      @slippage_bps = slippage_bps
      @fee_bps = fee_bps
      @execution_key = execution_key
    end

    def call
      return Result.new(executed: false, fill: nil, status: @order.status, reason: "Order is not open") unless @order.open?

      market_price = resolve_market_price
      if market_price <= 0
        return Result.new(executed: false, fill: nil, status: @order.status, reason: "No market price available for #{@order.symbol}")
      end

      unless eligible_for_fill?(market_price)
        return Result.new(executed: false, fill: nil, status: @order.status, reason: "Limit price condition not met (market=#{market_price.to_s('F')}, limit=#{@order.limit_price&.to_s('F')})")
      end

      # Re-check kill switch right before executing simulated fill
      risk = @account.risk_setting
      if risk&.kill_switch_active? || !risk&.trading_enabled?
        return reject_order!("Execution blocked: trading halted or kill switch active")
      end

      fill_qty = compute_fill_quantity
      pricing = compute_pricing(market_price, fill_qty)
      key = @execution_key.presence || "order:#{@order.id}:fill:#{@order.fills.count + 1}"

      fill_result = Fills::ProcessingService.new(
        order: @order,
        quantity: fill_qty,
        execution_price: pricing[:execution_price],
        fee: pricing[:fee],
        slippage: pricing[:slippage],
        execution_key: key,
        executed_at: @executed_at
      ).call!

      Result.new(executed: true, fill: fill_result.fill, status: @order.reload.status, reason: nil)
    rescue Ledger::PostingService::InsufficientCashError,
           Positions::UpdaterService::InsufficientSharesError => e
      reject_order!(e.message)
    end

    def self.compute_slippage_and_fee(side:, market_price:, quantity:, slippage_bps:, fee_bps:, order_type:)
      mp = ApplicationRecord.to_decimal(market_price)
      qty = ApplicationRecord.to_decimal(quantity)
      s_bps = order_type == "MARKET" ? ApplicationRecord.to_decimal(slippage_bps) : BigDecimal("0")
      f_bps = ApplicationRecord.to_decimal(fee_bps)

      slippage_per_share = mp * (s_bps / 10_000)
      exec_price = side == "BUY" ? (mp + slippage_per_share) : (mp - slippage_per_share)
      exec_price = ApplicationRecord.round_price(exec_price)
      notional = ApplicationRecord.round_money(qty * exec_price)
      total_slippage = ApplicationRecord.round_money(qty * slippage_per_share)
      fee = ApplicationRecord.round_money(notional * (f_bps / 10_000))

      {
        execution_price: exec_price,
        notional_value: notional,
        slippage: total_slippage,
        fee: fee
      }
    end

    private

    def resolve_market_price
      return ApplicationRecord.to_decimal(@explicit_market_price) if @explicit_market_price.present?

      ApplicationRecord.to_decimal(MarketDatum.latest_price_for(@order.symbol, as_of: @executed_at) || 0)
    end

    def eligible_for_fill?(market_price)
      return true if @order.market?

      limit = ApplicationRecord.to_decimal(@order.limit_price)
      if @order.buy?
        market_price <= limit
      else
        market_price >= limit
      end
    end

    def compute_fill_quantity
      remaining = @order.remaining_quantity
      ratio = @fill_ratio.clamp(BigDecimal("0.01"), BigDecimal("1"))
      return remaining if ratio >= BigDecimal("1")

      qty = ApplicationRecord.round_price(remaining * ratio)
      qty.positive? ? qty : remaining
    end

    def compute_pricing(market_price, fill_qty)
      s_bps = @slippage_bps.nil? ? @account.default_slippage_bps : @slippage_bps
      f_bps = @fee_bps.nil? ? @account.default_fee_bps : @fee_bps

      self.class.compute_slippage_and_fee(
        side: @order.side,
        market_price: market_price,
        quantity: fill_qty,
        slippage_bps: s_bps,
        fee_bps: f_bps,
        order_type: @order.order_type
      )
    end

    def reject_order!(reason)
      ActiveRecord::Base.transaction do
        @order.lock!
        if @order.status == "pending"
          @order.transition_to!("rejected", rejection_reason: reason)
        end
        Audit::EventLogger.log!(
          account: @account,
          entity: @order,
          event_type: "order.execution_rejected",
          severity: "warning",
          message: "Order ##{@order.id} execution rejected: #{reason}"
        )
      end
      Result.new(executed: false, fill: nil, status: @order.reload.status, reason: reason)
    end
  end
end
