import React, { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Play } from "lucide-react";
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
  StatusPill,
  ToggleSwitch,
} from "@/components/ui/primitives";
import { formatCurrency, formatTimestamp, pnlTone } from "@/lib/utils";
import type { SignalRecord, StrategyRecord } from "@/types/api";

function describeConfig({ strategy_type, configuration: c }: StrategyRecord) {
  return strategy_type === "rsi"
    ? `RSI ${c.period ?? 14} · ${c.oversold_threshold ?? 30}/${c.overbought_threshold ?? 70} · qty ${c.order_quantity ?? 10}`
    : `SMA ${c.short_window ?? 10}/${c.long_window ?? 30} · qty ${c.order_quantity ?? 10}`;
}

export function StrategiesPage() {
  const { activeAccountId } = useAccount();
  const queryClient = useQueryClient();

  const [name, setName] = useState("");
  const [strategyType, setStrategyType] = useState<"moving_average_crossover" | "rsi">("moving_average_crossover");
  const [symbol, setSymbol] = useState("AAPL");
  const [shortWindow, setShortWindow] = useState("10");
  const [longWindow, setLongWindow] = useState("30");
  const [period, setPeriod] = useState("14");
  const [oversold, setOversold] = useState("30");
  const [overbought, setOverbought] = useState("70");
  const [orderQty, setOrderQty] = useState("15");
  const [feedback, setFeedback] = useState<{ tone: "gain" | "loss" | "info"; text: string } | null>(null);

  const strategiesQuery = useQuery({
    queryKey: ["strategies", activeAccountId],
    queryFn: async () => (await apiRequest<{ data: StrategyRecord[] }>(`/accounts/${activeAccountId}/strategies`)).data,
    enabled: Boolean(activeAccountId),
  });

  const signalsQuery = useQuery({
    queryKey: ["signals", activeAccountId],
    queryFn: async () => (await apiRequest<{ data: SignalRecord[] }>(`/accounts/${activeAccountId}/signals?per_page=30`)).data,
    enabled: Boolean(activeAccountId),
  });

  const refresh = () => {
    void queryClient.invalidateQueries({ queryKey: ["strategies", activeAccountId] });
    void queryClient.invalidateQueries({ queryKey: ["signals", activeAccountId] });
    void queryClient.invalidateQueries({ queryKey: ["orders", activeAccountId] });
    void queryClient.invalidateQueries({ queryKey: ["portfolio", activeAccountId] });
  };

  const createMutation = useMutation({
    mutationFn: () => {
      const configuration =
        strategyType === "moving_average_crossover"
          ? {
              short_window: Number(shortWindow),
              long_window: Number(longWindow),
              order_quantity: Number(orderQty),
            }
          : {
              period: Number(period),
              oversold_threshold: Number(oversold),
              overbought_threshold: Number(overbought),
              order_quantity: Number(orderQty),
            };
      return apiRequest<{ data: StrategyRecord }>(`/accounts/${activeAccountId}/strategies`, {
        method: "POST",
        body: JSON.stringify({
          name,
          strategy_type: strategyType,
          symbol,
          status: "active",
          configuration,
        }),
      });
    },
    onSuccess: (res) => {
      setName("");
      setFeedback({ tone: "gain", text: `Created strategy "${res.data.name}".` });
      refresh();
    },
    onError: (err) => setFeedback({ tone: "loss", text: (err as Error).message }),
  });

  const toggleMutation = useMutation({
    mutationFn: ({ id, enable }: { id: number; enable: boolean }) =>
      apiRequest(`/accounts/${activeAccountId}/strategies/${id}/${enable ? "enable" : "disable"}`, {
        method: "POST",
      }),
    onSuccess: () => refresh(),
    onError: (err) => setFeedback({ tone: "loss", text: (err as Error).message }),
  });

  const evaluateMutation = useMutation({
    mutationFn: (id: number) =>
      apiRequest<{ message: string; signal: SignalRecord | null }>(
        `/accounts/${activeAccountId}/strategies/${id}/evaluate`,
        { method: "POST" }
      ),
    onSuccess: (res) => {
      setFeedback({ tone: res.signal ? "gain" : "info", text: res.message });
      refresh();
    },
    onError: (err) => setFeedback({ tone: "loss", text: (err as Error).message }),
  });

  const handleCreate = (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    createMutation.mutate();
  };

  const strategies = strategiesQuery.data ?? [];
  const signals = signalsQuery.data ?? [];

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-semibold tracking-tight">Algorithmic Strategies</h1>
        <p className="text-xs text-muted-foreground mt-0.5">
          Configure Moving Average Crossover or RSI strategies. Signals are deduplicated per bar and routed through risk controls.
        </p>
      </div>

      {feedback && <AlertBox tone={feedback.tone}>{feedback.text}</AlertBox>}

      <div className="grid grid-cols-1 xl:grid-cols-3 gap-5">
        <Card>
          <CardHeader>
            <CardTitle>Create Strategy</CardTitle>
          </CardHeader>
          <CardBody>
            <form onSubmit={handleCreate} className="space-y-3">
              <div>
                <Label htmlFor="strat-name">Strategy Name</Label>
                <Input
                  id="strat-name"
                  placeholder="SPY SMA 10/30 Trend"
                  value={name}
                  onChange={(e) => setName(e.target.value)}
                  required
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <Label htmlFor="strat-type">Type</Label>
                  <Select
                    id="strat-type"
                    value={strategyType}
                    onChange={(e) => setStrategyType(e.target.value as "moving_average_crossover" | "rsi")}
                  >
                    <option value="moving_average_crossover">MA Crossover</option>
                    <option value="rsi">RSI Mean Reversion</option>
                  </Select>
                </div>
                <div>
                  <Label htmlFor="strat-symbol">Symbol</Label>
                  <Select id="strat-symbol" value={symbol} onChange={(e) => setSymbol(e.target.value)}>
                    {["AAPL", "MSFT", "NVDA", "SPY", "QQQ", "BTC-USD"].map((s) => (
                      <option key={s} value={s}>{s}</option>
                    ))}
                  </Select>
                </div>
              </div>

              {strategyType === "moving_average_crossover" ? (
                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <Label htmlFor="short-w">Short Window</Label>
                    <Input id="short-w" type="number" min="2" value={shortWindow} onChange={(e) => setShortWindow(e.target.value)} required />
                  </div>
                  <div>
                    <Label htmlFor="long-w">Long Window</Label>
                    <Input id="long-w" type="number" min="3" value={longWindow} onChange={(e) => setLongWindow(e.target.value)} required />
                  </div>
                </div>
              ) : (
                <div className="grid grid-cols-3 gap-2">
                  <div>
                    <Label htmlFor="rsi-p">Period</Label>
                    <Input id="rsi-p" type="number" min="2" value={period} onChange={(e) => setPeriod(e.target.value)} required />
                  </div>
                  <div>
                    <Label htmlFor="rsi-os">Oversold</Label>
                    <Input id="rsi-os" type="number" min="1" max="99" value={oversold} onChange={(e) => setOversold(e.target.value)} required />
                  </div>
                  <div>
                    <Label htmlFor="rsi-ob">Overbought</Label>
                    <Input id="rsi-ob" type="number" min="1" max="99" value={overbought} onChange={(e) => setOverbought(e.target.value)} required />
                  </div>
                </div>
              )}

              <div>
                <Label htmlFor="strat-qty">Order Quantity</Label>
                <Input id="strat-qty" type="number" min="0.01" step="0.01" value={orderQty} onChange={(e) => setOrderQty(e.target.value)} required />
              </div>

              <Button type="submit" className="w-full" disabled={createMutation.isPending}>
                {createMutation.isPending ? "Creating..." : "Create & Activate Strategy"}
              </Button>
            </form>
          </CardBody>
        </Card>

        <Card className="xl:col-span-2">
          <CardHeader>
            <CardTitle>Active &amp; Paused Strategies ({strategies.length})</CardTitle>
          </CardHeader>
          <div className="overflow-x-auto">
            {strategies.length === 0 ? (
              <EmptyState title="No strategies yet" description="Create your first algorithmic strategy using the form." />
            ) : (
              <table className="w-full text-xs">
                <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                  <tr>
                    <th className="px-4 py-2.5 text-left">Name / Config</th>
                    <th className="px-4 py-2.5 text-left">Symbol</th>
                    <th className="px-4 py-2.5 text-right">Signals / Orders</th>
                    <th className="px-4 py-2.5 text-right">Realized P&amp;L</th>
                    <th className="px-4 py-2.5 text-right">Win Rate</th>
                    <th className="px-4 py-2.5 text-left">Enabled</th>
                    <th className="px-4 py-2.5 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border/60">
                  {strategies.map((s) => (
                    <tr key={s.id} className="hover:bg-secondary/30">
                      <td className="px-4 py-3">
                        <p className="font-medium text-foreground">{s.name}</p>
                        <p className="font-mono text-[10px] text-muted-foreground mt-0.5">
                          {describeConfig(s)}
                        </p>
                      </td>
                      <td className="px-4 py-3 font-mono font-semibold">{s.symbol}</td>
                      <td className="px-4 py-3 text-right font-mono tabular-nums">
                        {s.signals_count} / {s.orders_count}
                      </td>
                      <td className="px-4 py-3 text-right font-mono tabular-nums">
                        <span className={pnlTone(s.performance?.realized_pnl ?? "0")}>
                          {formatCurrency(s.performance?.realized_pnl ?? "0")}
                        </span>
                        <p className="text-[10px] text-muted-foreground whitespace-nowrap">
                          Fees {formatCurrency(s.performance?.total_fees ?? "0")}
                        </p>
                      </td>
                      <td className="px-4 py-3 text-right font-mono tabular-nums">
                        {s.performance && s.performance.winning_trades + s.performance.losing_trades > 0
                          ? `${Number(s.performance.win_rate_pct).toFixed(0)}% (${s.performance.winning_trades}W / ${s.performance.losing_trades}L)`
                          : "—"}
                      </td>
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-2">
                          <ToggleSwitch
                            checked={s.status === "active"}
                            label={`Toggle ${s.name}`}
                            onChange={(next) => toggleMutation.mutate({ id: s.id, enable: next })}
                          />
                          <StatusPill status={s.status} />
                        </div>
                      </td>
                      <td className="px-4 py-3 text-right">
                        <Button
                          size="sm"
                          variant="outline"
                          disabled={s.status !== "active" || evaluateMutation.isPending}
                          onClick={() => evaluateMutation.mutate(s.id)}
                        >
                          <Play className="h-3 w-3" /> Evaluate
                        </Button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        </Card>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>Generated Signal History ({signals.length})</CardTitle>
        </CardHeader>
        <div className="overflow-x-auto">
          {signals.length === 0 ? (
            <EmptyState title="No signals emitted yet" description="Active strategies emit BUY/SELL signals when crossover or RSI conditions trigger." />
          ) : (
            <table className="w-full text-xs">
              <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                <tr>
                  <th className="px-4 py-2.5 text-left">Strategy</th>
                  <th className="px-4 py-2.5 text-left">Symbol</th>
                  <th className="px-4 py-2.5 text-left">Signal</th>
                  <th className="px-4 py-2.5 text-right">Price</th>
                  <th className="px-4 py-2.5 text-left">Status</th>
                  <th className="px-4 py-2.5 text-right">Bar Timestamp</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border/60">
                {signals.map((sig) => (
                  <tr key={sig.id}>
                    <td className="px-4 py-2.5 font-medium">{sig.strategy_name}</td>
                    <td className="px-4 py-2.5 font-mono">{sig.symbol}</td>
                    <td className="px-4 py-2.5"><StatusPill status={sig.signal_type} /></td>
                    <td className="px-4 py-2.5 text-right font-mono">{formatCurrency(sig.price)}</td>
                    <td className="px-4 py-2.5">
                      <StatusPill status={sig.status} />
                      {sig.rejection_reason && (
                        <span className="ml-2 text-[10px] text-rose-400">{sig.rejection_reason}</span>
                      )}
                    </td>
                    <td className="px-4 py-2.5 text-right text-muted-foreground">{formatTimestamp(sig.market_timestamp)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </Card>
    </div>
  );
}
