# frozen_string_literal: true

module Api
  module V1
    class RiskSettingsController < BaseController
      before_action :set_account

      def show
        risk = @account.risk_setting || @account.create_risk_setting!
        render json: { data: serialize_risk(risk) }
      end

      def update
        risk = @account.risk_setting || @account.create_risk_setting!
        risk.update!(risk_params)
        Audit::EventLogger.log!(
          account: @account,
          user: current_user,
          entity: risk,
          event_type: "risk.settings_updated",
          message: "Risk settings updated",
          payload: risk_params.to_h
        )
        render json: { data: serialize_risk(risk) }
      end

      def kill_switch
        risk = @account.risk_setting || @account.create_risk_setting!
        reason = params[:reason].presence || "Manual kill switch activated by user"
        risk.update!(
          kill_switch_active: true,
          trading_enabled: false,
          kill_switch_reason: reason,
          kill_switch_activated_at: Time.now.utc
        )
        Audit::EventLogger.log!(
          account: @account,
          user: current_user,
          entity: risk,
          event_type: "risk.kill_switch_activated",
          severity: "critical",
          message: "KILL SWITCH ACTIVATED: #{reason}"
        )
        render json: { data: serialize_risk(risk) }
      end

      def resume_trading
        risk = @account.risk_setting || @account.create_risk_setting!
        risk.update!(
          kill_switch_active: false,
          trading_enabled: true,
          kill_switch_reason: nil,
          kill_switch_activated_at: nil
        )
        Audit::EventLogger.log!(
          account: @account,
          user: current_user,
          entity: risk,
          event_type: "risk.trading_resumed",
          message: "Kill switch deactivated and trading resumed"
        )
        render json: { data: serialize_risk(risk) }
      end

      private

      def risk_params
        params.permit(
          :max_position_size,
          :max_order_quantity,
          :max_daily_loss,
          :max_portfolio_exposure,
          :max_open_orders,
          :trading_enabled
        )
      end

      def serialize_risk(risk)
        {
          id: risk.id,
          account_id: risk.account_id,
          max_position_size: risk.max_position_size.to_s("F"),
          max_order_quantity: risk.max_order_quantity.to_s("F"),
          max_daily_loss: risk.max_daily_loss.to_s("F"),
          max_portfolio_exposure: risk.max_portfolio_exposure.to_s("F"),
          max_open_orders: risk.max_open_orders,
          trading_enabled: risk.trading_enabled,
          kill_switch_active: risk.kill_switch_active,
          kill_switch_reason: risk.kill_switch_reason,
          kill_switch_activated_at: risk.kill_switch_activated_at&.utc&.iso8601,
          updated_at: risk.updated_at.utc.iso8601
        }
      end
    end
  end
end
