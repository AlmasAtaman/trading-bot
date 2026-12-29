import { useState } from "react";
import { NavLink, Outlet } from "react-router-dom";
import {
  Activity,
  BarChart3,
  BookOpen,
  Briefcase,
  CheckCircle2,
  FlaskConical,
  LayoutDashboard,
  ListOrdered,
  LogOut,
  Menu,
  Settings,
  ShieldAlert,
  TrendingUp,
  X,
} from "lucide-react";
import { useAuth } from "@/context/AuthContext";
import { useAccount } from "@/context/AccountContext";
import { Badge, Button, Select } from "@/components/ui/primitives";
import { cn, formatCurrency } from "@/lib/utils";

const NAV_ITEMS = [
  { to: "/", label: "Overview", icon: LayoutDashboard, end: true },
  { to: "/portfolio", label: "Portfolio", icon: Briefcase },
  { to: "/orders", label: "Orders", icon: ListOrdered },
  { to: "/fills", label: "Fills", icon: Activity },
  { to: "/ledger", label: "Ledger", icon: BookOpen },
  { to: "/strategies", label: "Strategies", icon: TrendingUp },
  { to: "/backtesting", label: "Backtesting", icon: FlaskConical },
  { to: "/risk", label: "Risk Controls", icon: ShieldAlert },
  { to: "/reconciliation", label: "Reconciliation", icon: CheckCircle2 },
  { to: "/settings", label: "Settings", icon: Settings },
];

export function AppShell() {
  const { user, logout } = useAuth();
  const { accounts, activeAccount, setActiveAccountId } = useAccount();
  const [mobileOpen, setMobileOpen] = useState(false);

  const sidebarContent = (
    <div className="flex h-full flex-col">
      <div className="flex items-center justify-between px-5 py-4 border-b border-border">
        <div className="flex items-center gap-2.5">
          <div className="flex h-8 w-8 items-center justify-center rounded-md bg-blue-600/20 border border-blue-500/40 text-blue-400">
            <BarChart3 className="h-4 w-4" />
          </div>
          <div>
            <p className="text-sm font-semibold tracking-tight text-foreground leading-none">Meridian</p>
            <p className="text-[10px] font-medium uppercase tracking-widest text-muted-foreground mt-1">
              Paper Desk
            </p>
          </div>
        </div>
        <button
          className="lg:hidden text-muted-foreground hover:text-foreground"
          onClick={() => setMobileOpen(false)}
          aria-label="Close navigation"
        >
          <X className="h-5 w-5" />
        </button>
      </div>

      <nav className="flex-1 overflow-y-auto px-3 py-4 space-y-1">
        {NAV_ITEMS.map(({ to, label, icon: Icon, end }) => (
          <NavLink
            key={to}
            to={to}
            end={end}
            onClick={() => setMobileOpen(false)}
            className={({ isActive }) =>
              cn(
                "flex items-center gap-3 rounded-md px-3 py-2 text-sm font-medium transition-colors",
                isActive
                  ? "bg-blue-600/15 text-blue-300 border border-blue-500/30"
                  : "text-muted-foreground hover:bg-secondary/60 hover:text-foreground border border-transparent"
              )
            }
          >
            <Icon className="h-4 w-4 shrink-0" />
            <span>{label}</span>
          </NavLink>
        ))}
      </nav>

      <div className="border-t border-border p-4 space-y-3">
        <div className="flex items-center justify-between text-xs">
          <span className="truncate font-medium text-foreground">{user?.full_name || user?.email}</span>
          <Badge tone="info">SIM</Badge>
        </div>
        <Button variant="outline" size="sm" className="w-full justify-start" onClick={logout}>
          <LogOut className="h-3.5 w-3.5" />
          Sign out
        </Button>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen flex bg-background text-foreground">
      {/* Desktop Sidebar */}
      <aside className="hidden lg:flex lg:w-60 lg:flex-col lg:fixed lg:inset-y-0 border-r border-border bg-[#0C1018]">
        {sidebarContent}
      </aside>

      {/* Mobile Drawer */}
      {mobileOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div className="fixed inset-0 bg-black/70" onClick={() => setMobileOpen(false)} />
          <aside className="relative z-10 flex w-64 flex-col bg-[#0C1018] border-r border-border">
            {sidebarContent}
          </aside>
        </div>
      )}

      {/* Main Content */}
      <div className="flex-1 lg:pl-60 flex flex-col min-w-0">
        {/* Simulation Notice Banner */}
        <div className="bg-amber-500/10 border-b border-amber-500/25 px-4 py-1.5 text-[11px] font-medium text-amber-300 flex items-center justify-between gap-2">
          <span>
            SIMULATION ENVIRONMENT · Historical &amp; synthetic market data only. No real money or live brokerage connections.
          </span>
          <span className="hidden sm:inline font-mono text-amber-400/80">UTC</span>
        </div>

        {/* Top Bar */}
        <header className="sticky top-0 z-30 flex items-center justify-between gap-4 border-b border-border bg-[#0C1018]/90 backdrop-blur px-4 sm:px-6 h-14">
          <div className="flex items-center gap-3 min-w-0">
            <button
              className="lg:hidden text-muted-foreground hover:text-foreground"
              onClick={() => setMobileOpen(true)}
              aria-label="Open navigation"
            >
              <Menu className="h-5 w-5" />
            </button>
            {accounts.length > 0 && (
              <div className="flex items-center gap-2">
                <Select
                  value={activeAccount?.id ?? ""}
                  onChange={(e) => setActiveAccountId(Number(e.target.value))}
                  className="h-8 w-48 sm:w-56 text-xs"
                  aria-label="Select trading account"
                >
                  {accounts.map((acc) => (
                    <option key={acc.id} value={acc.id}>
                      {acc.name} ({formatCurrency(acc.cash_balance, 0)})
                    </option>
                  ))}
                </Select>
              </div>
            )}
          </div>

          <div className="flex items-center gap-2">
            {activeAccount && (
              <Badge tone={activeAccount.trading_allowed ? "gain" : "loss"}>
                <span
                  className={cn(
                    "h-1.5 w-1.5 rounded-full",
                    activeAccount.trading_allowed ? "bg-emerald-400" : "bg-rose-400"
                  )}
                />
                {activeAccount.kill_switch_active
                  ? "KILL SWITCH ACTIVE"
                  : activeAccount.trading_allowed
                  ? "TRADING ENABLED"
                  : "TRADING HALTED"}
              </Badge>
            )}
          </div>
        </header>

        <main className="flex-1 p-4 sm:p-6 max-w-[1440px] w-full mx-auto">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
