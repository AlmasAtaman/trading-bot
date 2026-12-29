# frozen_string_literal: true

module Positions
  class UpdaterService
    class InsufficientSharesError < StandardError; end

    def initialize(account:, symbol:)
      @account = account
      @symbol = symbol.to_s.strip.upcase
    end

    # Must be called inside an open ActiveRecord transaction holding @account lock.
    # Returns { position:, cost_basis:, realized_pnl: }
    def apply_fill!(side:, quantity:, execution_price:, fee: BigDecimal("0"))
      qty = ApplicationRecord.to_decimal(quantity)
      price = ApplicationRecord.to_decimal(execution_price)
      notional = ApplicationRecord.round_money(qty * price)

      position = Position.lock.find_or_initialize_by(account_id: @account.id, symbol: @symbol)
      old_qty = ApplicationRecord.to_decimal(position.quantity)
      old_avg = ApplicationRecord.to_decimal(position.average_entry_price)

      if side == "BUY"
        new_qty = ApplicationRecord.round_price(old_qty + qty)
        new_avg = if new_qty.positive?
                    ApplicationRecord.round_price(((old_qty * old_avg) + notional) / new_qty)
                  else
                    BigDecimal("0")
                  end

        position.quantity = new_qty
        position.average_entry_price = new_avg
        position.updated_at = Time.now.utc
        position.save!

        { position: position, cost_basis: BigDecimal("0"), realized_pnl: BigDecimal("0") }
      else
        if old_qty < qty
          raise InsufficientSharesError,
                "Insufficient #{@symbol} shares: have #{old_qty.to_s('F')}, tried to sell #{qty.to_s('F')}"
        end

        cost_basis = ApplicationRecord.round_money(qty * old_avg)
        # If selling the entire remaining position, relieve exact remaining cost basis to avoid rounding dust.
        if old_qty == qty
          remaining_securities_cost = ApplicationRecord.round_money(old_qty * old_avg)
          cost_basis = remaining_securities_cost
        end

        realized_pnl = ApplicationRecord.round_money(notional - cost_basis)
        new_qty = ApplicationRecord.round_price(old_qty - qty)

        position.quantity = new_qty
        position.average_entry_price = new_qty.zero? ? BigDecimal("0") : old_avg
        position.realized_pnl = ApplicationRecord.round_money(
          ApplicationRecord.to_decimal(position.realized_pnl) + realized_pnl
        )
        position.updated_at = Time.now.utc
        position.save!

        { position: position, cost_basis: cost_basis, realized_pnl: realized_pnl }
      end
    end
  end
end
