class CreateAccounts < ActiveRecord::Migration[8.0]
  def change
    create_table :accounts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.string :currency, null: false, default: "USD"
      t.decimal :initial_cash, precision: 18, scale: 4, null: false
      t.decimal :cash_balance, precision: 18, scale: 4, null: false
      t.decimal :default_slippage_bps, precision: 10, scale: 4, null: false, default: 5.0
      t.decimal :default_fee_bps, precision: 10, scale: 4, null: false, default: 10.0
      t.string :status, null: false, default: "active"
      t.timestamps null: false
    end

    add_check_constraint :accounts, "initial_cash > 0", name: "chk_accounts_initial_cash_positive"
    add_check_constraint :accounts, "cash_balance >= 0", name: "chk_accounts_cash_balance_non_negative"
    add_check_constraint :accounts, "default_slippage_bps >= 0", name: "chk_accounts_slippage_non_negative"
    add_check_constraint :accounts, "default_fee_bps >= 0", name: "chk_accounts_fee_non_negative"
    add_check_constraint :accounts, "status IN ('active', 'suspended', 'closed')", name: "chk_accounts_status_valid"
  end
end
