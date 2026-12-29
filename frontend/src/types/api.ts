export interface User {
  id: number;
  email: string;
  full_name: string;
  created_at: string;
}

export interface TradingAccount {
  id: number;
  name: string;
  currency: string;
  initial_cash: string;
  cash_balance: string;
  default_slippage_bps: string;
  default_fee_bps: string;
  status: string;
  trading_allowed: boolean;
  kill_switch_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface PositionSnapshot {
  id: number;
  symbol: string;
  quantity: string;
  average_entry_price: string;
  current_price: string;
  cost_basis: string;
  market_value: string;
  unrealized_pnl: string;
  realized_pnl: string;
  return_pct: string;
  updated_at: string;
}

export interface AllocationSlice {
  symbol: string;
  value: string;
  percentage: string;
}

export interface PortfolioSnapshot {
  account_id: number;
  account_name: string;
  currency: string;
  trading_status: "enabled" | "halted";
  kill_switch_active: boolean;
  initial_cash: string;
  cash_balance: string;
  invested_value: string;
  cost_basis_total: string;
  total_value: string;
  unrealized_pnl: string;
  realized_pnl: string;
  total_fees: string;
  total_return: string;
  total_return_pct: string;
  daily_pnl: string;
  daily_return_pct: string;
  exposure_ratio: string;
  ledger_balanced: boolean;
  open_orders_count: number;
  active_strategies_count: number;
  positions: PositionSnapshot[];
  allocation: AllocationSlice[];
  data_notice: string;
}

export interface EquityPoint {
  date: string;
  equity: string;
  cash: string;
  invested?: string;
  position_value?: string;
  close?: string;
}

export interface OrderRecord {
  id: number;
  account_id: number;
  strategy_id: number | null;
  strategy_signal_id: number | null;
  symbol: string;
  side: "BUY" | "SELL";
  order_type: "MARKET" | "LIMIT";
  quantity: string;
  filled_quantity: string;
  remaining_quantity: string;
  limit_price: string | null;
  status: "pending" | "partially_filled" | "filled" | "cancelled" | "rejected";
  idempotency_key: string;
  rejection_reason: string | null;
  cancelled_at: string | null;
  filled_at: string | null;
  created_at: string;
  updated_at: string;
}

export interface FillRecord {
  id: number;
  order_id: number;
  account_id: number;
  symbol: string;
  side: "BUY" | "SELL";
  quantity: string;
  execution_price: string;
  notional_value: string;
  fee: string;
  slippage: string;
  realized_pnl: string;
  execution_key: string;
  ledger_transaction_id: string | null;
  executed_at: string;
  ledger_entries?: LedgerEntryRecord[];
}

export interface LedgerEntryRecord {
  id: number;
  account_id?: number;
  fill_id?: number | null;
  transaction_id: string;
  account_type: "cash" | "securities" | "trading_fees" | "realized_pnl" | "equity_capital";
  entry_type: "DEBIT" | "CREDIT";
  amount: string;
  debit: string;
  credit: string;
  currency?: string;
  description: string;
  reverses_transaction_id?: string | null;
  created_at: string;
}

export interface LedgerSummary {
  cash: string;
  securities_cost: string;
  trading_fees: string;
  equity_capital: string;
  realized_pnl: string;
  total_debits: string;
  total_credits: string;
  trial_balance_diff: string;
  balanced: boolean;
}

export interface StrategyRecord {
  id: number;
  account_id: number;
  name: string;
  strategy_type: "moving_average_crossover" | "rsi";
  symbol: string;
  configuration: Record<string, number | string>;
  status: "active" | "paused" | "archived";
  signals_count: number;
  orders_count: number;
  filled_orders_count: number;
  performance?: {
    realized_pnl: string;
    total_fees: string;
    winning_trades: number;
    losing_trades: number;
    win_rate_pct: string;
  };
  last_evaluated_at: string | null;
  last_signal_at: string | null;
  created_at: string;
  updated_at: string;
}

export interface SignalRecord {
  id: number;
  strategy_id: number;
  strategy_name: string;
  symbol: string;
  signal_type: "BUY" | "SELL";
  price: string;
  status: "generated" | "ordered" | "rejected" | "skipped";
  rejection_reason: string | null;
  metadata: Record<string, unknown>;
  market_timestamp: string;
  created_at: string;
}

export interface BacktestMetrics {
  initial_capital: string;
  final_portfolio_value: string;
  total_return: string;
  total_return_pct: string;
  max_drawdown_pct: string;
  number_of_trades: number;
  winning_trades: number;
  losing_trades: number;
  win_rate_pct: string;
  total_fees: string;
  gross_profit: string;
  gross_loss: string;
  profit_factor: string | null;
}

export interface BacktestTrade {
  timestamp: string;
  side: "BUY" | "SELL";
  symbol: string;
  quantity: string;
  execution_price: string;
  fee: string;
  slippage: string;
  realized_pnl: string;
}

export interface BacktestRunRecord {
  id: number;
  account_id: number;
  strategy_id: number | null;
  strategy_type: "moving_average_crossover" | "rsi";
  symbol: string;
  start_date: string;
  end_date: string;
  initial_capital: string;
  parameters: Record<string, number | string>;
  slippage_bps: string;
  fee_bps: string;
  status: "pending" | "running" | "completed" | "failed";
  metrics: BacktestMetrics;
  error_message: string | null;
  completed_at: string | null;
  created_at: string;
  equity_curve?: EquityPoint[];
  trades?: BacktestTrade[];
}

export interface RiskSettingsRecord {
  id: number;
  account_id: number;
  max_position_size: string;
  max_order_quantity: string;
  max_daily_loss: string;
  max_portfolio_exposure: string;
  max_open_orders: number;
  trading_enabled: boolean;
  kill_switch_active: boolean;
  kill_switch_reason: string | null;
  kill_switch_activated_at: string | null;
  updated_at: string;
}

export interface ReconciliationCheck {
  name: string;
  description: string;
  passed: boolean;
  transactions_checked?: number;
}

export interface ReconciliationDiscrepancy {
  check: string;
  severity: string;
  message: string;
  diff?: string;
}

export interface ReconciliationReportRecord {
  id: number;
  account_id: number;
  status: "passed" | "failed";
  severity: "none" | "warning" | "critical";
  triggered_by: string;
  checks_performed: number;
  discrepancies_count: number;
  checks: ReconciliationCheck[];
  discrepancies: ReconciliationDiscrepancy[];
  summary: Record<string, string | number>;
  executed_at: string;
}

export interface AuditEventRecord {
  id: number;
  event_type: string;
  severity: "info" | "warning" | "error" | "critical";
  entity_type: string | null;
  entity_id: number | null;
  message: string;
  payload: Record<string, unknown>;
  created_at: string;
}

export interface MarketSymbolInfo {
  symbol: string;
  bars_count: number;
  latest_close: string;
  latest_timestamp: string;
  source: string;
  is_simulated: boolean;
  start_at: string;
  end_at: string;
}

export interface PaginationMeta {
  page: number;
  per_page: number;
  total: number;
  total_pages: number;
}
