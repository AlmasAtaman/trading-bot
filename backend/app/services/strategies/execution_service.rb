# frozen_string_literal: true

module Strategies
  # Evaluates an active strategy, persists a signal (if triggered), validates risk,
  # creates a deterministic idempotent order, and executes it immediately in simulation mode.
  class ExecutionService
    Result = Data.define(:evaluated, :signal, :order, :fill, :message)

    def initialize(strategy:, as_of: nil, auto_execute: true)
      @strategy = strategy
      @account = strategy.account
      @as_of = as_of
      @auto_execute = auto_execute
    end

    def call
      unless @strategy.active?
        return Result.new(evaluated: false, signal: nil, order: nil, fill: nil, message: "Strategy is not active")
      end

      signal = SignalGenerator.new(strategy: @strategy, as_of: @as_of).call
      @strategy.update!(last_evaluated_at: Time.now.utc)

      unless signal
        return Result.new(evaluated: true, signal: nil, order: nil, fill: nil, message: "No crossover/threshold signal triggered")
      end

      @strategy.update!(last_signal_at: signal.market_timestamp)
      engine = Strategies::Registry.build(@strategy.strategy_type, @strategy.configuration)
      qty = engine.order_quantity

      # Avoid attempting SELL if account holds zero shares (record skipped cleanly)
      if signal.signal_type == "SELL"
        held = @account.positions.find_by(symbol: @strategy.symbol)&.quantity || BigDecimal("0")
        if held <= 0
          signal.update!(status: "skipped", rejection_reason: "No long position held to sell")
          return Result.new(evaluated: true, signal: signal, order: nil, fill: nil, message: "SELL signal skipped: no position held")
        end
        qty = [ qty, ApplicationRecord.to_decimal(held) ].min
      end

      idempotency_key = "strategy:#{@strategy.id}:signal:#{signal.id}:#{signal.signal_type}"
      creation = Orders::CreationService.new(
        account: @account,
        params: {
          strategy_id: @strategy.id,
          strategy_signal_id: signal.id,
          symbol: @strategy.symbol,
          side: signal.signal_type,
          order_type: "MARKET",
          quantity: qty,
          idempotency_key: idempotency_key
        },
        reference_price: signal.price,
        as_of: signal.market_timestamp,
        enqueue_execution: false
      ).call

      if creation.rejected || creation.order.nil?
        signal.update!(status: "rejected", rejection_reason: creation.error)
        return Result.new(evaluated: true, signal: signal, order: creation.order, fill: nil, message: creation.error)
      end

      signal.update!(status: "ordered")
      fill = nil
      if @auto_execute && creation.order.open?
        exec_result = Orders::ExecutionService.new(
          order: creation.order,
          market_price: signal.price,
          executed_at: Time.now.utc
        ).call
        fill = exec_result.fill
      end

      Result.new(
        evaluated: true,
        signal: signal,
        order: creation.order.reload,
        fill: fill,
        message: "Signal #{signal.signal_type} processed"
      )
    end
  end
end
