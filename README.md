# Meridian — Paper Trading & Double-Entry Ledger Platform

A full-stack, strictly **simulation-only** algorithmic paper-trading platform designed around financial systems rigor: immutable double-entry accounting, PostgreSQL-enforced idempotency, row-level concurrency control, server-side risk management, deterministic backtesting, and independent trade reconciliation.

> **Disclaimer:** Meridian never connects to real brokerage accounts or executes live trades. All bundled market data (`AAPL`, `MSFT`, `NVDA`, `SPY`, `QQQ`, `BTC-USD`) is historical/synthetic sample data for simulation and engineering demonstration.

---

## Key Engineering Highlights

| Pillar | Implementation |
|---|---|
| **Double-Entry Ledger** | Append-only `ledger_entries` table enforced by both ActiveRecord immutability and a PostgreSQL `BEFORE UPDATE OR DELETE` trigger. Every transaction verifies `SUM(DEBIT) == SUM(CREDIT)` in exact `BigDecimal` arithmetic before commit. Corrections use compensating reversal transactions (`Ledger::ReversalService`). |
| **Idempotency & Concurrency** | Every order requires an `Idempotency-Key` enforced by a unique DB index `(account_id, idempotency_key)` and account-row locking (`SELECT ... FOR UPDATE`). Fill recording and ledger posting are protected by unique `execution_key` and partial unique index `idx_ledger_unique_fill_posting`. |
| **Decimal-Only Arithmetic** | PostgreSQL `DECIMAL(18,4)` for money/ledger amounts and `DECIMAL(18,6)` for prices/quantities. Ruby `BigDecimal` with half-even rounding throughout — zero floats for financial values. |
| **Risk Engine** | Server-side checks under account row locks so concurrent requests cannot bypass `max_position_size` (counting both held shares and open pending BUY orders), `max_order_quantity`, `max_daily_loss`, `max_portfolio_exposure`, `max_open_orders`, and an emergency **kill switch**. |
| **Reconciliation Engine** | 7 independent integrity checks run manually or hourly via Sidekiq Cron: trial balance, per-transaction balance, fundamental accounting equation (`Assets == Equity`), cash balance projection vs ledger, position quantities vs cumulative fills, fill-to-ledger coverage, and duplicate posting detection. |
| **Zero-Look-Ahead Backtesting** | `Backtesting::Engine` reuses the production strategy classes (`MovingAverageCrossover`, `RsiStrategy`) and `Orders::ExecutionService.compute_slippage_and_fee` pricing math. At bar *i*, strategies only receive `bars[0..i]`. |

---

## Architecture Overview

```
React 18 + TypeScript + Vite + Recharts + TanStack Query (frontend/)
        │  REST / JSON + JWT Bearer + Idempotency-Key header
        ▼
Ruby on Rails 8.0 API (backend/)
  ├── Controllers (thin, auth + serialization)
  ├── Domain Services (Ledger, Orders, Fills, Positions, Portfolio, Risk, Strategies, Backtesting, Reconciliation, MarketData, Audit)
  ├── PostgreSQL 17 (DECIMAL columns, CHECK constraints, unique indexes, append-only ledger trigger)
  └── Sidekiq 8 + sidekiq-cron + Redis 7 (order execution, pending limit checks, strategy runs, hourly reconciliation, async backtests)
```

See detailed docs:
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — ER diagram, data flow, concurrency & transaction boundaries
- [docs/ACCOUNTING.md](docs/ACCOUNTING.md) — Double-entry chart of accounts, journal specs, rounding, reconciliation
- [docs/API.md](docs/API.md) — REST endpoints, authentication, example requests & responses

---

## Tech Stack

- **Backend:** Ruby 3.3, Ruby on Rails 8.0 (API-only), PostgreSQL 17, Redis 7, Sidekiq 8, `sidekiq-cron` 2, `bcrypt` + JWT
- **Frontend:** React 18, TypeScript, Vite, Tailwind CSS, Recharts, TanStack Query, React Router, Lucide Icons
- **Testing & CI:** RSpec 8, FactoryBot, DatabaseCleaner, WebMock, RuboCop; Vitest + React Testing Library; GitHub Actions (`.github/workflows/ci.yml`)
- **Deployment:** Docker, Docker Compose (`docker-compose.yml`), Render Blueprint (`render.yaml`)

