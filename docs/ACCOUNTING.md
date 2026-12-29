# Double-Entry Accounting Specification

Meridian treats the append-only `ledger_entries` table as the authoritative source of financial truth. All amounts use PostgreSQL `DECIMAL(18,4)` and Ruby `BigDecimal` rounded half-even to 4 decimal places.

## Chart of Accounts

| `account_type` | Category | Normal Balance | Purpose |
|---|---|---|---|
| `cash` | Asset | DEBIT | Available simulated USD cash |
| `securities` | Asset | DEBIT | Open long positions at weighted-average cost basis |
| `trading_fees` | Expense | DEBIT | Cumulative simulated brokerage/exchange fees |
| `equity_capital` | Equity | CREDIT | Owner's initial simulated capital contributions |
| `realized_pnl` | Equity / Income | CREDIT | Realized gains (credit) and realized losses (debit) |

## Journal Entry Rules

### 1. Initial Account Funding (`$100,000.00`)
| Account | Entry | Amount |
|---|---|---|
| `cash` | DEBIT | `100,000.0000` |
| `equity_capital` | CREDIT | `100,000.0000` |

### 2. BUY Fill (notional `N = qty × exec_price`, fee `F`)
| Account | Entry | Amount |
|---|---|---|
| `securities` | DEBIT | `N` |
| `trading_fees` | DEBIT | `F` (when `F > 0`) |
| `cash` | CREDIT | `N + F` |

Check: `DEBIT (N + F) == CREDIT (N + F)`.

### 3. SELL Fill (proceeds `P = qty × exec_price`, fee `F`, cost basis `C`, realized `G = P - C`)
| Account | Entry | Amount |
|---|---|---|
| `cash` | DEBIT | `P - F` |
| `trading_fees` | DEBIT | `F` (when `F > 0`) |
| `securities` | CREDIT | `C` |
| `realized_pnl` | CREDIT (if `G > 0`) / DEBIT (if `G < 0`) | `|G|` |

Check:
- Gain (`G > 0`): `DEBIT (P - F + F = P) == CREDIT (C + P - C = P)`.
- Loss (`G < 0`): `DEBIT (P - F + F + C - P = C) == CREDIT (C)`.

## Immutability & Corrections

- **Application layer:** `LedgerEntry#readonly?` returns `true` for persisted records; `before_update` and `before_destroy` raise `ActiveRecord::ReadOnlyRecord`.
- **Database layer:** PostgreSQL trigger `trg_ledger_entries_append_only` rejects any SQL `UPDATE` or `DELETE` with `ERRCODE = 'restrict_violation'`.
- **Corrections:** `Ledger::ReversalService` posts a new balanced transaction with flipped entry types linked via `reverses_transaction_id`.

## Fundamental Accounting Identity

Verified by `Reconciliation::VerificationService`:

```
Assets (cash + securities_cost) == Equity (equity_capital + realized_pnl - trading_fees)
```
