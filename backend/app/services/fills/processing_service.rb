# frozen_string_literal: true

module Fills
  # Atomically records a Fill, updates the Position projection, posts balanced
  # double-entry Ledger entries, updates the Order state, and records an AuditEvent.
  #
  # Protected against duplicate job retries via execution_key uniqueness + DB constraints.
  class ProcessingService
    Result = Data.define(:fill, :transaction_id, :already_processed)

    def initialize(order:, quantity:, execution_price:, fee:, slippage:, execution_key:, executed_at: nil)
      @order = order
      @account = order.account
      @quantity = ApplicationRecord.round_price(quantity)
      @execution_price = ApplicationRecord.round_price(execution_price)
      @fee = ApplicationRecord.round_money(fee)
      @slippage = ApplicationRecord.round_money(slippage)
      @execution_key = execution_key.to_s
      @executed_at = executed_at || Time.now.utc
    end

    def call!
      ActiveRecord::Base.transaction(requires_new: true) do
        @account.lock!
        @order.lock!

        existing_fill = Fill.find_by(execution_key: @execution_key)
        if existing_fill
          tx_id = LedgerEntry.where(fill_id: existing_fill.id, reverses_transaction_id: nil).pick(:transaction_id)
          tx_id ||= Ledger::PostingService.new(fill: existing_fill, cost_basis: existing_fill.notional_value).call!
          return Result.new(fill: existing_fill, transaction_id: tx_id, already_processed: true)
        end

        unless @order.open?
          raise Order::InvalidTransitionError,
                "Order ##{@order.id} is '#{@order.status}' and cannot receive fills"
        end

        if @quantity > @order.remaining_quantity
          raise ArgumentError,
                "Fill quantity #{@quantity.to_s('F')} exceeds remaining order quantity #{@order.remaining_quantity.to_s('F')}"
        end

        notional = ApplicationRecord.round_money(@quantity * @execution_price)

        position_result = Positions::UpdaterService.new(
          account: @account,
          symbol: @order.symbol
        ).apply_fill!(
          side: @order.side,
          quantity: @quantity,
          execution_price: @execution_price,
          fee: @fee
        )

        fill = Fill.create!(
          order: @order,
          account: @account,
          symbol: @order.symbol,
          side: @order.side,
          quantity: @quantity,
          execution_price: @execution_price,
          notional_value: notional,
          fee: @fee,
          slippage: @slippage,
          realized_pnl: position_result[:realized_pnl],
          execution_key: @execution_key,
          executed_at: @executed_at
        )

        tx_id = Ledger::PostingService.new(
          fill: fill,
          cost_basis: position_result[:cost_basis]
        ).call!

        new_filled_qty = ApplicationRecord.round_price(
          ApplicationRecord.to_decimal(@order.filled_quantity) + @quantity
        )
        new_status = new_filled_qty >= ApplicationRecord.to_decimal(@order.quantity) ? "filled" : "partially_filled"
        transition_attrs = { filled_quantity: new_filled_qty }
        transition_attrs[:filled_at] = @executed_at if new_status == "filled"
        @order.transition_to!(new_status, **transition_attrs)

        Audit::EventLogger.log!(
          account: @account,
          entity: fill,
          event_type: "order.filled",
          message: "#{@order.side} #{@quantity.to_s('F')} #{@order.symbol} filled @ #{@execution_price.to_s('F')} (fee #{@fee.to_s('F')})",
          payload: {
            order_id: @order.id,
            fill_id: fill.id,
            ledger_transaction_id: tx_id,
            order_status: new_status,
            realized_pnl: position_result[:realized_pnl].to_s("F")
          }
        )

        Result.new(fill: fill, transaction_id: tx_id, already_processed: false)
      end
    rescue ActiveRecord::RecordNotUnique
      existing_fill = Fill.find_by!(execution_key: @execution_key)
      tx_id = LedgerEntry.where(fill_id: existing_fill.id, reverses_transaction_id: nil).pick(:transaction_id)
      Result.new(fill: existing_fill, transaction_id: tx_id, already_processed: true)
    end
  end
end
