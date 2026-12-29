import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { X } from "lucide-react";
import { apiRequest } from "@/api/client";
import { useAccount } from "@/context/AccountContext";
import {
  Button,
  Card,
  CardHeader,
  CardTitle,
  EmptyState,
  Input,
  Select,
  StatusPill,
} from "@/components/ui/primitives";
import { formatCurrency, formatNumber, formatTimestamp, pnlTone, shortUuid, humanize } from "@/lib/utils";
import type { FillRecord } from "@/types/api";

export function FillsPage() {
  const { activeAccountId } = useAccount();
  const [search, setSearch] = useState("");
  const [sideFilter, setSideFilter] = useState("");
  const [selectedFillId, setSelectedFillId] = useState<number | null>(null);

  const fillsQuery = useQuery({
    queryKey: ["fills", activeAccountId, search, sideFilter],
    queryFn: async () => {
      const qs = new URLSearchParams({ per_page: "100" });
      if (search.trim()) qs.set("q", search.trim());
      if (sideFilter) qs.set("side", sideFilter);
      return (await apiRequest<{ data: FillRecord[] }>(`/accounts/${activeAccountId}/fills?${qs.toString()}`)).data;
    },
    enabled: Boolean(activeAccountId),
  });

  const detailQuery = useQuery({
    queryKey: ["fill-detail", activeAccountId, selectedFillId],
    queryFn: async () =>
      (await apiRequest<{ data: FillRecord }>(`/accounts/${activeAccountId}/fills/${selectedFillId}`)).data,
    enabled: Boolean(activeAccountId && selectedFillId),
  });

  const fills = fillsQuery.data ?? [];

  return (
    <div className="space-y-8">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1>Execution Fills</h1>
          <p className="mt-2 text-sm text-muted-foreground">Every completed trade. Select one to see its ledger entries.</p>
        </div>
        <div className="flex items-center gap-2">
          <Input
            placeholder="Search symbol or key..."
            className="w-48 h-8 text-xs"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
          <Select className="w-28 h-8 text-xs" value={sideFilter} onChange={(e) => setSideFilter(e.target.value)}>
            <option value="">All sides</option>
            <option value="BUY">BUY</option>
            <option value="SELL">SELL</option>
          </Select>
        </div>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>Recorded Fills ({fills.length})</CardTitle>
        </CardHeader>
        <div className="overflow-x-auto">
          {fills.length === 0 ? (
            <EmptyState title="No fills found" description="Try adjusting your filter or executing a paper order." />
          ) : (
            <table className="w-full text-xs">
              <thead className="border-b border-border text-muted-foreground text-xs">
                <tr>
                  <th className="px-4 py-3 text-left">Fill ID</th>
                  <th className="px-4 py-3 text-left">Order</th>
                  <th className="px-4 py-3 text-left">Symbol</th>
                  <th className="px-4 py-3 text-left">Side</th>
                  <th className="px-4 py-3 text-right">Qty</th>
                  <th className="px-4 py-3 text-right">Price</th>
                  <th className="px-4 py-3 text-right">Notional</th>
                  <th className="px-4 py-3 text-right">Fee</th>
                  <th className="px-4 py-3 text-right">Slippage</th>
                  <th className="px-4 py-3 text-right">Realized P&amp;L</th>
                  <th className="px-4 py-3 text-right">Ledger Tx</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border/60 tabular-nums">
                {fills.map((f) => (
                  <tr
                    key={f.id}
                    onClick={() => setSelectedFillId(f.id)}
                    className="hover:bg-secondary/40 cursor-pointer"
                  >
                    <td className="px-4 py-3 text-muted-foreground">#{f.id}</td>
                    <td className="px-4 py-3 text-muted-foreground">#{f.order_id}</td>
                    <td className="px-4 py-3 font-semibold text-foreground">{f.symbol}</td>
                    <td className="px-4 py-3"><StatusPill status={f.side} /></td>
                    <td className="px-4 py-3 text-right">{formatNumber(f.quantity, 4)}</td>
                    <td className="px-4 py-3 text-right">{formatCurrency(f.execution_price)}</td>
                    <td className="px-4 py-3 text-right">{formatCurrency(f.notional_value)}</td>
                    <td className="px-4 py-3 text-right text-muted-foreground">{formatCurrency(f.fee)}</td>
                    <td className="px-4 py-3 text-right text-muted-foreground">{formatCurrency(f.slippage)}</td>
                    <td className={`px-4 py-3 text-right ${pnlTone(f.realized_pnl)}`}>{formatCurrency(f.realized_pnl)}</td>
                    <td className="px-4 py-3 text-right text-foreground underline-offset-4">{shortUuid(f.ledger_transaction_id)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </Card>

      {/* Journal Inspector Modal */}
      {selectedFillId && (
        <div className="!mt-0 fixed inset-0 z-50 flex items-center justify-center bg-black/30 p-4">
          <Card className="w-full max-w-2xl">
            <CardHeader>
              <CardTitle>Fill #{selectedFillId} — Double-Entry Journal</CardTitle>
              <Button size="sm" variant="ghost" onClick={() => setSelectedFillId(null)}>
                <X className="h-4 w-4" />
              </Button>
            </CardHeader>
            <div className="p-5 space-y-4">
              {detailQuery.isLoading || !detailQuery.data ? (
                <p className="text-xs text-muted-foreground">Loading ledger entries...</p>
              ) : (
                <>
                  <div className="grid grid-cols-3 gap-3 text-xs">
                    <div>
                      <span className="text-muted-foreground">Executed At</span>
                      <p className="mt-0.5">{formatTimestamp(detailQuery.data.executed_at)}</p>
                    </div>
                    <div>
                      <span className="text-muted-foreground">Transaction ID</span>
                      <p className="mt-0.5 truncate">{detailQuery.data.ledger_transaction_id}</p>
                    </div>
                    <div>
                      <span className="text-muted-foreground">Notional</span>
                      <p className="mt-0.5">{formatCurrency(detailQuery.data.notional_value)}</p>
                    </div>
                  </div>
                  <table className="w-full text-xs border border-border rounded-md overflow-hidden">
                    <thead className="bg-secondary/60 text-muted-foreground text-xs">
                      <tr>
                        <th className="px-3 py-2 text-left">Account Type</th>
                        <th className="px-3 py-2 text-left">Description</th>
                        <th className="px-3 py-2 text-right">Debit</th>
                        <th className="px-3 py-2 text-right">Credit</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-border/60 tabular-nums">
                      {(detailQuery.data.ledger_entries ?? []).map((e) => (
                        <tr key={e.id}>
                          <td className="px-3 py-2 font-semibold text-foreground">{humanize(e.account_type)}</td>
                          <td className="px-3 py-2 font-sans text-muted-foreground">{e.description}</td>
                          <td className="px-3 py-2 text-right">
                            {Number(e.debit) > 0 ? formatCurrency(e.debit) : "—"}
                          </td>
                          <td className="px-3 py-2 text-right text-foreground underline-offset-4">
                            {Number(e.credit) > 0 ? formatCurrency(e.credit) : "—"}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </>
              )}
            </div>
          </Card>
        </div>
      )}
    </div>
  );
}
