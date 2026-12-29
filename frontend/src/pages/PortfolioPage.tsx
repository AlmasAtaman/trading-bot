import { useQuery } from "@tanstack/react-query";
import { apiRequest } from "@/api/client";
import { useAccount } from "@/context/AccountContext";
import { AlertBox, Card, CardHeader, CardTitle, EmptyState, StatCard } from "@/components/ui/primitives";
import { formatCurrency, formatNumber, formatPct, pnlTone } from "@/lib/utils";
import type { PortfolioSnapshot } from "@/types/api";

export function PortfolioPage() {
  const { activeAccountId } = useAccount();
  const query = useQuery({
    queryKey: ["portfolio", activeAccountId],
    queryFn: async () => (await apiRequest<{ data: PortfolioSnapshot }>(`/accounts/${activeAccountId}/portfolio`)).data,
    enabled: Boolean(activeAccountId),
  });

  if (query.isLoading) return <p className="text-sm text-muted-foreground py-8">Loading positions...</p>;
  if (query.isError || !query.data) return <AlertBox tone="loss">Failed to load portfolio.</AlertBox>;

  const p = query.data;

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-semibold tracking-tight">Portfolio Positions</h1>
        <p className="text-xs text-muted-foreground mt-0.5">
          Live mark-to-simulated-market valuation derived from ledger-backed positions.
        </p>
      </div>

      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        <StatCard label="Total Value" value={formatCurrency(p.total_value)} />
        <StatCard label="Cash Balance" value={formatCurrency(p.cash_balance)} />
        <StatCard label="Invested Market Value" value={formatCurrency(p.invested_value)} />
        <StatCard label="Unrealized P&L" value={formatCurrency(p.unrealized_pnl)} toneClass={pnlTone(p.unrealized_pnl)} />
      </div>

      <Card>
        <CardHeader>
          <CardTitle>Open Positions ({p.positions.length})</CardTitle>
        </CardHeader>
        <div className="overflow-x-auto">
          {p.positions.length === 0 ? (
            <EmptyState title="No open positions" description="Place a BUY order on the Orders page to open a position." />
          ) : (
            <table className="w-full text-xs">
              <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
                <tr>
                  <th className="px-4 py-3 text-left">Symbol</th>
                  <th className="px-4 py-3 text-right">Quantity</th>
                  <th className="px-4 py-3 text-right">Avg Entry</th>
                  <th className="px-4 py-3 text-right">Market Price</th>
                  <th className="px-4 py-3 text-right">Market Value</th>
                  <th className="px-4 py-3 text-right">Unrealized P&amp;L</th>
                  <th className="px-4 py-3 text-right">Return %</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border/60 font-mono tabular-nums">
                {p.positions.map((pos) => (
                  <tr key={pos.id} className="hover:bg-secondary/30">
                    <td className="px-4 py-3 font-semibold text-foreground">{pos.symbol}</td>
                    <td className="px-4 py-3 text-right">{formatNumber(pos.quantity, 4)}</td>
                    <td className="px-4 py-3 text-right">{formatCurrency(pos.average_entry_price)}</td>
                    <td className="px-4 py-3 text-right">{formatCurrency(pos.current_price)}</td>
                    <td className="px-4 py-3 text-right font-medium text-foreground">{formatCurrency(pos.market_value)}</td>
                    <td className={`px-4 py-3 text-right font-medium ${pnlTone(pos.unrealized_pnl)}`}>
                      {formatCurrency(pos.unrealized_pnl)}
                    </td>
                    <td className={`px-4 py-3 text-right font-medium ${pnlTone(pos.return_pct)}`}>
                      {formatPct(pos.return_pct)}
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
