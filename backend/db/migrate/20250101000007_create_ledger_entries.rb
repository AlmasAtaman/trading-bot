class CreateLedgerEntries < ActiveRecord::Migration[8.0]
  def change
    create_table :ledger_entries do |t|
      t.references :account, null: false, foreign_key: true
      t.references :fill, null: true, foreign_key: true
      t.uuid :transaction_id, null: false
      t.string :idempotency_key, null: false
      t.string :account_type, null: false
      t.string :entry_type, null: false
      t.decimal :amount, precision: 18, scale: 4, null: false
      t.string :currency, null: false, default: "USD"
      t.string :description, null: false, default: ""
      t.uuid :reverses_transaction_id
      t.datetime :created_at, null: false
    end

    add_index :ledger_entries, :transaction_id
    add_index :ledger_entries, %i[account_id created_at]
    add_index :ledger_entries, %i[account_id account_type]
    add_index :ledger_entries, %i[fill_id account_type entry_type],
              unique: true,
              where: "fill_id IS NOT NULL AND reverses_transaction_id IS NULL",
              name: "idx_ledger_unique_fill_posting"
    add_index :ledger_entries, :idempotency_key, unique: true, name: "idx_ledger_idempotency_key"

    add_check_constraint :ledger_entries, "amount > 0", name: "chk_ledger_amount_positive"
    add_check_constraint :ledger_entries, "entry_type IN ('DEBIT', 'CREDIT')", name: "chk_ledger_entry_type_valid"
    add_check_constraint :ledger_entries,
                         "account_type IN ('cash', 'securities', 'trading_fees', 'realized_pnl', 'equity_capital')",
                         name: "chk_ledger_account_type_valid"

    # Enforce strict append-only immutability at the PostgreSQL database engine level.
    reversible do |dir|
      dir.up do
        execute <<~SQL
          CREATE OR REPLACE FUNCTION prevent_ledger_entry_mutation()
          RETURNS trigger AS $$
          BEGIN
            RAISE EXCEPTION 'ledger_entries are append-only and cannot be modified or deleted (attempted % on id=%)',
              TG_OP, OLD.id
              USING ERRCODE = 'restrict_violation';
          END;
          $$ LANGUAGE plpgsql;

          CREATE TRIGGER trg_ledger_entries_append_only
          BEFORE UPDATE OR DELETE ON ledger_entries
          FOR EACH ROW
          EXECUTE FUNCTION prevent_ledger_entry_mutation();
        SQL
      end

      dir.down do
        execute <<~SQL
          DROP TRIGGER IF EXISTS trg_ledger_entries_append_only ON ledger_entries;
          DROP FUNCTION IF EXISTS prevent_ledger_entry_mutation();
        SQL
      end
    end
  end
end