---

## Quick Start (Docker Compose)

```bash
cp .env.example .env
docker compose up --build
```

Services started:
- **Frontend Dashboard:** http://localhost:8080
- **Rails API:** http://localhost:3000 (health check: `GET /health`)
- **PostgreSQL 17:** `localhost:5432`
- **Redis 7:** `localhost:6379`
- **Sidekiq Worker:** scheduled strategy runner, limit order matcher, hourly reconciliation

### Demo Credentials (created automatically by `db:seed`)
- **Email:** `demo@meridian.local`
- **Password:** `DemoPass123!`
- Pre-seeded with `$100,000.00` simulated cash, balanced initial ledger, 260 days of OHLCV data for 6 symbols (`AAPL`, `MSFT`, `NVDA`, `SPY`, `QQQ`, `BTC-USD`), 3 example strategies, executed orders/fills, 1 open LIMIT order, a passing reconciliation report, and a completed backtest run.

---

## Local Development (Without Docker)

### Backend
```bash
cd backend
bundle install
bundle exec rails db:create db:migrate db:seed
bundle exec puma -C config/puma.rb
# In a second terminal:
bundle exec sidekiq -C config/sidekiq.yml
```

### Windows, one command
With Ruby 3.3 (RubyInstaller + DevKit), Node 22, PostgreSQL 17 and a Redis 7 compatible server (Memurai) unpacked in
`%USERPROFILE%\.meridian-dev\memurai`, this starts everything and opens the browser. It uses its own PostgreSQL
cluster on port 5433, separate from any installed PostgreSQL service:
```powershell
powershell -ExecutionPolicy Bypass -File scripts\start-windows.ps1
```
Stop it with `scripts\stop-windows.ps1`.

### Frontend
```bash
cd frontend
npm install
npm run dev
# Opens http://localhost:5173 (proxies /api to http://localhost:3000)
```

---

## Running Tests

### Backend (RSpec)
```bash
cd backend
RAILS_ENV=test bundle exec rails db:create db:migrate
bundle exec rspec
bundle exec rubocop
```

### Frontend (Vitest + TypeScript + Production Build)
```bash
cd frontend
npm run typecheck
npm test
npm run build
```

---

## Environment Variables

| Variable | Default | Description |
|---|---|---|
| `DATABASE_URL` | `postgresql://meridian:...@postgres:5432/meridian_development` | PostgreSQL connection URL |
| `REDIS_URL` | `redis://redis:6379/0` | Redis URL for Sidekiq and health checks |
| `SECRET_KEY_BASE` | *(required in prod)* | Rails secret key base |
| `JWT_SECRET` | *(required in prod)* | HMAC-SHA256 signing key for API tokens |
| `JWT_EXPIRATION_HOURS` | `24` | JWT token lifetime |
| `CORS_ALLOWED_ORIGINS` | `http://localhost:5173` | Comma-separated allowed browser origins |
| `MARKET_DATA_PROVIDER` | `local_csv` | `local_csv`, `alpha_vantage`, or `synthetic` |
| `ALPHA_VANTAGE_API_KEY` | *(optional)* | Optional key for `AlphaVantageProvider` |
| `VITE_API_BASE_URL` | `/api/v1` | Frontend API base URL |

---

## Known Limitations & Future Improvements

- **Single-currency (USD) long-only simulation:** Short selling and margin borrowing are intentionally disabled in the risk engine.
- **Simulated execution depth:** Fills execute against the latest OHLCV close plus configurable bps slippage rather than a full L2 order book.
- **Market data refresh:** Bundled CSV datasets are static historical/synthetic samples; adding a scheduled WebSocket or REST ingestion job for live delayed quotes is a straightforward extension via `MarketData::BaseProvider`.
- **Auth tokens:** JWTs are stateless; adding a refresh-token table / revocation list is recommended for multi-device enterprise deployments.
