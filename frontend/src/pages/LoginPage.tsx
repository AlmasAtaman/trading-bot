import React, { useState } from "react";
import { ShieldCheck } from "lucide-react";
import { useAuth } from "@/context/AuthContext";
import { Logo } from "@/components/ui/Logo";
import { AlertBox, Button, Card, CardBody, Input, Label } from "@/components/ui/primitives";

// Sparklines drawn from the bundled sample price history.
const TICKER_CARDS = [
  { symbol: "AAPL", left: "4%", top: "56%", tilt: -14, path: "M0.0 15.6 L2.4 18.3 L4.9 19.1 L7.3 18.1 L9.7 14.4 L12.2 13.5 L14.6 10.8 L17.0 8.1 L19.5 5.6 L21.9 2.0 L24.3 2.3 L26.8 4.9 L29.2 9.7 L31.7 13.1 L34.1 16.8 L36.5 19.6 L39.0 21.0 L41.4 21.7 L43.8 22.0 L46.3 21.1 L48.7 18.8 L51.1 15.3 L53.6 12.4 L56.0 10.5" },
  { symbol: "MSFT", left: "10%", top: "30%", tilt: -9, path: "M0.0 7.5 L2.4 8.5 L4.9 9.5 L7.3 12.8 L9.7 15.3 L12.2 18.3 L14.6 20.0 L17.0 20.4 L19.5 22.0 L21.9 22.0 L24.3 21.3 L26.8 21.7 L29.2 20.4 L31.7 18.2 L34.1 16.1 L36.5 11.4 L39.0 8.6 L41.4 5.6 L43.8 2.0 L46.3 2.6 L48.7 2.0 L51.1 3.3 L53.6 7.3 L56.0 9.3" },
  { symbol: "NVDA", left: "24%", top: "11%", tilt: -5, path: "M0.0 10.5 L2.4 12.2 L4.9 15.4 L7.3 16.5 L9.7 20.3 L12.2 22.0 L14.6 20.0 L17.0 20.1 L19.5 16.7 L21.9 11.9 L24.3 6.9 L26.8 2.0 L29.2 2.0 L31.7 6.5 L34.1 9.5 L36.5 11.5 L39.0 18.2 L41.4 19.3 L43.8 19.0 L46.3 16.1 L48.7 13.7 L51.1 9.2 L53.6 4.9 L56.0 5.6" },
  { symbol: "SPY", left: "69%", top: "11%", tilt: 5, path: "M0.0 16.0 L2.4 13.9 L4.9 12.2 L7.3 10.1 L9.7 8.3 L12.2 6.2 L14.6 4.9 L17.0 3.6 L19.5 2.0 L21.9 2.1 L24.3 2.9 L26.8 4.0 L29.2 5.1 L31.7 5.2 L34.1 7.6 L36.5 9.9 L39.0 12.9 L41.4 15.5 L43.8 18.4 L46.3 20.3 L48.7 21.5 L51.1 21.8 L53.6 22.0 L56.0 21.2" },
  { symbol: "QQQ", left: "83%", top: "30%", tilt: 9, path: "M0.0 14.8 L2.4 13.3 L4.9 12.4 L7.3 13.6 L9.7 13.7 L12.2 14.5 L14.6 16.9 L17.0 18.3 L19.5 19.2 L21.9 20.7 L24.3 21.5 L26.8 22.0 L29.2 21.7 L31.7 21.2 L34.1 21.0 L36.5 19.8 L39.0 18.0 L41.4 15.3 L43.8 13.2 L46.3 9.9 L48.7 8.3 L51.1 6.6 L53.6 3.5 L56.0 2.0" },
  { symbol: "BTC-USD", left: "89%", top: "56%", tilt: 14, path: "M0.0 22.0 L2.4 21.5 L4.9 20.8 L7.3 18.6 L9.7 15.8 L12.2 13.2 L14.6 12.9 L17.0 11.5 L19.5 12.1 L21.9 15.5 L24.3 18.3 L26.8 20.0 L29.2 20.7 L31.7 21.5 L34.1 21.2 L36.5 20.5 L39.0 18.1 L41.4 14.4 L43.8 9.1 L46.3 7.2 L48.7 5.3 L51.1 2.0 L53.6 4.3 L56.0 9.2" },
];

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

  const tabClass = (active: boolean) =>
    `-mb-px border-b-2 px-1 pb-2 text-base transition-colors ${
      active ? "border-foreground font-semibold text-foreground" : "border-transparent text-muted-foreground"
    }`;

  return (
    <div className="relative min-h-screen overflow-hidden bg-background">
      <div
        aria-hidden="true"
        className="login-backdrop pointer-events-none absolute inset-x-0 bottom-[5vh] whitespace-nowrap text-center text-[9vw] font-semibold tracking-tighter leading-none"
      >
        it&apos;s only paper money
      </div>
      <div aria-hidden="true" className="hidden xl:block">
        {TICKER_CARDS.map((c) => (
          <div
            key={c.symbol}
            className="absolute flex h-24 w-24 flex-col items-center justify-center gap-2 rounded-lg bg-card shadow-soft"
            style={{ left: c.left, top: c.top, transform: `rotate(${c.tilt}deg)` }}
          >
            <svg viewBox="0 0 56 24" className="h-7 w-16">
              <path d={c.path} fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinejoin="round" />
            </svg>
            <span className="text-xs font-medium">{c.symbol}</span>
          </div>
        ))}
      </div>

      <header className="relative mx-auto max-w-[1080px] px-6 py-6">
        <Logo />
      </header>

      <div className="relative mx-auto w-full max-w-sm px-4 pb-16 pt-10 sm:pt-16">
        <div className="mb-10 text-center">
          <h1 className="text-[1.75rem] leading-tight whitespace-nowrap sm:-mx-20 sm:text-4xl">Your Strategy, Simulated</h1>
          <p className="mt-4 text-sm text-muted-foreground">Try out trading ideas with pretend money.</p>
        </div>

        <Card>
          <CardBody className="space-y-5 pt-6">
            <div className="flex justify-center gap-5 border-b border-border">
              <button
                type="button"
                className={tabClass(mode === "login")}
                onClick={() => setMode("login")}
              >
                Sign in
              </button>
              <button
                type="button"
                className={tabClass(mode === "register")}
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
                  ? "Sign In"
                  : "Create Account ($100k Paper Cash)"}
              </Button>
            </form>

            <div className="pt-3 border-t border-border flex items-center justify-between text-xs text-muted-foreground">
              <span className="inline-flex items-center gap-1.5">
                <ShieldCheck className="h-3.5 w-3.5 text-foreground" />
                Simulation only · No real money
              </span>
              <button type="button" onClick={fillDemo} className="font-medium text-foreground underline underline-offset-4">
                Use demo login
              </button>
            </div>
          </CardBody>
        </Card>
      </div>
    </div>
  );
}
