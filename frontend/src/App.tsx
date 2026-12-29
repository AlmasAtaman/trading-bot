import { BrowserRouter, Navigate, Route, Routes } from "react-router-dom";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { AuthProvider, useAuth } from "@/context/AuthContext";
import { AccountProvider } from "@/context/AccountContext";
import { AppShell } from "@/components/layout/AppShell";
import { LoginPage } from "@/pages/LoginPage";
import { DashboardPage } from "@/pages/DashboardPage";
import { PortfolioPage } from "@/pages/PortfolioPage";
import { OrdersPage } from "@/pages/OrdersPage";
import { FillsPage } from "@/pages/FillsPage";
import { LedgerPage } from "@/pages/LedgerPage";
import { StrategiesPage } from "@/pages/StrategiesPage";
import { BacktestingPage } from "@/pages/BacktestingPage";
import { RiskPage } from "@/pages/RiskPage";
import { ReconciliationPage } from "@/pages/ReconciliationPage";
import { SettingsPage } from "@/pages/SettingsPage";

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 15_000,
      retry: 1,
      refetchOnWindowFocus: false,
    },
  },
});

function AuthenticatedRoutes() {
  const { user, isLoading } = useAuth();

  if (isLoading) {
    return (
      <div className="min-h-screen bg-background flex items-center justify-center text-sm text-muted-foreground">
        Initializing Meridian Paper Desk...
      </div>
    );
  }

  if (!user) return <LoginPage />;

  return (
    <AccountProvider>
      <Routes>
        <Route element={<AppShell />}>
          <Route index element={<DashboardPage />} />
          <Route path="portfolio" element={<PortfolioPage />} />
          <Route path="orders" element={<OrdersPage />} />
          <Route path="fills" element={<FillsPage />} />
          <Route path="ledger" element={<LedgerPage />} />
          <Route path="strategies" element={<StrategiesPage />} />
          <Route path="backtesting" element={<BacktestingPage />} />
          <Route path="risk" element={<RiskPage />} />
          <Route path="reconciliation" element={<ReconciliationPage />} />
          <Route path="settings" element={<SettingsPage />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Route>
      </Routes>
    </AccountProvider>
  );
}

export default function App() {
  return (
    <QueryClientProvider client={queryClient}>
      <AuthProvider>
        <BrowserRouter>
          <AuthenticatedRoutes />
        </BrowserRouter>
      </AuthProvider>
    </QueryClientProvider>
  );
}
