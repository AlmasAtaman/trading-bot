class CreateStrategiesAndSignals < ActiveRecord::Migration[8.0]
  def change
    create_table :strategies do |t|
      t.references :account, null: false, foreign_key: true
      t.string :name, null: false
      t.string :strategy_type, null: false
      t.string :symbol, null: false
      t.jsonb :configuration, null: false, default: {}
      t.string :status, null: false, default: "paused"
      t.datetime :last_evaluated_at
      t.datetime :last_signal_at
      t.timestamps null: false
    end

    add_index :strategies, %i[account_id status]
    add_index :strategies, %i[account_id symbol]
    add_check_constraint :strategies, "strategy_type IN ('moving_average_crossover', 'rsi')", name: "chk_strategies_type_valid"
    add_check_constraint :strategies, "status IN ('active', 'paused', 'archived')", name: "chk_strategies_status_valid"

    create_table :strategy_signals do |t|
      t.references :strategy, null: false, foreign_key: true
      t.references :account, null: false, foreign_key: true
      t.references :market_datum, null: true, foreign_key: { to_table: :market_data }
      t.string :symbol, null: false
      t.string :signal_type, null: false
      t.decimal :price, precision: 18, scale: 6, null: false
      t.datetime :market_timestamp, null: false
      t.jsonb :metadata, null: false, default: {}
      t.string :status, null: false, default: "generated"
      t.string :rejection_reason
      t.timestamps null: false
    end

    add_index :strategy_signals, %i[strategy_id market_timestamp signal_type],
              unique: true, name: "idx_strategy_signals_dedup"
    add_index :strategy_signals, %i[account_id created_at]
    add_check_constraint :strategy_signals, "signal_type IN ('BUY', 'SELL')", name: "chk_signals_type_valid"
    add_check_constraint :strategy_signals, "status IN ('generated', 'ordered', 'rejected', 'skipped')", name: "chk_signals_status_valid"
  end
end
