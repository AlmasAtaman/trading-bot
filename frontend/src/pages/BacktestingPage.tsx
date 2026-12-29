import React, { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Area,
  AreaChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { apiRequest } from "@/api/client";
import { useAccount } from "@/context/AccountContext";
import {
  AlertBox,
  Button,
  Card,
  CardBody,
  CardHeader,
  CardTitle,
  EmptyState,
  Input,
  Label,
  Select,
  StatCard,
  StatusPill,
} from "@/components/ui/primitives";
import { formatCurrency, formatNumber, formatPct, formatTimestamp, pnlTone } from "@/lib/utils";
import type { BacktestRunRecord } from "@/types/api";

export function BacktestingPage() {
  const { activeAccountId } = useAccount();
  const queryClient = useQueryClient();

  const [strategyType, setStrategyType] = useState<"moving_average_crossover" | "rsi">("moving_average_crossover");
  const [symbol, setSymbol] = useState("NVDA");
  const [startDate, setStartDate] = useState("2026-01-01");
  const [endDate, setEndDate] = useState("2026-12-28");
  const [initialCapital, setInitialCapital] = useState("50000");
  const [shortWindow, setShortWindow] = useState("8");
  const [longWindow, setLongWindow] = useState("21");
  const [period, setPeriod] = useState("14");
  const [oversold, setOversold] = useState("30");
  const [overbought, setOverbought] = useState("70");
  const [orderQty, setOrderQty] = useState("40");
  const [slippageBps, setSlippageBps] = useState("5");
  const [feeBps, setFeeBps] = useState("10");
  const [selectedRunId, setSelectedRunId] = useState<number | null>(null);
  const [error, setError] = useState<string | null>(null);

  const runsQuery = useQuery({
    queryKey: ["backtests", activeAccountId],
    queryFn: async () => (await apiRequest<{ data: BacktestRunRecord[] }>(`/accounts/${activeAccountId}/backtests`)).data,
    enabled: Boolean(activeAccountId),
  });

  const activeRunId = selectedRunId ?? runsQuery.data?.[0]?.id ?? null;

  const detailQuery = useQuery({
    queryKey: ["backtest-detail", activeAccountId, activeRunId],
    queryFn: async () =>
      (await apiRequest<{ data: BacktestRunRecord }>(`/accounts/${activeAccountId}/backtests/${activeRunId}`)).data,
    enabled: Boolean(activeAccountId && activeRunId),
  });

  const runMutation = useMutation({
    mutationFn: () => {
      const parameters =
        strategyType === "moving_average_crossover"
          ? { short_window: Number(shortWindow), long_window: Number(longWindow), order_quantity: Number(orderQty) }
          : {
              period: Number(period),
              oversold_threshold: Number(oversold),
              overbought_threshold: Number(overbought),
              order_quantity: Number(orderQty),
            };
      return apiRequest<{ data: BacktestRunRecord }>(`/accounts/${activeAccountId}/backtests`, {
        method: "POST",
        body: JSON.stringify({
          strategy_type: strategyType,
          symbol,
          start_date: startDate,
          end_date: endDate,
          initial_capital: initialCapital,
          slippage_bps: slippageBps,
          fee_bps: feeBps,
          parameters,
        }),
      });
    },
    onSuccess: (res) => {
      setError(null);
      setSelectedRunId(res.data.id);
      void queryClient.invalidateQueries({ queryKey: ["backtests", activeAccountId] });
      void queryClient.setQueryData(["backtest-detail", activeAccountId, res.data.id], res.data);
    },
    onError: (err) => setError((err as Error).message),
  });

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    runMutation.mutate();
  };

  const runs = runsQuery.data ?? [];
  const activeRun = detailQuery.data;
  const chartData = (activeRun?.equity_curve ?? []).map((pt) => ({
    date: pt.date,
    equity: Number(pt.equity),
  }));

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-semibold tracking-tight">Historical Backtesting</h1>
        <p className="text-xs text-muted-foreground mt-0.5">
          Deterministic simulation reusing production strategy &amp; pricing logic with strict zero look-ahead isolation.
        </p>
      </div>

      {error && <AlertBox tone="loss">{error}</AlertBox>}

      <div className="grid grid-cols-1 xl:grid-cols-3 gap-5">
        <Card>
          <CardHeader>
            <CardTitle>Run Configuration</CardTitle>
          </CardHeader>
          <CardBody>
            <form onSubmit={handleSubmit} className="space-y-3">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <Label htmlFor="bt-type">Strategy</Label>
                  <Select
                    id="bt-type"
                    value={strategyType}
                    onChange={(e) => setStrategyType(e.target.value as "moving_average_crossover" | "rsi")}
                  >
                    <option value="moving_average_crossover">MA Crossover</option>
                    <option value="rsi">RSI</option>
                  </Select>
                </div>
                <div>
                  <Label htmlFor="bt-symbol">Symbol</Label>
                  <Select id="bt-symbol" value={symbol} onChange={(e) => setSymbol(e.target.value)}>
                    {["AAPL", "MSFT", "NVDA", "SPY", "QQQ", "BTC-USD"].map((s) => (
                      <option key={s} value={s}>{s}</option>
                    ))}
                  </Select>
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <Label htmlFor="bt-start">Start Date</Label>
                  <Input id="bt-start" type="date" value={startDate} onChange={(e) => setStartDate(e.target.value)} required />
                </div>
                <div>
                  <Label htmlFor="bt-end">End Date</Label>
                  <Input id="bt-end" type="date" value={endDate} onChange={(e) => setEndDate(e.target.value)} required />
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <Label htmlFor="bt-cap">Initial Capital ($)</Label>
                  <Input id="bt-cap" type="number" min="100" value={initialCapital} onChange={(e) => setInitialCapital(e.target.value)} required />
                </div>
                <div>
                  <Label htmlFor="bt-qty">Order Qty</Label>
                  <Input id="bt-qty" type="number" min="0.01" step="0.01" value={orderQty} onChange={(e) => setOrderQty(e.target.value)} required />
                </div>
              </div>

              {strategyType === "moving_average_crossover" ? (
                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <Label htmlFor="bt-short">Short MA</Label>
                    <Input id="bt-short" type="number" min="2" value={shortWindow} onChange={(e) => setShortWindow(e.target.value)} required />
                  </div>
                  <div>
                    <Label htmlFor="bt-long">Long MA</Label>
                    <Input id="bt-long" type="number" min="3" value={longWindow} onChange={(e) => setLongWindow(e.target.value)} required />
                  </div>
                </div>
              ) : (
                <div className="grid grid-cols-3 gap-2">
                  <div>
                    <Label htmlFor="bt-p">Period</Label>
                    <Input id="bt-p" type="number" min="2" value={period} onChange={(e) => setPeriod(e.target.value)} required />
                  </div>
                  <div>
                    <Label htmlFor="bt-os">Oversold</Label>
                    <Input id="bt-os" type="number" value={oversold} onChange={(e) => setOversold(e.target.value)} required />
                  </div>
                  <div>
                    <Label htmlFor="bt-ob">Overbought</Label>
                    <Input id="bt-ob" type="number" value={overbought} onChange={(e) => setOverbought(e.target.value)} required />
                  </div>
                </div>
              )}

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <Label htmlFor="bt-slip">Slippage (bps)</Label>
                  <Input id="bt-slip" type="number" min="0" step="0.5" value={slippageBps} onChange={(e) => setSlippageBps(e.target.value)} />
                </div>
                <div>
                  <Label htmlFor="bt-fee">Fee (bps)</Label>
                  <Input id="bt-fee" type="number" min="0" step="0.5" value={feeBps} onChange={(e) => setFeeBps(e.target.value)} />
                </div>
              </div>

              <Button type="submit" className="w-full" disabled={runMutation.isPending}>
                {runMutation.isPending ? "Running simulation..." : "Run Backtest"}
              </Button>
            </form>
          </CardBody>
        </Card>

        <div className="xl:col-span-2 space-y-4">
          {!activeRun ? (
            <Card>
              <EmptyState title="No backtest selected" description="Run a historical simulation to inspect equity curve and performance metrics." />
            </Card>
          ) : (
            <>
              <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
                <StatCard
                  label="Final Value"
                  value={formatCurrency(activeRun.metrics.final_portfolio_value)}
                  sub={`Initial ${formatCurrency(activeRun.metrics.initial_capital, 0)}`}
                />
                <StatCard
                  label="Total Return"
                  value={formatPct(activeRun.metrics.total_return_pct)}
                  toneClass={pnlTone(activeRun.metrics.total_return)}
                  sub={formatCurrency(activeRun.metrics.total_return)}
                />
                <StatCard
                  label="Max Drawdown"
                  value={`-${Number(activeRun.metrics.max_drawdown_pct).toFixed(2)}%`}
                  toneClass="text-loss"
                  sub={`Fees ${formatCurrency(activeRun.metrics.total_fees)}`}
                />
                <StatCard
                  label="Win Rate / PF"
                  value={`${activeRun.metrics.win_rate_pct}%`}
                  sub={`${activeRun.metrics.winning_trades}W / ${activeRun.metrics.losing_trades}L · PF ${activeRun.metrics.profit_factor ?? "N/A"}`}
                />
              </div>

              <Card>
                <CardHeader>
                  <CardTitle>
                    Run #{activeRun.id}: {activeRun.symbol} ({activeRun.strategy_type.replaceAll("_", " ")})
                  </CardTitle>
                  <StatusPill status={activeRun.status} />
                </CardHeader>
                <CardBody>
                  <div className="h-64">
                    <ResponsiveContainer width="100%" height="100%">
                      <AreaChart data={chartData}>
                        <defs>
                          <linearGradient id="btFill" x1="0" y1="0" x2="0" y2="1">
                            <stop offset="5%" stopColor="#10B981" stopOpacity={0.35} />
                            <stop offset="95%" stopColor="#10B981" stopOpacity={0.02} />
                          </linearGradient>
                        </defs>
                        <CartesianGrid strokeDasharray="3 3" stroke="#1E293B" />
                        <XAxis dataKey="date" tick={{ fill: "#94A3B8", fontSize: 11 }} minTickGap={24} />
                        <YAxis tick={{ fill: "#94A3B8", fontSize: 11 }} domain={["auto", "auto"]} tickFormatter={(v) => `$${Math.round(v / 1000)}k`} />
                        <Tooltip
                          contentStyle={{ backgroundColor: "#0F172A", border: "1px solid #334155", borderRadius: 6, fontSize: 12 }}
                          formatter={(v: number) => [formatCurrency(v), "Equity"]}
                        />
                        <Area type="monotone" dataKey="equity" stroke="#10B981" strokeWidth={2} fill="url(#btFill)" />
                      </AreaChart>
                    </ResponsiveContainer>
                  </div>
                </CardBody>
              </Card>

              <Card>
                <CardHeader>
                  <CardTitle>Simulated Trades ({activeRun.trades?.length ?? 0})</CardTitle>
                </CardHeader>
                <div className="overflow-x-auto max-h-60">
                  {(activeRun.trades ?? []).length === 0 ? (
                    <EmptyState title="No trades triggered" description="Try adjusting moving average windows or RSI thresholds." />
                  ) : (
                    <table className="w-full text-xs">
                      <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                        <tr>
                          <th className="px-4 py-2 text-left">Date</th>
                          <th className="px-4 py-2 text-left">Side</th>
                          <th className="px-4 py-2 text-right">Qty</th>
                          <th className="px-4 py-2 text-right">Exec Price</th>
                          <th className="px-4 py-2 text-right">Fee</th>
                          <th className="px-4 py-2 text-right">Realized P&amp;L</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-border/60 font-mono tabular-nums">
                        {(activeRun.trades ?? []).map((t, idx) => (
                          <tr key={`${t.timestamp}-${idx}`}>
                            <td className="px-4 py-2 font-sans text-muted-foreground">{formatTimestamp(t.timestamp).slice(0, 10)}</td>
                            <td className="px-4 py-2"><StatusPill status={t.side} /></td>
                            <td className="px-4 py-2 text-right">{formatNumber(t.quantity, 2)}</td>
                            <td className="px-4 py-2 text-right">{formatCurrency(t.execution_price)}</td>
                            <td className="px-4 py-2 text-right text-amber-400">{formatCurrency(t.fee)}</td>
                            <td className={`px-4 py-2 text-right ${pnlTone(t.realized_pnl)}`}>{formatCurrency(t.realized_pnl)}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  )}
                </div>
              </Card>
            </>
          )}
        </div>
      </div>

      {runs.length > 0 && (
        <Card>
          <CardHeader>
            <CardTitle>Saved Backtest Runs</CardTitle>
          </CardHeader>
          <div className="overflow-x-auto">
            <table className="w-full text-xs">
              <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                <tr>
                  <th className="px-4 py-2.5 text-left">ID</th>
                  <th className="px-4 py-2.5 text-left">Symbol</th>
                  <th className="px-4 py-2.5 text-left">Strategy</th>
                  <th className="px-4 py-2.5 text-left">Period</th>
                  <th className="px-4 py-2.5 text-right">Return</th>
                  <th className="px-4 py-2.5 text-right">Trades</th>
                  <th className="px-4 py-2.5 text-right">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border/60 font-mono tabular-nums">
                {runs.map((r) => (
                  <tr
                    key={r.id}
                    onClick={() => setSelectedRunId(r.id)}
                    className={`cursor-pointer hover:bg-secondary/40 ${r.id === activeRunId ? "bg-blue-600/10" : ""}`}
                  >
                    <td className="px-4 py-2.5 text-muted-foreground">#{r.id}</td>
                    <td className="px-4 py-2.5 font-semibold">{r.symbol}</td>
                    <td className="px-4 py-2.5 font-sans">{r.strategy_type.replaceAll("_", " ")}</td>
                    <td className="px-4 py-2.5 text-muted-foreground">{r.start_date} → {r.end_date}</td>
                    <td className={`px-4 py-2.5 text-right ${pnlTone(r.metrics?.total_return_pct)}`}>
                      {r.metrics?.total_return_pct ? formatPct(r.metrics.total_return_pct) : "—"}
                    </td>
                    <td className="px-4 py-2.5 text-right">{r.metrics?.number_of_trades ?? 0}</td>
                    <td className="px-4 py-2.5 text-right"><StatusPill status={r.status} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>
      )}
    </div>
  );
}
