import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { apiRequest } from "@/api/client";
import { useAccount } from "@/context/AccountContext";
import {
  Badge,
  Card,
  CardHeader,
  CardTitle,
  EmptyState,
  Select,
  StatCard,
} from "@/components/ui/primitives";
import { formatCurrency, formatTimestamp, pnlTone, shortUuid } from "@/lib/utils";
import type { LedgerEntryRecord, LedgerSummary } from "@/types/api";

export function LedgerPage() {
  const { activeAccountId } = useAccount();
  const [accountType, setAccountType] = useState("");

  const summaryQuery = useQuery({
    queryKey: ["ledger-summary", activeAccountId],
    queryFn: async () =>
      (await apiRequest<{ data: LedgerSummary }>(`/accounts/${activeAccountId}/ledger_entries/summary`)).data,
    enabled: Boolean(activeAccountId),
  });

  const entriesQuery = useQuery({
    queryKey: ["ledger", activeAccountId, accountType],
    queryFn: async () => {
      const qs = new URLSearchParams({ per_page: "150" });
      if (accountType) qs.set("account_type", accountType);
      return (await apiRequest<{ data: LedgerEntryRecord[] }>(`/accounts/${activeAccountId}/ledger_entries?${qs.toString()}`)).data;
    },
    enabled: Boolean(activeAccountId),
  });

  const summary = summaryQuery.data;
  const entries = entriesQuery.data ?? [];

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-xl font-semibold tracking-tight">Double-Entry Ledger</h1>
          <p className="text-xs text-muted-foreground mt-0.5">
            Append-only authoritative journal enforced by PostgreSQL triggers. Mutations and deletions are prohibited.
          </p>
        </div>
        {summary && (
          <Badge tone={summary.balanced ? "gain" : "loss"}>
            {summary.balanced ? "TRIAL BALANCE OK (DIFF $0.00)" : `IMBALANCE: ${formatCurrency(summary.trial_balance_diff)}`}
          </Badge>
        )}
      </div>

      {summary && (
        <div className="grid grid-cols-2 md:grid-cols-3 xl:grid-cols-6 gap-3">
          <StatCard label="Total Debits" value={formatCurrency(summary.total_debits)} />
          <StatCard label="Total Credits" value={formatCurrency(summary.total_credits)} />
          <StatCard label="Ledger Cash" value={formatCurrency(summary.cash)} />
          <StatCard label="Securities Cost" value={formatCurrency(summary.securities_cost)} />
          <StatCard label="Trading Fees" value={formatCurrency(summary.trading_fees)} toneClass="text-amber-400" />
          <StatCard label="Realized P&L" value={formatCurrency(summary.realized_pnl)} toneClass={pnlTone(summary.realized_pnl)} />
        </div>
      )}

      <Card>
        <CardHeader>
          <CardTitle>Journal Entries ({entries.length})</CardTitle>
          <Select className="w-44 h-8 text-xs" value={accountType} onChange={(e) => setAccountType(e.target.value)}>
            <option value="">All ledger accounts</option>
            <option value="cash">cash</option>
            <option value="securities">securities</option>
            <option value="trading_fees">trading_fees</option>
            <option value="realized_pnl">realized_pnl</option>
            <option value="equity_capital">equity_capital</option>
          </Select>
        </CardHeader>
        <div className="overflow-x-auto">
          {entries.length === 0 ? (
            <EmptyState title="No ledger entries" description="Initial funding and trade fills generate journal entries automatically." />
          ) : (
            <table className="w-full text-xs">
              <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                <tr>
                  <th className="px-4 py-2.5 text-left">Transaction ID</th>
                  <th className="px-4 py-2.5 text-left">Fill ID</th>
                  <th className="px-4 py-2.5 text-left">Account Type</th>
                  <th className="px-4 py-2.5 text-left">Description</th>
                  <th className="px-4 py-2.5 text-right">Debit</th>
                  <th className="px-4 py-2.5 text-right">Credit</th>
                  <th className="px-4 py-2.5 text-right">Timestamp</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border/60 font-mono tabular-nums">
                {entries.map((e) => (
                  <tr key={e.id} className="hover:bg-secondary/30">
                    <td className="px-4 py-2.5 text-blue-400" title={e.transaction_id}>{shortUuid(e.transaction_id)}</td>
                    <td className="px-4 py-2.5 text-muted-foreground">{e.fill_id ? `#${e.fill_id}` : "—"}</td>
                    <td className="px-4 py-2.5 font-semibold text-foreground">{e.account_type}</td>
                    <td className="px-4 py-2.5 font-sans text-muted-foreground max-w-xs truncate">{e.description}</td>
                    <td className="px-4 py-2.5 text-right text-emerald-400">{Number(e.debit) > 0 ? formatCurrency(e.debit) : "—"}</td>
                    <td className="px-4 py-2.5 text-right text-blue-300">{Number(e.credit) > 0 ? formatCurrency(e.credit) : "—"}</td>
                    <td className="px-4 py-2.5 text-right font-sans text-muted-foreground whitespace-nowrap">
                      {formatTimestamp(e.created_at).slice(0, 19)}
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
