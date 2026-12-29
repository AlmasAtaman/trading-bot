class CreateOrdersAndFills < ActiveRecord::Migration[8.0]
  def change
    create_table :orders do |t|
      t.references :account, null: false, foreign_key: true
      t.references :strategy, null: true, foreign_key: true
      t.references :strategy_signal, null: true, foreign_key: true
      t.string :symbol, null: false
      t.string :side, null: false
      t.string :order_type, null: false
      t.decimal :quantity, precision: 18, scale: 6, null: false
      t.decimal :filled_quantity, precision: 18, scale: 6, null: false, default: 0
      t.decimal :limit_price, precision: 18, scale: 6
      t.string :status, null: false, default: "pending"
      t.string :idempotency_key, null: false
      t.string :rejection_reason
      t.datetime :cancelled_at
      t.datetime :filled_at
      t.timestamps null: false
    end

    add_index :orders, %i[account_id idempotency_key], unique: true, name: "idx_orders_account_idempotency_key"
    add_index :orders, %i[account_id status]
    add_index :orders, %i[account_id created_at]
    add_index :orders, %i[status order_type symbol]
    add_check_constraint :orders, "side IN ('BUY', 'SELL')", name: "chk_orders_side_valid"
    add_check_constraint :orders, "order_type IN ('MARKET', 'LIMIT')", name: "chk_orders_type_valid"
    add_check_constraint :orders, "quantity > 0", name: "chk_orders_quantity_positive"
    add_check_constraint :orders, "filled_quantity >= 0 AND filled_quantity <= quantity", name: "chk_orders_filled_qty_bounds"
    add_check_constraint :orders, "order_type != 'LIMIT' OR (limit_price IS NOT NULL AND limit_price > 0)", name: "chk_orders_limit_price_required"
    add_check_constraint :orders,
                         "status IN ('pending', 'partially_filled', 'filled', 'cancelled', 'rejected')",
                         name: "chk_orders_status_valid"

    create_table :fills do |t|
      t.references :order, null: false, foreign_key: true
      t.references :account, null: false, foreign_key: true
      t.string :symbol, null: false
      t.string :side, null: false
      t.decimal :quantity, precision: 18, scale: 6, null: false
      t.decimal :execution_price, precision: 18, scale: 6, null: false
      t.decimal :notional_value, precision: 18, scale: 4, null: false
      t.decimal :fee, precision: 18, scale: 4, null: false, default: 0
      t.decimal :slippage, precision: 18, scale: 4, null: false, default: 0
      t.decimal :realized_pnl, precision: 18, scale: 4, null: false, default: 0
      t.string :execution_key, null: false
      t.datetime :executed_at, null: false
      t.timestamps null: false
    end

    add_index :fills, :execution_key, unique: true, name: "idx_fills_execution_key"
    add_index :fills, %i[account_id executed_at]
    add_index :fills, %i[account_id symbol]
    add_check_constraint :fills, "side IN ('BUY', 'SELL')", name: "chk_fills_side_valid"
    add_check_constraint :fills, "quantity > 0", name: "chk_fills_quantity_positive"
    add_check_constraint :fills, "execution_price > 0", name: "chk_fills_exec_price_positive"
    add_check_constraint :fills, "fee >= 0", name: "chk_fills_fee_non_negative"
    add_check_constraint :fills, "slippage >= 0", name: "chk_fills_slippage_non_negative"
  end
end
