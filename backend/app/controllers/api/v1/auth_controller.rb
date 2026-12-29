# frozen_string_literal: true

module Api
  module V1
    class AuthController < BaseController
      skip_before_action :authenticate_user!, only: %i[register login]

      def register
        user = User.new(register_params)
        ActiveRecord::Base.transaction do
          user.save!

          # Provision a starter paper-trading account automatically for smooth onboarding
          account = user.accounts.create!(
            name: "Primary Paper Account",
            initial_cash: BigDecimal("100000.00"),
            cash_balance: BigDecimal("0.00"),
            status: "active"
          )
          account.create_risk_setting!
          Ledger::InitialFundingService.new(account).call!

          Audit::EventLogger.log!(
            account: account,
            user: user,
            entity: user,
            event_type: "auth.user_registered",
            message: "User registered and primary paper account created"
          )
        end

        token = Auth::TokenService.encode(user)
        render json: {
          token: token,
          user: serialize_user(user)
        }, status: :created
      end

      def login
        email = params[:email].to_s.strip.downcase
        user = User.find_by("LOWER(email) = ?", email)

        unless user&.authenticate(params[:password].to_s)
          return render json: { error: { code: "INVALID_CREDENTIALS", message: "Invalid email or password" } }, status: :unauthorized
        end

        token = Auth::TokenService.encode(user)
        render json: {
          token: token,
          user: serialize_user(user)
        }
      end

      def me
        render json: { user: serialize_user(current_user) }
      end

      def update_me
        current_user.update!(params.permit(:full_name))
        render json: { user: serialize_user(current_user) }
      end

      private

      def register_params
        params.permit(:email, :password, :password_confirmation, :full_name)
      end

      def serialize_user(user)
        {
          id: user.id,
          email: user.email,
          full_name: user.full_name,
          created_at: user.created_at.utc.iso8601
        }
      end
    end
  end
end
