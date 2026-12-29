import React, { useState } from "react";
import { BarChart3, ShieldCheck } from "lucide-react";
import { useAuth } from "@/context/AuthContext";
import { AlertBox, Button, Card, CardBody, Input, Label } from "@/components/ui/primitives";

export function LoginPage() {
  const { login, register } = useAuth();
  const [mode, setMode] = useState<"login" | "register">("login");
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      if (mode === "login") {
        await login(email, password);
      } else {
        await register(fullName, email, password);
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : "Authentication failed");
    } finally {
      setSubmitting(false);
    }
  };

  const fillDemo = () => {
    setMode("login");
    setEmail("demo@meridian.local");
    setPassword("DemoPass123!");
  };

  return (
    <div className="min-h-screen bg-background flex items-center justify-center p-4">
      <div className="w-full max-w-md space-y-6">
        <div className="text-center space-y-2">
          <div className="inline-flex h-12 w-12 items-center justify-center rounded-xl bg-blue-600/20 border border-blue-500/40 text-blue-400">
            <BarChart3 className="h-6 w-6" />
          </div>
          <h1 className="text-2xl font-bold tracking-tight text-foreground">Meridian Paper Desk</h1>
          <p className="text-xs text-muted-foreground">
            Algorithmic paper trading, double-entry ledger accounting, risk controls &amp; backtesting.
          </p>
        </div>

        <Card>
          <CardBody className="space-y-4">
            <div className="grid grid-cols-2 rounded-md bg-[#0B0F17] p-1 border border-border">
              <button
                type="button"
                className={`rounded py-1.5 text-xs font-medium transition-colors ${
                  mode === "login" ? "bg-secondary text-foreground" : "text-muted-foreground"
                }`}
                onClick={() => setMode("login")}
              >
                Sign in
              </button>
              <button
                type="button"
                className={`rounded py-1.5 text-xs font-medium transition-colors ${
                  mode === "register" ? "bg-secondary text-foreground" : "text-muted-foreground"
                }`}
                onClick={() => setMode("register")}
              >
                Create account
              </button>
            </div>

            {error && <AlertBox tone="loss">{error}</AlertBox>}

            <form onSubmit={handleSubmit} className="space-y-3.5">
              {mode === "register" && (
                <div>
                  <Label htmlFor="full-name">Full name</Label>
                  <Input
                    id="full-name"
                    value={fullName}
                    onChange={(e) => setFullName(e.target.value)}
                    placeholder="Jordan Patel"
                    required
                  />
                </div>
              )}

              <div>
                <Label htmlFor="email">Email</Label>
                <Input
                  id="email"
                  type="email"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder="demo@meridian.local"
                  required
                />
              </div>

              <div>
                <Label htmlFor="password">Password</Label>
                <Input
                  id="password"
                  type="password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="••••••••"
                  minLength={8}
                  required
                />
              </div>

              <Button type="submit" className="w-full" disabled={submitting}>
                {submitting
                  ? "Authenticating..."
                  : mode === "login"
                  ? "Sign in to Trading Desk"
                  : "Create Account ($100k Paper Cash)"}
              </Button>
            </form>

            <div className="pt-3 border-t border-border flex items-center justify-between text-xs text-muted-foreground">
              <span className="inline-flex items-center gap-1.5">
                <ShieldCheck className="h-3.5 w-3.5 text-emerald-400" />
                Simulation only · No real money
              </span>
              <button type="button" onClick={fillDemo} className="text-blue-400 hover:underline font-medium">
                Use demo login
              </button>
            </div>
          </CardBody>
        </Card>
      </div>
    </div>
  );
}
