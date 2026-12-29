import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { CheckCircle2, RefreshCw, XCircle } from "lucide-react";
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
  StatCard,
  StatusPill,
} from "@/components/ui/primitives";
import { formatCurrency, formatTimestamp } from "@/lib/utils";
import type { ReconciliationReportRecord } from "@/types/api";

export function ReconciliationPage() {
  const { activeAccountId } = useAccount();
  const queryClient = useQueryClient();
  const [selectedId, setSelectedId] = useState<number | null>(null);
  const [error, setError] = useState<string | null>(null);

  const listQuery = useQuery({
    queryKey: ["reconciliations", activeAccountId],
    queryFn: async () =>
      (await apiRequest<{ data: ReconciliationReportRecord[] }>(`/accounts/${activeAccountId}/reconciliations`)).data,
    enabled: Boolean(activeAccountId),
  });

  const runMutation = useMutation({
    mutationFn: () =>
      apiRequest<{ data: ReconciliationReportRecord }>(`/accounts/${activeAccountId}/reconciliations`, {
        method: "POST",
      }),
    onSuccess: (res) => {
      setError(null);
      setSelectedId(res.data.id);
      void queryClient.invalidateQueries({ queryKey: ["reconciliations", activeAccountId] });
    },
    onError: (err) => setError((err as Error).message),
  });

  const reports = listQuery.data ?? [];
  const latest = reports.find((r) => r.id === selectedId) ?? reports[0] ?? null;

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-xl font-semibold tracking-tight">Trade &amp; Ledger Reconciliation</h1>
          <p className="text-xs text-muted-foreground mt-0.5">
            7 independent integrity checks verifying ledger balance, accounting identity, cash projections, fills, and positions.
          </p>
        </div>
        <Button onClick={() => runMutation.mutate()} disabled={runMutation.isPending || !activeAccountId}>
          <RefreshCw className={`h-4 w-4 ${runMutation.isPending ? "animate-spin" : ""}`} />
          Run Reconciliation Now
        </Button>
      </div>

      {error && <AlertBox tone="loss">{error}</AlertBox>}

      {!latest ? (
        <Card>
          <EmptyState title="No reconciliation reports yet" description="Click 'Run Reconciliation Now' to verify account integrity." />
        </Card>
      ) : (
        <>
          <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
            <StatCard
              label="Latest Status"
              value={latest.status.toUpperCase()}
              toneClass={latest.status === "passed" ? "text-gain" : "text-loss"}
              sub={`Report #${latest.id} · ${latest.triggered_by}`}
            />
            <StatCard label="Checks Performed" value={String(latest.checks_performed)} />
            <StatCard
              label="Discrepancies"
              value={String(latest.discrepancies_count)}
              toneClass={latest.discrepancies_count === 0 ? "text-gain" : "text-loss"}
            />
            <StatCard
              label="Ledger Cash"
              value={formatCurrency(latest.summary?.ledger_cash)}
              sub={`Projected ${formatCurrency(latest.summary?.account_cash_projection)}`}
            />
          </div>

          {latest.discrepancies.length > 0 && (
            <Card className="border-rose-500/40">
              <CardHeader>
                <CardTitle>Detected Discrepancies</CardTitle>
                <Badge tone="loss">{latest.severity.toUpperCase()}</Badge>
              </CardHeader>
              <CardBody className="space-y-2">
                {latest.discrepancies.map((d, idx) => (
                  <AlertBox key={idx} tone="loss">
                    <span className="font-mono font-semibold mr-2">[{d.check}]</span>
                    {d.message}
                  </AlertBox>
                ))}
              </CardBody>
            </Card>
          )}

          <Card>
            <CardHeader>
              <CardTitle>Verification Matrix (Report #{latest.id})</CardTitle>
              <span className="text-xs font-mono text-muted-foreground">{formatTimestamp(latest.executed_at)}</span>
            </CardHeader>
            <div className="divide-y divide-border/60">
              {latest.checks.map((c) => (
                <div key={c.name} className="flex items-center justify-between px-5 py-3 text-xs">
                  <div className="flex items-center gap-3">
                    {c.passed ? (
                      <CheckCircle2 className="h-4 w-4 text-emerald-400 shrink-0" />
                    ) : (
                      <XCircle className="h-4 w-4 text-rose-400 shrink-0" />
                    )}
                    <div>
                      <p className="font-mono font-semibold text-foreground">{c.name}</p>
                      <p className="text-muted-foreground">{c.description}</p>
                    </div>
                  </div>
                  <Badge tone={c.passed ? "gain" : "loss"}>{c.passed ? "PASS" : "FAIL"}</Badge>
                </div>
              ))}
            </div>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Historical Reports ({reports.length})</CardTitle>
            </CardHeader>
            <div className="overflow-x-auto">
              <table className="w-full text-xs">
                <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                  <tr>
                    <th className="px-4 py-2.5 text-left">Report ID</th>
                    <th className="px-4 py-2.5 text-left">Status</th>
                    <th className="px-4 py-2.5 text-left">Trigger</th>
                    <th className="px-4 py-2.5 text-right">Checks</th>
                    <th className="px-4 py-2.5 text-right">Discrepancies</th>
                    <th className="px-4 py-2.5 text-right">Executed</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border/60 font-mono tabular-nums">
                  {reports.map((r) => (
                    <tr
                      key={r.id}
                      onClick={() => setSelectedId(r.id)}
                      className={`cursor-pointer hover:bg-secondary/40 ${r.id === latest.id ? "bg-blue-600/10" : ""}`}
                    >
                      <td className="px-4 py-2.5 text-muted-foreground">#{r.id}</td>
                      <td className="px-4 py-2.5"><StatusPill status={r.status} /></td>
                      <td className="px-4 py-2.5 font-sans">{r.triggered_by}</td>
                      <td className="px-4 py-2.5 text-right">{r.checks_performed}</td>
                      <td className="px-4 py-2.5 text-right">{r.discrepancies_count}</td>
                      <td className="px-4 py-2.5 text-right font-sans text-muted-foreground">{formatTimestamp(r.executed_at)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </Card>
        </>
      )}
    </div>
  );
}
