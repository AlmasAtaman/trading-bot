import React, { useEffect, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { AlertOctagon, ShieldCheck } from "lucide-react";
import { apiRequest } from "@/api/client";
import { useAccount } from "@/context/AccountContext";
import {
  AlertBox,
  Badge,
  Button,
  Card,
  CardBody,
  CardHeader,
  CardTitle,
  EmptyState,
  Input,
  Label,
  ToggleSwitch,
} from "@/components/ui/primitives";
import { formatTimestamp } from "@/lib/utils";
import type { AuditEventRecord, RiskSettingsRecord } from "@/types/api";

export function RiskPage() {
  const { activeAccountId, refetchAccounts } = useAccount();
  const queryClient = useQueryClient();

  const [form, setForm] = useState({
    max_position_size: "",
    max_order_quantity: "",
    max_daily_loss: "",
    max_portfolio_exposure: "",
    max_open_orders: "",
    trading_enabled: true,
  });
  const [killReason, setKillReason] = useState("Manual risk intervention");
  const [feedback, setFeedback] = useState<{ tone: "gain" | "loss" | "warn"; text: string } | null>(null);

  const riskQuery = useQuery({
    queryKey: ["risk-settings", activeAccountId],
    queryFn: async () =>
      (await apiRequest<{ data: RiskSettingsRecord }>(`/accounts/${activeAccountId}/risk_settings`)).data,
    enabled: Boolean(activeAccountId),
  });

  const auditQuery = useQuery({
    queryKey: ["risk-audit", activeAccountId],
    queryFn: async () =>
      (await apiRequest<{ data: AuditEventRecord[] }>(`/accounts/${activeAccountId}/audit_events?prefix=risk.&per_page=30`)).data,
    enabled: Boolean(activeAccountId),
  });

  useEffect(() => {
    if (riskQuery.data) {
      setForm({
        max_position_size: riskQuery.data.max_position_size,
        max_order_quantity: riskQuery.data.max_order_quantity,
        max_daily_loss: riskQuery.data.max_daily_loss,
        max_portfolio_exposure: riskQuery.data.max_portfolio_exposure,
        max_open_orders: String(riskQuery.data.max_open_orders),
        trading_enabled: riskQuery.data.trading_enabled,
      });
    }
  }, [riskQuery.data]);

  const refresh = () => {
    void queryClient.invalidateQueries({ queryKey: ["risk-settings", activeAccountId] });
    void queryClient.invalidateQueries({ queryKey: ["risk-audit", activeAccountId] });
    void queryClient.invalidateQueries({ queryKey: ["portfolio", activeAccountId] });
    refetchAccounts();
  };

  const saveMutation = useMutation({
    mutationFn: () =>
      apiRequest(`/accounts/${activeAccountId}/risk_settings`, {
        method: "PATCH",
        body: JSON.stringify({
          ...form,
          max_open_orders: Number(form.max_open_orders),
        }),
      }),
    onSuccess: () => {
      setFeedback({ tone: "gain", text: "Risk limits saved server-side." });
      refresh();
    },
    onError: (err) => setFeedback({ tone: "loss", text: (err as Error).message }),
  });

  const killMutation = useMutation({
    mutationFn: () =>
      apiRequest(`/accounts/${activeAccountId}/risk_settings/kill_switch`, {
        method: "POST",
        body: JSON.stringify({ reason: killReason }),
      }),
    onSuccess: () => {
      setFeedback({ tone: "warn", text: "KILL SWITCH ACTIVATED. All new order creation and execution halted." });
      refresh();
    },
    onError: (err) => setFeedback({ tone: "loss", text: (err as Error).message }),
  });

  const resumeMutation = useMutation({
    mutationFn: () =>
      apiRequest(`/accounts/${activeAccountId}/risk_settings/resume_trading`, {
        method: "POST",
      }),
    onSuccess: () => {
      setFeedback({ tone: "gain", text: "Trading resumed." });
      refresh();
    },
    onError: (err) => setFeedback({ tone: "loss", text: (err as Error).message }),
  });

  const risk = riskQuery.data;
  const events = auditQuery.data ?? [];

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-semibold tracking-tight">Risk Management</h1>
        <p className="text-xs text-muted-foreground mt-0.5">
          Enforced server-side inside PostgreSQL row-locked transactions to prevent concurrent limit bypasses.
        </p>
      </div>

      {feedback && <AlertBox tone={feedback.tone}>{feedback.text}</AlertBox>}

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-5">
        <Card className="lg:col-span-2">
          <CardHeader>
            <CardTitle>Account Risk Limits</CardTitle>
            <div className="flex items-center gap-2 text-xs">
              <span className="text-muted-foreground">Trading Enabled</span>
              <ToggleSwitch
                checked={form.trading_enabled}
                label="Trading enabled"
                onChange={(next) => setForm((f) => ({ ...f, trading_enabled: next }))}
              />
            </div>
          </CardHeader>
          <CardBody>
            <form
              onSubmit={(e: React.FormEvent) => {
                e.preventDefault();
                saveMutation.mutate();
              }}
              className="grid grid-cols-1 sm:grid-cols-2 gap-4"
            >
              <div>
                <Label htmlFor="r-pos">Max Position Size ($)</Label>
                <Input
                  id="r-pos"
                  type="number"
                  step="0.01"
                  value={form.max_position_size}
                  onChange={(e) => setForm((f) => ({ ...f, max_position_size: e.target.value }))}
                  required
                />
              </div>
              <div>
                <Label htmlFor="r-qty">Max Order Quantity</Label>
                <Input
                  id="r-qty"
                  type="number"
                  step="0.01"
                  value={form.max_order_quantity}
                  onChange={(e) => setForm((f) => ({ ...f, max_order_quantity: e.target.value }))}
                  required
                />
              </div>
              <div>
                <Label htmlFor="r-loss">Max Daily Loss ($)</Label>
                <Input
                  id="r-loss"
                  type="number"
                  step="0.01"
                  value={form.max_daily_loss}
                  onChange={(e) => setForm((f) => ({ ...f, max_daily_loss: e.target.value }))}
                  required
                />
              </div>
              <div>
                <Label htmlFor="r-exp">Max Portfolio Exposure (0.01 – 1.00)</Label>
                <Input
                  id="r-exp"
                  type="number"
                  step="0.01"
                  min="0.01"
                  max="1"
                  value={form.max_portfolio_exposure}
                  onChange={(e) => setForm((f) => ({ ...f, max_portfolio_exposure: e.target.value }))}
                  required
                />
              </div>
              <div>
                <Label htmlFor="r-open">Max Open Orders</Label>
                <Input
                  id="r-open"
                  type="number"
                  min="1"
                  value={form.max_open_orders}
                  onChange={(e) => setForm((f) => ({ ...f, max_open_orders: e.target.value }))}
                  required
                />
              </div>
              <div className="flex items-end">
                <Button type="submit" className="w-full" disabled={saveMutation.isPending}>
                  {saveMutation.isPending ? "Saving..." : "Save Risk Settings"}
                </Button>
              </div>
            </form>
          </CardBody>
        </Card>

        {/* Emergency Kill Switch */}
        <Card className={risk?.kill_switch_active ? "border-rose-500/60 bg-rose-950/20" : ""}>
          <CardHeader>
            <CardTitle>Emergency Kill Switch</CardTitle>
            <Badge tone={risk?.kill_switch_active ? "loss" : "gain"}>
              {risk?.kill_switch_active ? "ACTIVE" : "STANDBY"}
            </Badge>
          </CardHeader>
          <CardBody className="space-y-4">
            {risk?.kill_switch_active ? (
              <>
                <AlertBox tone="loss">
                  <div className="flex items-start gap-2">
                    <AlertOctagon className="h-4 w-4 shrink-0 mt-0.5" />
                    <div>
                      <p className="font-semibold">Trading is halted</p>
                      <p className="mt-1">{risk.kill_switch_reason}</p>
                    </div>
                  </div>
                </AlertBox>
                <Button
                  variant="success"
                  className="w-full"
                  onClick={() => resumeMutation.mutate()}
                  disabled={resumeMutation.isPending}
                >
                  <ShieldCheck className="h-4 w-4" /> Resume Trading
                </Button>
              </>
            ) : (
              <>
                <p className="text-xs text-muted-foreground leading-relaxed">
                  Immediately blocks all new order submissions and halts automated strategy executions for this account.
                </p>
                <div>
                  <Label htmlFor="kill-reason">Reason</Label>
                  <Input id="kill-reason" value={killReason} onChange={(e) => setKillReason(e.target.value)} />
                </div>
                <Button
                  variant="danger"
                  className="w-full"
                  onClick={() => killMutation.mutate()}
                  disabled={killMutation.isPending}
                >
                  <AlertOctagon className="h-4 w-4" /> Activate Kill Switch
                </Button>
              </>
            )}
          </CardBody>
        </Card>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>Risk Audit Log ({events.length})</CardTitle>
        </CardHeader>
        <div className="overflow-x-auto">
          {events.length === 0 ? (
            <EmptyState title="No risk events recorded" description="Risk rejections and kill switch toggles appear here." />
          ) : (
            <table className="w-full text-xs">
              <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                <tr>
                  <th className="px-4 py-2.5 text-left">Event</th>
                  <th className="px-4 py-2.5 text-left">Severity</th>
                  <th className="px-4 py-2.5 text-left">Message</th>
                  <th className="px-4 py-2.5 text-right">Timestamp</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border/60">
                {events.map((ev) => (
                  <tr key={ev.id}>
                    <td className="px-4 py-2.5 font-mono text-[11px]">{ev.event_type}</td>
                    <td className="px-4 py-2.5">
                      <Badge tone={ev.severity === "critical" ? "loss" : ev.severity === "warning" ? "warn" : "info"}>
                        {ev.severity.toUpperCase()}
                      </Badge>
                    </td>
                    <td className="px-4 py-2.5 text-muted-foreground">{ev.message}</td>
                    <td className="px-4 py-2.5 text-right font-mono text-muted-foreground whitespace-nowrap">
                      {formatTimestamp(ev.created_at).slice(0, 19)}
                    </td>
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
