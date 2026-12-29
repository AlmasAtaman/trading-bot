import React, { useEffect, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { RefreshCw } from "lucide-react";
import { ApiRequestError, apiRequest } from "@/api/client";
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
} from "@/components/ui/primitives";
import { formatCurrency, formatNumber, formatTimestamp, generateIdempotencyKey, shortUuid } from "@/lib/utils";
import type { MarketSymbolInfo, OrderRecord } from "@/types/api";

export function OrdersPage() {
  const { activeAccountId, refetchAccounts } = useAccount();
  const queryClient = useQueryClient();

  const [symbol, setSymbol] = useState("AAPL");
  const [side, setSide] = useState<"BUY" | "SELL">("BUY");
  const [orderType, setOrderType] = useState<"MARKET" | "LIMIT">("MARKET");
  const [quantity, setQuantity] = useState("10");
  const [limitPrice, setLimitPrice] = useState("");
  const [executeNow, setExecuteNow] = useState(true);
  const [idempotencyKey, setIdempotencyKey] = useState(() => generateIdempotencyKey("ord"));
  const [feedback, setFeedback] = useState<{ tone: "gain" | "loss" | "info"; text: string } | null>(null);

  // A changed ticket is a new order, so it needs its own key; an unchanged one stays replay-safe.
  useEffect(() => {
    setIdempotencyKey(generateIdempotencyKey("ord"));
  }, [activeAccountId, symbol, side, orderType, quantity, limitPrice, executeNow]);

  const symbolsQuery = useQuery({
    queryKey: ["market-symbols"],
    queryFn: async () => (await apiRequest<{ data: MarketSymbolInfo[] }>("/market_data/symbols")).data,
  });

  const ordersQuery = useQuery({
    queryKey: ["orders", activeAccountId],
    queryFn: async () => (await apiRequest<{ data: OrderRecord[] }>(`/accounts/${activeAccountId}/orders?per_page=50`)).data,
    enabled: Boolean(activeAccountId),
  });

  const invalidateTrading = () => {
    void queryClient.invalidateQueries({ queryKey: ["orders", activeAccountId] });
    void queryClient.invalidateQueries({ queryKey: ["portfolio", activeAccountId] });
    void queryClient.invalidateQueries({ queryKey: ["recent-fills", activeAccountId] });
    void queryClient.invalidateQueries({ queryKey: ["fills", activeAccountId] });
    void queryClient.invalidateQueries({ queryKey: ["ledger", activeAccountId] });
    void queryClient.invalidateQueries({ queryKey: ["ledger-summary", activeAccountId] });
    refetchAccounts();
  };

  const createMutation = useMutation({
    mutationFn: async () =>
      apiRequest<{ data: OrderRecord; idempotent_replay?: boolean; message?: string }>(
        `/accounts/${activeAccountId}/orders`,
        {
          method: "POST",
          idempotencyKey,
          body: JSON.stringify({
            symbol,
            side,
            order_type: orderType,
            quantity,
            limit_price: orderType === "LIMIT" ? limitPrice : undefined,
            execute_immediately: executeNow,
          }),
        }
      ),
    onSuccess: (res) => {
      if (res.idempotent_replay) {
        setFeedback({ tone: "info", text: `Idempotent replay: returned existing order #${res.data.id} (${res.data.status}). No duplicate created.` });
      } else {
        setFeedback({ tone: "gain", text: `Order #${res.data.id} ${res.data.status.toUpperCase()} (${res.data.side} ${res.data.quantity} ${res.data.symbol}).` });
      }
      invalidateTrading();
    },
    onError: (err) => {
      setFeedback({ tone: "loss", text: (err as Error).message });
      // The server answered, so the next attempt is a new order. After a network
      // failure keep the key: the order may exist and a retry must not duplicate it.
      if (err instanceof ApiRequestError && err.status < 500) {
        setIdempotencyKey(generateIdempotencyKey("ord"));
        invalidateTrading();
      }
    },
  });

  const cancelMutation = useMutation({
    mutationFn: (id: number) =>
      apiRequest(`/accounts/${activeAccountId}/orders/${id}/cancel`, { method: "POST" }),
    onSuccess: () => {
      setFeedback({ tone: "info", text: "Order cancelled." });
      invalidateTrading();
    },
    onError: (err) => setFeedback({ tone: "loss", text: (err as Error).message }),
  });

  const executeMutation = useMutation({
    mutationFn: (id: number) =>
      apiRequest<{ executed: boolean; reason?: string; status: string }>(
        `/accounts/${activeAccountId}/orders/${id}/execute`,
        { method: "POST" }
      ),
    onSuccess: (res) => {
      setFeedback({
        tone: res.executed ? "gain" : "info",
        text: res.executed ? `Order executed (${res.status}).` : res.reason || "Order not eligible yet.",
      });
      invalidateTrading();
    },
    onError: (err) => setFeedback({ tone: "loss", text: (err as Error).message }),
  });

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    createMutation.mutate();
  };

  const symbols = symbolsQuery.data ?? [];
  const orders = ordersQuery.data ?? [];

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-semibold tracking-tight">Orders &amp; Execution Ticket</h1>
        <p className="text-xs text-muted-foreground mt-0.5">
          Every order requires an Idempotency-Key and passes server-side risk checks inside a row-locked transaction.
        </p>
      </div>

      {feedback && <AlertBox tone={feedback.tone}>{feedback.text}</AlertBox>}

      <div className="grid grid-cols-1 xl:grid-cols-3 gap-5">
        {/* Order Ticket */}
        <Card>
          <CardHeader>
            <CardTitle>Submit Paper Order</CardTitle>
          </CardHeader>
          <CardBody>
            <form onSubmit={handleSubmit} className="space-y-3.5">
              <div className="grid grid-cols-2 gap-2">
                <Button
                  type="button"
                  variant={side === "BUY" ? "success" : "outline"}
                  onClick={() => setSide("BUY")}
                >
                  BUY
                </Button>
                <Button
                  type="button"
                  variant={side === "SELL" ? "danger" : "outline"}
                  onClick={() => setSide("SELL")}
                >
                  SELL
                </Button>
              </div>

              <div>
                <Label htmlFor="order-symbol">Symbol</Label>
                <Select id="order-symbol" value={symbol} onChange={(e) => setSymbol(e.target.value)}>
                  {symbols.length > 0 ? (
                    symbols.map((s) => (
                      <option key={s.symbol} value={s.symbol}>
                        {s.symbol} — {formatCurrency(s.latest_close)} (hist)
                      </option>
                    ))
                  ) : (
                    ["AAPL", "MSFT", "NVDA", "SPY", "QQQ", "BTC-USD"].map((s) => (
                      <option key={s} value={s}>{s}</option>
                    ))
                  )}
                </Select>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <Label htmlFor="order-type">Order Type</Label>
                  <Select
                    id="order-type"
                    value={orderType}
                    onChange={(e) => setOrderType(e.target.value as "MARKET" | "LIMIT")}
                  >
                    <option value="MARKET">MARKET</option>
                    <option value="LIMIT">LIMIT</option>
                  </Select>
                </div>
                <div>
                  <Label htmlFor="order-qty">Quantity</Label>
                  <Input
                    id="order-qty"
                    type="number"
                    step="0.0001"
                    min="0.0001"
                    value={quantity}
                    onChange={(e) => setQuantity(e.target.value)}
                    required
                  />
                </div>
              </div>

              {orderType === "LIMIT" && (
                <div>
                  <Label htmlFor="order-limit">Limit Price (USD)</Label>
                  <Input
                    id="order-limit"
                    type="number"
                    step="0.01"
                    min="0.01"
                    value={limitPrice}
                    onChange={(e) => setLimitPrice(e.target.value)}
                    required
                  />
                </div>
              )}

              <div>
                <div className="flex items-center justify-between mb-1.5">
                  <Label htmlFor="idem-key" className="mb-0">Idempotency-Key</Label>
                  <button
                    type="button"
                    onClick={() => setIdempotencyKey(generateIdempotencyKey("ord"))}
                    className="inline-flex items-center gap-1 text-[11px] text-blue-400 hover:underline"
                  >
                    <RefreshCw className="h-3 w-3" /> Regenerate
                  </button>
                </div>
                <Input
                  id="idem-key"
                  className="font-mono text-xs"
                  value={idempotencyKey}
                  onChange={(e) => setIdempotencyKey(e.target.value)}
                  required
                />
                <p className="text-[10px] text-muted-foreground mt-1">
                  Submit twice with the same key to verify idempotent replay.
                </p>
              </div>

              {orderType === "MARKET" && (
                <label className="flex items-center gap-2 text-xs text-muted-foreground cursor-pointer">
                  <input
                    type="checkbox"
                    checked={executeNow}
                    onChange={(e) => setExecuteNow(e.target.checked)}
                    className="rounded border-border"
                  />
                  Execute fill immediately (otherwise queued via Sidekiq)
                </label>
              )}

              <Button type="submit" className="w-full" disabled={createMutation.isPending}>
                {createMutation.isPending ? "Submitting..." : `Place ${side} Order`}
              </Button>
            </form>
          </CardBody>
        </Card>

        {/* Orders Table */}
        <Card className="xl:col-span-2">
          <CardHeader>
            <CardTitle>Order Blotter ({orders.length})</CardTitle>
          </CardHeader>
          <div className="overflow-x-auto">
            {orders.length === 0 ? (
              <EmptyState title="No orders yet" description="Use the ticket on the left to submit your first simulated order." />
            ) : (
              <table className="w-full text-xs">
                <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                  <tr>
                    <th className="px-3 py-2.5 text-left">ID</th>
                    <th className="px-3 py-2.5 text-left">Symbol</th>
                    <th className="px-3 py-2.5 text-left">Side / Type</th>
                    <th className="px-3 py-2.5 text-right">Qty (Filled)</th>
                    <th className="px-3 py-2.5 text-left">Status</th>
                    <th className="px-3 py-2.5 text-left">Idempotency</th>
                    <th className="px-3 py-2.5 text-right">Created</th>
                    <th className="px-3 py-2.5 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border/60 font-mono tabular-nums">
                  {orders.map((o) => {
                    const isOpen = o.status === "pending" || o.status === "partially_filled";
                    return (
                      <tr key={o.id} className="hover:bg-secondary/30">
                        <td className="px-3 py-2.5 text-muted-foreground">#{o.id}</td>
                        <td className="px-3 py-2.5 font-semibold text-foreground">{o.symbol}</td>
                        <td className="px-3 py-2.5">
                          <span className={o.side === "BUY" ? "text-gain" : "text-loss"}>{o.side}</span>{" "}
                          <span className="text-muted-foreground">{o.order_type}</span>
                          {o.limit_price && <div className="text-[10px] text-muted-foreground">@{formatCurrency(o.limit_price)}</div>}
                        </td>
                        <td className="px-3 py-2.5 text-right">
                          {formatNumber(o.quantity, 2)}{" "}
                          <span className="text-muted-foreground">({formatNumber(o.filled_quantity, 2)})</span>
                        </td>
                        <td className="px-3 py-2.5">
                          <StatusPill status={o.status} />
                          {o.rejection_reason && (
                            <p className="font-sans text-[10px] text-rose-400 mt-0.5 max-w-[160px] truncate" title={o.rejection_reason}>
                              {o.rejection_reason}
                            </p>
                          )}
                        </td>
                        <td className="px-3 py-2.5 text-muted-foreground text-[10px]" title={o.idempotency_key}>
                          {shortUuid(o.idempotency_key)}
                        </td>
                        <td className="px-3 py-2.5 text-right font-sans text-muted-foreground whitespace-nowrap">
                          {formatTimestamp(o.created_at).slice(0, 16)}
                        </td>
                        <td className="px-3 py-2.5 text-right whitespace-nowrap">
                          {isOpen && (
                            <div className="inline-flex gap-1.5">
                              <Button size="sm" variant="outline" onClick={() => executeMutation.mutate(o.id)}>
                                Fill
                              </Button>
                              <Button size="sm" variant="danger" onClick={() => cancelMutation.mutate(o.id)}>
                                Cancel
                              </Button>
                            </div>
                          )}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            )}
          </div>
        </Card>
      </div>
    </div>
  );
}
