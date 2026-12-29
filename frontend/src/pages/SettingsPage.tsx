import React, { useState } from "react";
import { useMutation } from "@tanstack/react-query";
import { apiRequest } from "@/api/client";
import { useAuth } from "@/context/AuthContext";
import { useAccount } from "@/context/AccountContext";
import {
  AlertBox,
  Button,
  Card,
  CardBody,
  CardHeader,
  CardTitle,
  Input,
  Label,
  StatusPill,
} from "@/components/ui/primitives";
import { formatCurrency } from "@/lib/utils";
import type { TradingAccount } from "@/types/api";

export function SettingsPage() {
  const { user, refreshUser } = useAuth();
  const { accounts, setActiveAccountId, refetchAccounts } = useAccount();

  const [fullName, setFullName] = useState(user?.full_name ?? "");
  const [accountName, setAccountName] = useState("");
  const [initialCash, setInitialCash] = useState("50000");
  const [slippageBps, setSlippageBps] = useState("5");
  const [feeBps, setFeeBps] = useState("10");
  const [feedback, setFeedback] = useState<{ tone: "gain" | "loss"; text: string } | null>(null);

  const profileMutation = useMutation({
    mutationFn: () =>
      apiRequest("/auth/me", {
        method: "PATCH",
        body: JSON.stringify({ full_name: fullName }),
      }),
    onSuccess: () => {
      void refreshUser();
      setFeedback({ tone: "gain", text: "Profile updated." });
    },
    onError: (err) => setFeedback({ tone: "loss", text: (err as Error).message }),
  });

  const createAccountMutation = useMutation({
    mutationFn: () =>
      apiRequest<{ data: TradingAccount }>("/accounts", {
        method: "POST",
        body: JSON.stringify({
          name: accountName,
          initial_cash: initialCash,
          default_slippage_bps: slippageBps,
          default_fee_bps: feeBps,
        }),
      }),
    onSuccess: (res) => {
      setAccountName("");
      refetchAccounts();
      setActiveAccountId(res.data.id);
      setFeedback({
        tone: "gain",
        text: `Created paper account "${res.data.name}" funded with ${formatCurrency(res.data.initial_cash)} via balanced ledger entry.`,
      });
    },
    onError: (err) => setFeedback({ tone: "loss", text: (err as Error).message }),
  });

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-semibold tracking-tight">Settings &amp; Accounts</h1>
        <p className="text-xs text-muted-foreground mt-0.5">
          Manage your profile and provision additional simulated paper-trading accounts.
        </p>
      </div>

      {feedback && <AlertBox tone={feedback.tone}>{feedback.text}</AlertBox>}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        <Card>
          <CardHeader>
            <CardTitle>User Profile</CardTitle>
          </CardHeader>
          <CardBody>
            <form
              onSubmit={(e: React.FormEvent) => {
                e.preventDefault();
                profileMutation.mutate();
              }}
              className="space-y-3.5"
            >
              <div>
                <Label>Email</Label>
                <Input value={user?.email ?? ""} disabled />
              </div>
              <div>
                <Label htmlFor="prof-name">Full Name</Label>
                <Input id="prof-name" value={fullName} onChange={(e) => setFullName(e.target.value)} required />
              </div>
              <Button type="submit" disabled={profileMutation.isPending}>
                Save Profile
              </Button>
            </form>
          </CardBody>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Create Paper Trading Account</CardTitle>
          </CardHeader>
          <CardBody>
            <form
              onSubmit={(e: React.FormEvent) => {
                e.preventDefault();
                createAccountMutation.mutate();
              }}
              className="space-y-3.5"
            >
              <div>
                <Label htmlFor="acc-name">Account Name</Label>
                <Input
                  id="acc-name"
                  placeholder="Momentum Sandbox"
                  value={accountName}
                  onChange={(e) => setAccountName(e.target.value)}
                  required
                />
              </div>
              <div className="grid grid-cols-3 gap-2">
                <div>
                  <Label htmlFor="acc-cash">Starting Cash ($)</Label>
                  <Input id="acc-cash" type="number" min="100" value={initialCash} onChange={(e) => setInitialCash(e.target.value)} required />
                </div>
                <div>
                  <Label htmlFor="acc-slip">Slippage (bps)</Label>
                  <Input id="acc-slip" type="number" min="0" step="0.5" value={slippageBps} onChange={(e) => setSlippageBps(e.target.value)} />
                </div>
                <div>
                  <Label htmlFor="acc-fee">Fee (bps)</Label>
                  <Input id="acc-fee" type="number" min="0" step="0.5" value={feeBps} onChange={(e) => setFeeBps(e.target.value)} />
                </div>
              </div>
              <Button type="submit" className="w-full" disabled={createAccountMutation.isPending}>
                Create Funded Paper Account
              </Button>
            </form>
          </CardBody>
        </Card>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>Your Trading Accounts ({accounts.length})</CardTitle>
        </CardHeader>
        <div className="overflow-x-auto">
          <table className="w-full text-xs">
            <thead className="border-b border-border text-muted-foreground uppercase text-[10px]">
              <tr>
                <th className="px-4 py-2.5 text-left">Name</th>
                <th className="px-4 py-2.5 text-right">Initial Cash</th>
                <th className="px-4 py-2.5 text-right">Current Cash</th>
                <th className="px-4 py-2.5 text-right">Slippage / Fee (bps)</th>
                <th className="px-4 py-2.5 text-right">Status</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-border/60 font-mono tabular-nums">
              {accounts.map((a) => (
                <tr key={a.id}>
                  <td className="px-4 py-2.5 font-sans font-medium text-foreground">{a.name}</td>
                  <td className="px-4 py-2.5 text-right">{formatCurrency(a.initial_cash)}</td>
                  <td className="px-4 py-2.5 text-right">{formatCurrency(a.cash_balance)}</td>
                  <td className="px-4 py-2.5 text-right text-muted-foreground">
                    {a.default_slippage_bps} / {a.default_fee_bps}
                  </td>
                  <td className="px-4 py-2.5 text-right"><StatusPill status={a.status} /></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Card>
    </div>
  );
}
