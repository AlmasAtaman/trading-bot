class CreatePositionsAndSupportingTables < ActiveRecord::Migration[8.0]
  def change
    create_table :positions do |t|
      t.references :account, null: false, foreign_key: true
      t.string :symbol, null: false
      t.decimal :quantity, precision: 18, scale: 6, null: false, default: 0
      t.decimal :average_entry_price, precision: 18, scale: 6, null: false, default: 0
      t.decimal :realized_pnl, precision: 18, scale: 4, null: false, default: 0
      t.datetime :updated_at, null: false
    end

    add_index :positions, %i[account_id symbol], unique: true, name: "idx_positions_account_symbol"
    add_check_constraint :positions, "quantity >= 0", name: "chk_positions_quantity_non_negative"
    add_check_constraint :positions, "average_entry_price >= 0", name: "chk_positions_avg_price_non_negative"

    create_table :reconciliation_reports do |t|
      t.references :account, null: false, foreign_key: true
      t.string :status, null: false
      t.string :severity, null: false, default: "none"
      t.string :triggered_by, null: false, default: "manual"
      t.integer :checks_performed, null: false, default: 0
      t.integer :discrepancies_count, null: false, default: 0
      t.jsonb :checks, null: false, default: []
      t.jsonb :discrepancies, null: false, default: []
      t.jsonb :summary, null: false, default: {}
      t.datetime :executed_at, null: false
      t.timestamps null: false
    end

    add_index :reconciliation_reports, %i[account_id executed_at]
    add_check_constraint :reconciliation_reports, "status IN ('passed', 'failed')", name: "chk_recon_status_valid"
    add_check_constraint :reconciliation_reports, "severity IN ('none', 'warning', 'critical')", name: "chk_recon_severity_valid"

    create_table :backtest_runs do |t|
      t.references :account, null: false, foreign_key: true
      t.references :strategy, null: true, foreign_key: true
      t.string :strategy_type, null: false
      t.string :symbol, null: false
      t.date :start_date, null: false
      t.date :end_date, null: false
      t.decimal :initial_capital, precision: 18, scale: 4, null: false
      t.jsonb :parameters, null: false, default: {}
      t.decimal :slippage_bps, precision: 10, scale: 4, null: false, default: 5.0
      t.decimal :fee_bps, precision: 10, scale: 4, null: false, default: 10.0
      t.string :status, null: false, default: "pending"
      t.jsonb :metrics, null: false, default: {}
      t.jsonb :equity_curve, null: false, default: []
      t.jsonb :trades, null: false, default: []
      t.text :error_message
      t.datetime :completed_at
      t.timestamps null: false
    end

    add_index :backtest_runs, %i[account_id created_at]
    add_check_constraint :backtest_runs, "status IN ('pending', 'running', 'completed', 'failed')", name: "chk_backtest_status_valid"
    add_check_constraint :backtest_runs, "initial_capital > 0", name: "chk_backtest_capital_positive"
    add_check_constraint :backtest_runs, "end_date >= start_date", name: "chk_backtest_date_range"

    create_table :audit_events do |t|
      t.references :account, null: true, foreign_key: true
      t.references :user, null: true, foreign_key: true
      t.string :event_type, null: false
      t.string :severity, null: false, default: "info"
      t.string :entity_type
      t.bigint :entity_id
      t.string :message, null: false
      t.jsonb :payload, null: false, default: {}
      t.datetime :created_at, null: false
    end

    add_index :audit_events, %i[account_id created_at]
    add_index :audit_events, %i[event_type created_at]
    add_check_constraint :audit_events, "severity IN ('info', 'warning', 'error', 'critical')", name: "chk_audit_severity_valid"
  end
end
