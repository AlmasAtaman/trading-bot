# frozen_string_literal: true

module Risk
  # Server-side risk validation engine.
  # Designed to execute inside a transaction holding a row lock on the Account
  # so concurrent order submissions cannot bypass risk limits.
  class ValidationService
    Result = Data.define(:allowed, :reason, :code)

    def initialize(account:, symbol:, side:, order_type:, quantity:, reference_price:, limit_price: nil, as_of: nil)
      @account = account
      @symbol = symbol.to_s.strip.upcase
      @side = side.to_s.upcase
      @order_type = order_type.to_s.upcase
      @quantity = ApplicationRecord.to_decimal(quantity)
      @reference_price = ApplicationRecord.to_decimal(reference_price)
      @limit_price = limit_price ? ApplicationRecord.to_decimal(limit_price) : nil
      @as_of = as_of || Time.now.utc
    end

    def call
      risk = @account.risk_setting
      return deny("ACCOUNT_INACTIVE", "Trading account is not active") unless @account.active?
      return deny("MISSING_RISK_SETTINGS", "Risk settings are not configured") unless risk
      if risk.kill_switch_active?
        suffix = risk.kill_switch_reason.present? ? " (#{risk.kill_switch_reason})" : ""
        return deny("KILL_SWITCH_ACTIVE", "Trading halted: kill switch is active#{suffix}")
      end
      return deny("TRADING_DISABLED", "Trading is currently disabled for this account") unless risk.trading_enabled?

      if @quantity <= 0
        return deny("INVALID_QUANTITY", "Order quantity must be positive")
      end

      effective_price = (@order_type == "LIMIT" && @limit_price&.positive?) ? @limit_price : @reference_price
      if effective_price <= 0
        return deny("NO_MARKET_PRICE", "No valid market price available for #{@symbol}")
      end

      # 1. Max order quantity
      if @quantity > ApplicationRecord.to_decimal(risk.max_order_quantity)
        return deny("MAX_ORDER_QUANTITY", "Order quantity #{@quantity.to_s('F')} exceeds max order quantity #{risk.max_order_quantity.to_s('F')}")
      end

      # 2. Max open orders
      open_count = @account.orders.open_orders.count
      if open_count >= risk.max_open_orders
        return deny("MAX_OPEN_ORDERS", "Open orders count (#{open_count}) has reached limit (#{risk.max_open_orders})")
      end

      # 3. Max daily loss check (realized losses + fees today)
      daily_loss = compute_daily_loss
      max_daily_loss = ApplicationRecord.to_decimal(risk.max_daily_loss)
      if daily_loss >= max_daily_loss
        return deny("MAX_DAILY_LOSS", "Daily loss #{daily_loss.to_s('F')} has breached limit #{max_daily_loss.to_s('F')}")
      end

      # 4. Position & Exposure checks
      order_notional = ApplicationRecord.round_money(@quantity * effective_price)
      current_pos = @account.positions.find_by(symbol: @symbol)
      current_qty = current_pos ? ApplicationRecord.to_decimal(current_pos.quantity) : BigDecimal("0")

      if @side == "SELL"
        # Shares already committed to open SELL orders cannot be sold twice.
        pending_sell_qty = @account.orders.open_orders.where(symbol: @symbol, side: "SELL").to_a
                                   .sum(BigDecimal("0")) { |o| o.remaining_quantity }
        sellable_qty = current_qty - pending_sell_qty
        if sellable_qty < @quantity
          return deny("INSUFFICIENT_POSITION", "Cannot sell #{@quantity.to_s('F')} #{@symbol}: only #{sellable_qty.to_s('F')} available (short selling disabled)")
        end
      else
        # BUY checks: cash sufficiency, max position size, max portfolio exposure
        fee_bps = ApplicationRecord.to_decimal(@account.default_fee_bps)
        slippage_bps = @order_type == "MARKET" ? ApplicationRecord.to_decimal(@account.default_slippage_bps) : BigDecimal("0")
        worst_case_notional = order_notional * (1 + (slippage_bps / 10_000))
        estimated_fee = worst_case_notional * (fee_bps / 10_000)
        required_cash = ApplicationRecord.round_money(worst_case_notional + estimated_fee)

        available_cash = ApplicationRecord.to_decimal(@account.cash_balance)
        pending_buy_reserved = compute_pending_buy_reserved
        if (available_cash - pending_buy_reserved) < required_cash
          return deny("INSUFFICIENT_CASH", "Available cash #{(available_cash - pending_buy_reserved).round(2).to_s('F')} is insufficient for estimated order cost #{required_cash.to_s('F')}")
        end

        current_pending_buy_qty = @account.orders.open_orders
                                          .where(symbol: @symbol, side: "BUY")
                                          .sum(BigDecimal("0")) { |o| o.remaining_quantity }
        projected_symbol_value = (current_qty + current_pending_buy_qty + @quantity) * effective_price
        max_position = ApplicationRecord.to_decimal(risk.max_position_size)
        if projected_symbol_value > max_position
          return deny("MAX_POSITION_SIZE", "Projected #{@symbol} position #{projected_symbol_value.round(2).to_s('F')} exceeds max position size #{max_position.to_s('F')}")
        end

        total_invested = compute_invested_value(effective_price)
        portfolio_equity = available_cash + total_invested
        projected_exposure = portfolio_equity.positive? ? ((total_invested + pending_buy_reserved + order_notional) / portfolio_equity) : BigDecimal("1")
        max_exposure = ApplicationRecord.to_decimal(risk.max_portfolio_exposure)
        if projected_exposure > max_exposure
          return deny("MAX_PORTFOLIO_EXPOSURE", "Projected portfolio exposure #{(projected_exposure * 100).round(2).to_s('F')}% exceeds limit #{(max_exposure * 100).round(2).to_s('F')}%")
        end
      end

      Result.new(allowed: true, reason: nil, code: nil)
    end

    private

    def compute_daily_loss
      day_start = @as_of.utc.beginning_of_day
      day_end = @as_of.utc.end_of_day
      realized = ApplicationRecord.to_decimal(
        Fill.where(account_id: @account.id, executed_at: day_start..day_end).sum(:realized_pnl)
      )
      fees = ApplicationRecord.to_decimal(
        Fill.where(account_id: @account.id, executed_at: day_start..day_end).sum(:fee)
      )
      net = realized - fees
      net.negative? ? net.abs : BigDecimal("0")
    end

    def compute_pending_buy_reserved
      @account.orders.open_orders.where(side: "BUY").sum(BigDecimal("0")) do |order|
        px = order.limit? ? ApplicationRecord.to_decimal(order.limit_price) : ApplicationRecord.to_decimal(MarketDatum.latest_price_for(order.symbol, as_of: @as_of) || 0)
        order.remaining_quantity * px
      end
    end

    def compute_invested_value(symbol_ref_price)
      @account.positions.open_positions.sum(BigDecimal("0")) do |pos|
        px = if pos.symbol == @symbol
               symbol_ref_price
        else
               ApplicationRecord.to_decimal(MarketDatum.latest_price_for(pos.symbol, as_of: @as_of) || pos.average_entry_price)
        end
        ApplicationRecord.to_decimal(pos.quantity) * px
      end
    end

    def deny(code, reason)
      Result.new(allowed: false, reason: reason, code: code)
    end
  end
end
