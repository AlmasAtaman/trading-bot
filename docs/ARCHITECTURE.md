# Architecture Overview

## End-to-End Order Lifecycle

```mermaid
flowchart LR
  MD["MarketData\n(OHLCV)"] --> STRAT["Strategy Engine\n(SMA / RSI)"]
  STRAT --> SIG["StrategySignal\n(dedup index)"]
  SIG --> ORD["Orders::CreationService\n(lock + Idempotency-Key)"]
  ORD --> RISK["Risk::ValidationService\n(limits + kill switch)"]
  RISK -- Allowed --> EXEC["Orders::ExecutionService\n(MARKET / LIMIT)"]
  RISK -- Breached --> REJ["Order: rejected\n+ AuditEvent"]
  EXEC --> FILL["Fills::ProcessingService\n(atomic txn)"]
  FILL --> POS["Positions::UpdaterService"]
  FILL --> LED["Ledger::PostingService\n(balanced DEBIT=CREDIT)"]
  FILL --> AUD["Audit::EventLogger"]
  LED --> RECON["Reconciliation::VerificationService\n(7 checks)"]
```

## Entity-Relationship Diagram

```mermaid
erDiagram
  USERS ||--o{ ACCOUNTS : owns
  ACCOUNTS ||--|| RISK_SETTINGS : enforces
  ACCOUNTS ||--o{ STRATEGIES : runs
  ACCOUNTS ||--o{ ORDERS : places
  ACCOUNTS ||--o{ FILLS : settles
  ACCOUNTS ||--o{ LEDGER_ENTRIES : posts
  ACCOUNTS ||--o{ POSITIONS : holds
  ACCOUNTS ||--o{ RECONCILIATION_REPORTS : verifies
  ACCOUNTS ||--o{ BACKTEST_RUNS : records
  ACCOUNTS ||--o{ AUDIT_EVENTS : logs
  STRATEGIES ||--o{ STRATEGY_SIGNALS : emits
  STRATEGIES ||--o{ ORDERS : originates
  STRATEGY_SIGNALS ||--o| ORDERS : triggers
  ORDERS ||--o{ FILLS : generates
  FILLS ||--o{ LEDGER_ENTRIES : creates
  MARKET_DATA ||--o{ STRATEGY_SIGNALS : informs
```

## Concurrency & Transaction Boundaries

1. **Order Creation (`Orders::CreationService`)**:
   - Acquires a row-level lock (`@account.lock!`) inside a PostgreSQL transaction.
   - Re-checks `(account_id, idempotency_key)` after acquiring the lock.
   - Evaluates **all** risk limits inside the lock, including remaining quantities of open pending BUY orders so two simultaneous submissions cannot jointly breach `max_position_size` or `cash_balance`.
   - Backed by unique index `idx_orders_account_idempotency_key`; `ActiveRecord::RecordNotUnique` safely returns the winning order.

2. **Fill Processing & Ledger Posting (`Fills::ProcessingService` + `Ledger::PostingService`)**:
   - Runs inside a single database transaction locking `Account` and `Order`.
   - Uses deterministic `execution_key` (unique DB index) so retried Sidekiq jobs cannot create duplicate fills.
   - Uses partial unique index `idx_ledger_unique_fill_posting` on `(fill_id, account_type, entry_type) WHERE fill_id IS NOT NULL AND reverses_transaction_id IS NULL` so a fill can never be posted twice while still permitting compensating reversal transactions.
   - If cash would drop below zero or debits != credits, the entire transaction rolls back cleanly.

3. **Order State Machine (`Order::ALLOWED_TRANSITIONS`)**:
   - `pending` → `partially_filled | filled | cancelled | rejected`
   - `partially_filled` → `partially_filled | filled | cancelled`
   - Terminal states (`filled`, `cancelled`, `rejected`) allow zero outgoing transitions.
