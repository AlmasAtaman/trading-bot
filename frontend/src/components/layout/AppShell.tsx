import { useState } from "react";
import { NavLink, Outlet } from "react-router-dom";
import { Menu, X } from "lucide-react";
import { useAuth } from "@/context/AuthContext";
import { useAccount } from "@/context/AccountContext";
import { Logo } from "@/components/ui/Logo";
import { Badge, Button, Select } from "@/components/ui/primitives";
import { cn, formatCurrency } from "@/lib/utils";

const NAV_ITEMS = [
  { to: "/", label: "Overview", end: true },
  { to: "/portfolio", label: "Portfolio" },
  { to: "/orders", label: "Orders" },
  { to: "/fills", label: "Fills" },
  { to: "/ledger", label: "Ledger" },
  { to: "/strategies", label: "Strategies" },
  { to: "/backtesting", label: "Backtesting" },
  { to: "/risk", label: "Risk" },
  { to: "/reconciliation", label: "Reconciliation" },
  { to: "/settings", label: "Settings" },
];

export function AppShell() {
  const { user, logout } = useAuth();
  const { accounts, activeAccount, setActiveAccountId } = useAccount();
  const [menuOpen, setMenuOpen] = useState(false);

  return (
    <div className="min-h-screen bg-background text-foreground">
      <header className="sticky top-0 z-30 border-b border-border bg-background/90 backdrop-blur">
        <div className="mx-auto flex h-16 max-w-[1280px] items-center justify-between gap-3 px-4 sm:px-8">
          <Logo />
          <div className="flex min-w-0 items-center gap-3">
            {activeAccount && (
              <Badge tone={activeAccount.trading_allowed ? "gain" : "loss"} className="hidden md:inline-flex">
                {activeAccount.kill_switch_active
                  ? "Kill switch on"
                  : activeAccount.trading_allowed
                  ? "Trading on"
                  : "Trading off"}
              </Badge>
            )}
            {accounts.length > 0 && (
              <Select
                value={activeAccount?.id ?? ""}
                onChange={(e) => setActiveAccountId(Number(e.target.value))}
                className="w-40 rounded-full sm:w-60"
                aria-label="Select trading account"
              >
                {accounts.map((acc) => (
                  <option key={acc.id} value={acc.id}>
                    {acc.name} ({formatCurrency(acc.cash_balance, 0)})
                  </option>
                ))}
              </Select>
            )}
            <Button variant="outline" className="hidden lg:inline-flex" onClick={logout} title={user?.email}>
              Sign out
            </Button>
            <button
              className="lg:hidden"
              onClick={() => setMenuOpen((open) => !open)}
              aria-expanded={menuOpen}
              aria-label={menuOpen ? "Close navigation" : "Open navigation"}
            >
              {menuOpen ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
            </button>
          </div>
        </div>

        <nav
          className={cn(
            "mx-auto max-w-[1280px] px-4 sm:px-8 lg:flex lg:gap-7",
            menuOpen ? "grid grid-cols-2 gap-x-6 pb-4" : "hidden"
          )}
        >
          {NAV_ITEMS.map(({ to, label, end }) => (
            <NavLink
              key={to}
              to={to}
              end={end}
              onClick={() => setMenuOpen(false)}
              className={({ isActive }) =>
                cn(
                  "border-b-2 py-2.5 text-sm transition-colors",
                  isActive
                    ? "border-foreground font-medium text-foreground"
                    : "border-transparent text-muted-foreground hover:text-foreground"
                )
              }
            >
              {label}
            </NavLink>
          ))}
          <button onClick={logout} className="py-2.5 text-left text-sm text-muted-foreground lg:hidden">
            Sign out
          </button>
        </nav>
      </header>

      <main className="mx-auto w-full max-w-[1280px] px-4 py-10 sm:px-8">
        <Outlet />
      </main>

      <footer className="pb-10 text-center text-xs text-muted-foreground">
        Simulated trading on sample market data. No real money.
      </footer>
    </div>
  );
}
