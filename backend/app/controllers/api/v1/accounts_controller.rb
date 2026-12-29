# frozen_string_literal: true

module Api
  module V1
    class AccountsController < BaseController
      before_action :set_account, only: %i[show update]

      def index
        accounts = current_user.accounts.includes(:risk_setting).order(:id)
        render json: { data: accounts.map { |a| serialize_account(a) } }
      end

      def show
        render json: { data: serialize_account(@account) }
      end

      def create
        initial_cash = ApplicationRecord.to_decimal(account_params[:initial_cash])
        account = nil

        ActiveRecord::Base.transaction do
          account = current_user.accounts.create!(
            name: account_params[:name],
            currency: account_params[:currency] || "USD",
            initial_cash: initial_cash,
            cash_balance: BigDecimal("0"),
            default_slippage_bps: account_params[:default_slippage_bps] || 5,
            default_fee_bps: account_params[:default_fee_bps] || 10,
            status: "active"
          )
          account.create_risk_setting!(
            max_position_size: [ initial_cash * BigDecimal("0.25"), BigDecimal("1000") ].max,
            max_daily_loss: [ initial_cash * BigDecimal("0.05"), BigDecimal("500") ].max
          )
          Ledger::InitialFundingService.new(account).call!
        end

        render json: { data: serialize_account(account.reload) }, status: :created
      end

      def update
        @account.update!(params.permit(:name, :default_slippage_bps, :default_fee_bps))
        render json: { data: serialize_account(@account) }
      end

      private

      def account_params
        params.permit(:name, :currency, :initial_cash, :default_slippage_bps, :default_fee_bps)
      end
    end
  end
end
