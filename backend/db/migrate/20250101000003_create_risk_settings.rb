class CreateRiskSettings < ActiveRecord::Migration[8.0]
  def change
    create_table :risk_settings do |t|
      t.references :account, null: false, foreign_key: true, index: { unique: true }
      t.decimal :max_position_size, precision: 18, scale: 4, null: false, default: 25_000.0
      t.decimal :max_order_quantity, precision: 18, scale: 6, null: false, default: 1_000.0
      t.decimal :max_daily_loss, precision: 18, scale: 4, null: false, default: 2_500.0
      t.decimal :max_portfolio_exposure, precision: 6, scale: 4, null: false, default: 0.95
      t.integer :max_open_orders, null: false, default: 20
      t.boolean :trading_enabled, null: false, default: true
      t.boolean :kill_switch_active, null: false, default: false
      t.text :kill_switch_reason
      t.datetime :kill_switch_activated_at
      t.timestamps null: false
    end

    add_check_constraint :risk_settings, "max_position_size > 0", name: "chk_risk_max_position_size"
    add_check_constraint :risk_settings, "max_order_quantity > 0", name: "chk_risk_max_order_quantity"
    add_check_constraint :risk_settings, "max_daily_loss > 0", name: "chk_risk_max_daily_loss"
    add_check_constraint :risk_settings, "max_portfolio_exposure > 0 AND max_portfolio_exposure <= 1", name: "chk_risk_max_exposure"
    add_check_constraint :risk_settings, "max_open_orders > 0", name: "chk_risk_max_open_orders"
  end
end
