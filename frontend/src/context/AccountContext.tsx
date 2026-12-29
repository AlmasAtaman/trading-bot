import React, { createContext, useContext, useEffect, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { apiRequest } from "@/api/client";
import { useAuth } from "@/context/AuthContext";
import type { TradingAccount } from "@/types/api";

interface AccountContextValue {
  accounts: TradingAccount[];
  activeAccount: TradingAccount | null;
  activeAccountId: number | null;
  setActiveAccountId: (id: number) => void;
  isLoading: boolean;
  refetchAccounts: () => void;
}

const STORAGE_KEY = "meridian_active_account";

function readStoredAccountId(): number | null {
  try {
    return Number(localStorage.getItem(STORAGE_KEY)) || null;
  } catch {
    return null;
  }
}

const AccountContext = createContext<AccountContextValue | null>(null);

export function AccountProvider({ children }: { children: React.ReactNode }) {
  const { user } = useAuth();
  const [selectedId, setSelectedId] = useState<number | null>(readStoredAccountId);

  const selectAccount = (id: number) => {
    setSelectedId(id);
    try {
      localStorage.setItem(STORAGE_KEY, String(id));
    } catch {
      // storage unavailable: the choice lasts until reload
    }
  };

  const query = useQuery({
    queryKey: ["accounts", user?.id],
    queryFn: async () => {
      const res = await apiRequest<{ data: TradingAccount[] }>("/accounts");
      return res.data;
    },
    enabled: Boolean(user),
  });

  const accounts = query.data ?? [];

  useEffect(() => {
    if (accounts.length > 0 && !accounts.some((a) => a.id === selectedId)) {
      setSelectedId(accounts[0].id);
    }
  }, [accounts, selectedId]);

  const activeAccount = accounts.find((a) => a.id === selectedId) ?? accounts[0] ?? null;

  return (
    <AccountContext.Provider
      value={{
        accounts,
        activeAccount,
        activeAccountId: activeAccount?.id ?? null,
        setActiveAccountId: selectAccount,
        isLoading: query.isLoading,
        refetchAccounts: () => void query.refetch(),
      }}
    >
      {children}
    </AccountContext.Provider>
  );
}

export function useAccount() {
  const ctx = useContext(AccountContext);
  if (!ctx) throw new Error("useAccount must be used inside AccountProvider");
  return ctx;
}
