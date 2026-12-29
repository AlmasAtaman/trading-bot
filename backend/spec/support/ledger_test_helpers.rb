# frozen_string_literal: true

module LedgerTestHelpers
  # Helper strictly for reconciliation failure-detection tests.
  # Never weakens production constraints: re-enables the trigger inside ensure.
  def with_ledger_trigger_disabled
    conn = ActiveRecord::Base.connection
    conn.execute("ALTER TABLE ledger_entries DISABLE TRIGGER trg_ledger_entries_append_only;")
    yield
  ensure
    conn.execute("ALTER TABLE ledger_entries ENABLE TRIGGER trg_ledger_entries_append_only;")
  end
end

RSpec.configure do |config|
  config.include LedgerTestHelpers
end
