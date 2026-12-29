import { Link } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import {
  Area,
  AreaChart,
  CartesianGrid,
  Cell,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { apiRequest } from "@/api/client";
import { useAccount } from "@/context/AccountContext";
import {
  AlertBox,
  Badge,
  Card,
  CardBody,
  CardHeader,
  CardTitle,
  EmptyState,
  StatCard,
  StatusPill,
} from "@/components/ui/primitives";
import { formatCurrency, formatNumber, formatPct, formatTimestamp, pnlTone } from "@/lib/utils";
import type { EquityPoint, FillRecord, PortfolioSnapshot, StrategyRecord } from "@/types/api";

const SLICE_COLORS = ["#3B82F6", "#10B981", "#8B5CF6", "#F59E0B", "#06B6D4", "#64748B"];

export function DashboardPage() {
  const { activeAccountId } = useAccount();

  const portfolioQuery = useQuery({
    queryKey: ["portfolio", activeAccountId],
    queryFn: async () => (await apiRequest<{ data: PortfolioSnapshot }>(`/accounts/${activeAccountId}/portfolio`)).data,
    enabled: Boolean(activeAccountId),
  });

  const curveQuery = useQuery({
    queryKey: ["equity-curve", activeAccountId],
    queryFn: async () => (await apiRequest<{ data: EquityPoint[] }>(`/accounts/${activeAccountId}/equity_curve?days=90`)).data,
    enabled: Boolean(activeAccountId),
  });

  const fillsQuery = useQuery({
    queryKey: ["recent-fills", activeAccountId],
    queryFn: async () => (await apiRequest<{ data: FillRecord[] }>(`/accounts/${activeAccountId}/fills?per_page=6`)).data,
    enabled: Boolean(activeAccountId),
  });

  const strategiesQuery = useQuery({
    queryKey: ["strategies", activeAccountId],
    queryFn: async () => (await apiRequest<{ data: StrategyRecord[] }>(`/accounts/${activeAccountId}/strategies`)).data,
    enabled: Boolean(activeAccountId),
  });

  if (!activeAccountId) {
    return <EmptyState title="No trading account selected" description="Create a paper trading account in Settings to begin." />;
  }

  if (portfolioQuery.isLoading) {
    return <div className="text-sm text-muted-foreground py-10">Loading portfolio analytics...</div>;
  }

  if (portfolioQuery.isError || !portfolioQuery.data) {
    return <AlertBox tone="loss">Failed to load portfolio summary: {(portfolioQuery.error as Error)?.message}</AlertBox>;
  }

  const p = portfolioQuery.data;
  const chartData = (curveQuery.data ?? []).map((pt) => ({
    date: pt.date,
    equity: Number(pt.equity),
  }));
  const pieData = p.allocation
    .map((a) => ({ name: a.symbol, value: Number(a.value), pct: a.percentage }))
    .filter((a) => a.value > 0);
  const strategies = (strategiesQuery.data ?? []).slice(0, 5);
  const fills = fillsQuery.data ?? [];

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-xl font-semibold tracking-tight">{p.account_name}</h1>
          <p className="text-xs text-muted-foreground mt-0.5">{p.data_notice}</p>
        </div>
        <div className="flex items-center gap-2">
          <Badge tone={p.ledger_balanced ? "gain" : "loss"}>
            {p.ledger_balanced ? "LEDGER BALANCED" : "LEDGER IMBALANCE"}
          </Badge>
          <Badge tone="neutral">{p.open_orders_count} OPEN ORDERS</Badge>
        </div>
      </div>

      {/* KPI Strip */}
      <div className="grid grid-cols-2 md:grid-cols-3 xl:grid-cols-6 gap-3">
        <StatCard
          label="Total Portfolio"
          value={formatCurrency(p.total_value)}
          sub={`Total Return ${formatPct(p.total_return_pct)}`}
        />
        <StatCard label="Available Cash" value={formatCurrency(p.cash_balance)} sub={`Initial ${formatCurrency(p.initial_cash, 0)}`} />
        <StatCard
          label="Invested Value"
          value={formatCurrency(p.invested_value)}
          sub={`Exposure ${formatPct(Number(p.exposure_ratio) * 100, 1).replace("+", "")}`}
        />
        <StatCard
          label="Unrealized P&L"
          value={formatCurrency(p.unrealized_pnl)}
          toneClass={pnlTone(p.unrealized_pnl)}
          sub={`Cost basis ${formatCurrency(p.cost_basis_total, 0)}`}
        />
        <StatCard
          label="Realized P&L"
          value={formatCurrency(p.realized_pnl)}
          toneClass={pnlTone(p.realized_pnl)}
          sub={`Fees paid ${formatCurrency(p.total_fees)}`}
        />
        <StatCard
          label="Daily Return"
          value={formatCurrency(p.daily_pnl)}
          toneClass={pnlTone(p.daily_pnl)}
          sub={formatPct(p.daily_return_pct)}
        />
      </div>

      {/* Charts */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <Card className="lg:col-span-2">
          <CardHeader>
            <CardTitle>Portfolio Equity Curve (90d)</CardTitle>
            <span className="text-[11px] font-mono text-muted-foreground">Historical Simulation</span>
          </CardHeader>
          <CardBody>
            <div className="h-72">
              <ResponsiveContainer width="100%" height="100%">
                <AreaChart data={chartData}>
                  <defs>
                    <linearGradient id="eqFill" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="5%" stopColor="#3B82F6" stopOpacity={0.35} />
                      <stop offset="95%" stopColor="#3B82F6" stopOpacity={0.02} />
                    </linearGradient>
                  </defs>
                  <CartesianGrid strokeDasharray="3 3" stroke="#1E293B" />
                  <XAxis dataKey="date" tick={{ fill: "#94A3B8", fontSize: 11 }} tickLine={false} minTickGap={24} />
                  <YAxis
                    tick={{ fill: "#94A3B8", fontSize: 11 }}
                    tickLine={false}
                    domain={["auto", "auto"]}
                    tickFormatter={(v) => `$${Math.round(v / 1000)}k`}
                  />
                  <Tooltip
                    contentStyle={{ backgroundColor: "#0F172A", border: "1px solid #334155", borderRadius: 6, fontSize: 12 }}
                    formatter={(v: number) => [formatCurrency(v), "Equity"]}
                  />
                  <Area type="monotone" dataKey="equity" stroke="#3B82F6" strokeWidth={2} fill="url(#eqFill)" />
                </AreaChart>
              </ResponsiveContainer>
            </div>
          </CardBody>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Asset Allocation</CardTitle>
          </CardHeader>
          <CardBody>
            {pieData.length === 0 ? (
              <EmptyState title="No assets" description="Fund your account to see allocation." />
            ) : (
              <div className="space-y-4">
                <div className="h-44">
                  <ResponsiveContainer width="100%" height="100%">
                    <PieChart>
                      <Pie data={pieData} dataKey="value" nameKey="name" innerRadius={48} outerRadius={72} paddingAngle={2}>
                        {pieData.map((entry, idx) => (
                          <Cell key={entry.name} fill={SLICE_COLORS[idx % SLICE_COLORS.length]} />
                        ))}
                      </Pie>
                      <Tooltip
                        contentStyle={{ backgroundColor: "#0F172A", border: "1px solid #334155", borderRadius: 6, fontSize: 12 }}
                        formatter={(v: number) => formatCurrency(v)}
                      />
                    </PieChart>
                  </ResponsiveContainer>
                </div>
                <div className="space-y-1.5">
                  {pieData.map((s, idx) => (
                    <div key={s.name} className="flex items-center justify-between text-xs">
                      <span className="inline-flex items-center gap-2">
                        <span
                          className="h-2.5 w-2.5 rounded-sm"
                          style={{ backgroundColor: SLICE_COLORS[idx % SLICE_COLORS.length] }}
                        />
                        <span className="font-mono font-medium">{s.name}</span>
                      </span>
                      <span className="font-mono tabular-nums text-muted-foreground">
                        {formatCurrency(s.value, 0)} ({s.pct}%)
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </CardBody>
        </Card>
      </div>

      {/* Bottom Tables */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        <Card>
          <CardHeader>
            <CardTitle>Recent Executions</CardTitle>
            <Link to="/fills" className="text-xs text-blue-400 hover:underline">
              View all
            </Link>
          </CardHeader>
          <div className="overflow-x-auto">
            {fills.length === 0 ? (
              <EmptyState title="No executions yet" description="Submit an order or evaluate an active strategy." />
            ) : (
              <table className="w-full text-xs">
                <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                  <tr>
                    <th className="px-4 py-2.5 text-left">Symbol</th>
                    <th className="px-4 py-2.5 text-left">Side</th>
                    <th className="px-4 py-2.5 text-right">Qty</th>
                    <th className="px-4 py-2.5 text-right">Exec Price</th>
                    <th className="px-4 py-2.5 text-right">Executed</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border/60 font-mono tabular-nums">
                  {fills.map((f) => (
                    <tr key={f.id} className="hover:bg-secondary/30">
                      <td className="px-4 py-2.5 font-semibold text-foreground">{f.symbol}</td>
                      <td className="px-4 py-2.5"><StatusPill status={f.side} /></td>
                      <td className="px-4 py-2.5 text-right">{formatNumber(f.quantity, 2)}</td>
                      <td className="px-4 py-2.5 text-right">{formatCurrency(f.execution_price)}</td>
                      <td className="px-4 py-2.5 text-right text-muted-foreground font-sans">{formatTimestamp(f.executed_at).slice(0, 16)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Configured Strategies</CardTitle>
            <Link to="/strategies" className="text-xs text-blue-400 hover:underline">
              Manage
            </Link>
          </CardHeader>
          <div className="overflow-x-auto">
            {strategies.length === 0 ? (
              <EmptyState title="No strategies configured" description="Create a Moving Average Crossover or RSI strategy." />
            ) : (
              <table className="w-full text-xs">
                <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                  <tr>
                    <th className="px-4 py-2.5 text-left">Name</th>
                    <th className="px-4 py-2.5 text-left">Symbol</th>
                    <th className="px-4 py-2.5 text-left">Type</th>
                    <th className="px-4 py-2.5 text-right">Status</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border/60">
                  {strategies.map((s) => (
                    <tr key={s.id} className="hover:bg-secondary/30">
                      <td className="px-4 py-2.5 font-medium text-foreground">{s.name}</td>
                      <td className="px-4 py-2.5 font-mono">{s.symbol}</td>
                      <td className="px-4 py-2.5 text-muted-foreground">{s.strategy_type.replaceAll("_", " ")}</td>
                      <td className="px-4 py-2.5 text-right"><StatusPill status={s.status} /></td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        </Card>
      </div>
    </div>
  );
}
