# REST API Reference (`/api/v1`)

All endpoints except `/health`, `/api/v1/auth/register`, and `/api/v1/auth/login` require an `Authorization: Bearer <JWT>` header. Users can only access their own accounts; requests for other users' resources return `404 Not Found`.

## Endpoints

| Method | Path | Description |
|---|---|---|
| `GET` | `/health` | Service, PostgreSQL, and Redis health check |
| `POST` | `/api/v1/auth/register` | Register user + auto-fund `$100k` starter paper account |
| `POST` | `/api/v1/auth/login` | Authenticate and receive JWT |
| `GET` | `/api/v1/auth/me` | Current user profile |
| `GET/POST` | `/api/v1/accounts` | List or create funded paper-trading accounts |
| `GET` | `/api/v1/accounts/:id/portfolio` | Full portfolio valuation snapshot |
| `GET` | `/api/v1/accounts/:id/equity_curve?days=90` | Reconstructed historical equity curve |
| `GET` | `/api/v1/accounts/:id/positions` | Current open positions |
| `GET/POST` | `/api/v1/accounts/:id/orders` | List orders or submit an order (requires `Idempotency-Key`) |
| `POST` | `/api/v1/accounts/:id/orders/:order_id/cancel` | Cancel eligible open order |
| `POST` | `/api/v1/accounts/:id/orders/:order_id/execute` | Trigger simulated fill check |
| `GET` | `/api/v1/accounts/:id/fills` | Filterable execution history |
| `GET` | `/api/v1/accounts/:id/fills/:fill_id` | Fill detail including journal entries |
| `GET` | `/api/v1/accounts/:id/ledger_entries` | Append-only double-entry ledger |
| `GET` | `/api/v1/accounts/:id/ledger_entries/summary` | Trial balance summary |
| `GET/POST/PATCH` | `/api/v1/accounts/:id/strategies` | Manage SMA / RSI strategies |
| `POST` | `/api/v1/accounts/:id/strategies/:sid/enable` | Enable strategy |
| `POST` | `/api/v1/accounts/:id/strategies/:sid/disable` | Pause strategy |
| `POST` | `/api/v1/accounts/:id/strategies/:sid/evaluate` | Evaluate strategy immediately |
| `GET` | `/api/v1/accounts/:id/signals` | Generated strategy signals |
| `GET/POST` | `/api/v1/accounts/:id/backtests` | List or execute historical backtests |
| `GET/PATCH` | `/api/v1/accounts/:id/risk_settings` | Read or update server-side risk controls |
| `POST` | `/api/v1/accounts/:id/risk_settings/kill_switch` | Activate emergency kill switch |
| `POST` | `/api/v1/accounts/:id/risk_settings/resume_trading` | Clear kill switch and resume |
| `GET/POST` | `/api/v1/accounts/:id/reconciliations` | List or run reconciliation report |
| `GET` | `/api/v1/accounts/:id/audit_events` | Paginated audit log |
| `GET` | `/api/v1/market_data/symbols` | List available historical symbols |
| `GET` | `/api/v1/market_data/:symbol` | OHLCV bars for symbol |

## Example: Submit Idempotent Market Order

```http
POST /api/v1/accounts/1/orders HTTP/1.1
Authorization: Bearer eyJhbGciOiJIUzI1NiJ9...
Idempotency-Key: ord-9f8e7d6c-5b4a-3210-9876-543210fedcba
Content-Type: application/json

{
  "symbol": "AAPL",
  "side": "BUY",
  "order_type": "MARKET",
  "quantity": 10,
  "execute_immediately": true
}
```

**Response (`201 Created`, or `200 OK` with `"idempotent_replay": true` on retry):**
```json
{
  "data": {
    "id": 12,
    "account_id": 1,
    "symbol": "AAPL",
    "side": "BUY",
    "order_type": "MARKET",
    "quantity": "10.0",
    "filled_quantity": "10.0",
    "remaining_quantity": "0.0",
    "status": "filled",
    "idempotency_key": "ord-9f8e7d6c-5b4a-3210-9876-543210fedcba"
  },
  "idempotent_replay": false,
  "rejected": false,
  "message": null
}
```
