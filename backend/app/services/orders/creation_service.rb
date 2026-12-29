# frozen_string_literal: true

module Orders
  # Creates orders idempotently with PostgreSQL row-level locking and server-side risk validation.
  #
  # Guarantees:
  # - Repeated requests with the same (account_id, idempotency_key) NEVER create duplicate orders.
  # - Concurrent requests with the same key serialize cleanly via account lock + unique DB index.
  # - Risk limits are validated while holding the account lock so concurrent submissions cannot bypass them.
  class CreationService
    Result = Data.define(:order, :created, :rejected, :error)

    def initialize(account:, params:, user: nil, as_of: nil, reference_price: nil, enqueue_execution: true)
      @account = account
      @params = params.transform_keys(&:to_sym)
      @user = user
      @as_of = as_of || Time.now.utc
      @explicit_reference_price = reference_price
      @enqueue_execution = enqueue_execution
    end

    def call
      idempotency_key = @params[:idempotency_key].to_s.strip
      if idempotency_key.blank?
        return Result.new(order: nil, created: false, rejected: true, error: "idempotency_key is required")
      end

      # Fast path idempotency check before acquiring write lock
      existing = @account.orders.find_by(idempotency_key: idempotency_key)
      return Result.new(order: existing, created: false, rejected: existing.status == "rejected", error: existing.rejection_reason) if existing

      order = nil
      rejected = false
      error_msg = nil

      ActiveRecord::Base.transaction(requires_new: true) do
        # Lock the account row to serialize both risk-limit checks and order creation
        @account.lock!

        existing_locked = @account.orders.find_by(idempotency_key: idempotency_key)
        if existing_locked
          return Result.new(
            order: existing_locked,
            created: false,
            rejected: existing_locked.status == "rejected",
            error: existing_locked.rejection_reason
          )
        end

        symbol = @params[:symbol].to_s.strip.upcase
        side = @params[:side].to_s.strip.upcase
        order_type = (@params[:order_type].presence || "MARKET").to_s.strip.upcase
        quantity = ApplicationRecord.to_decimal(@params[:quantity])
        limit_price = @params[:limit_price].present? ? ApplicationRecord.to_decimal(@params[:limit_price]) : nil
        ref_price = resolve_reference_price(symbol)

        risk_result = Risk::ValidationService.new(
          account: @account,
          symbol: symbol,
          side: side,
          order_type: order_type,
          quantity: quantity,
          reference_price: ref_price,
          limit_price: limit_price,
          as_of: @as_of
        ).call

        order = @account.orders.build(
          strategy_id: @params[:strategy_id],
          strategy_signal_id: @params[:strategy_signal_id],
          symbol: symbol,
          side: side,
          order_type: order_type,
          quantity: quantity,
          filled_quantity: BigDecimal("0"),
          limit_price: order_type == "LIMIT" ? limit_price : nil,
          idempotency_key: idempotency_key,
          status: risk_result.allowed ? "pending" : "rejected",
          rejection_reason: risk_result.allowed ? nil : risk_result.reason
        )

        unless order.save
          error_msg = order.errors.full_messages.to_sentence
          raise ActiveRecord::Rollback
        end

        if risk_result.allowed
          Audit::EventLogger.log!(
            account: @account,
            user: @user,
            entity: order,
            event_type: "order.created",
            message: "Created #{order.order_type} #{order.side} order for #{order.quantity.to_s('F')} #{order.symbol}",
            payload: { idempotency_key: order.idempotency_key, limit_price: order.limit_price&.to_s("F") }
          )
        else
          rejected = true
          error_msg = risk_result.reason
          Audit::EventLogger.log!(
            account: @account,
            user: @user,
            entity: order,
            event_type: "risk.order_rejected",
            severity: "warning",
            message: "Order rejected by risk engine [#{risk_result.code}]: #{risk_result.reason}",
            payload: { code: risk_result.code, symbol: symbol, side: side, quantity: quantity.to_s("F") }
          )
        end
      end

      if order&.persisted? && order.status == "pending" && @enqueue_execution && order.market?
        OrderExecutionJob.perform_later(order.id)
      end

      Result.new(order: order, created: order&.persisted? || false, rejected: rejected, error: error_msg)
    rescue ActiveRecord::RecordNotUnique
      # Concurrent insert won the unique index race on (account_id, idempotency_key).
      winner = @account.orders.find_by!(idempotency_key: idempotency_key)
      Result.new(order: winner, created: false, rejected: winner.status == "rejected", error: winner.rejection_reason)
    end

    private

    def resolve_reference_price(symbol)
      return ApplicationRecord.to_decimal(@explicit_reference_price) if @explicit_reference_price.present?

      ApplicationRecord.to_decimal(MarketDatum.latest_price_for(symbol, as_of: @as_of) || 0)
    end
  end
end
