import React from "react";
import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

const buttonStyles = cva(
  "inline-flex items-center justify-center gap-2 rounded-md text-sm font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring disabled:pointer-events-none disabled:opacity-50",
  {
    variants: {
      variant: {
        default: "bg-blue-600 text-white hover:bg-blue-500",
        secondary: "bg-secondary text-secondary-foreground hover:bg-slate-700/70 border border-border",
        ghost: "hover:bg-secondary/80 text-muted-foreground hover:text-foreground",
        danger: "bg-rose-600/90 text-white hover:bg-rose-500",
        success: "bg-emerald-600/90 text-white hover:bg-emerald-500",
        outline: "border border-border bg-transparent text-foreground hover:bg-secondary/60",
      },
      size: {
        sm: "h-8 px-3 text-xs",
        md: "h-9 px-4",
        lg: "h-10 px-5",
      },
    },
    defaultVariants: {
      variant: "default",
      size: "md",
    },
  }
);

export interface ButtonProps
  extends React.ButtonHTMLAttributes<HTMLButtonElement>,
    VariantProps<typeof buttonStyles> {}

export function Button({ className, variant, size, ...props }: ButtonProps) {
  return <button className={cn(buttonStyles({ variant, size }), className)} {...props} />;
}

export function Card({ className, ...props }: React.HTMLAttributes<HTMLDivElement>) {
  return (
    <div
      className={cn("rounded-lg border border-border bg-card text-card-foreground", className)}
      {...props}
    />
  );
}

export function CardHeader({ className, ...props }: React.HTMLAttributes<HTMLDivElement>) {
  return <div className={cn("flex items-center justify-between px-5 py-4 border-b border-border/70", className)} {...props} />;
}

export function CardTitle({ className, ...props }: React.HTMLAttributes<HTMLHeadingElement>) {
  return <h3 className={cn("text-sm font-semibold tracking-tight text-foreground", className)} {...props} />;
}

export function CardBody({ className, ...props }: React.HTMLAttributes<HTMLDivElement>) {
  return <div className={cn("p-5", className)} {...props} />;
}

const badgeStyles = cva(
  "inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 text-[11px] font-medium border",
  {
    variants: {
      tone: {
        neutral: "bg-slate-800/70 text-slate-300 border-slate-700/80",
        gain: "bg-emerald-500/10 text-emerald-400 border-emerald-500/25",
        loss: "bg-rose-500/10 text-rose-400 border-rose-500/25",
        warn: "bg-amber-500/10 text-amber-400 border-amber-500/25",
        info: "bg-blue-500/10 text-blue-400 border-blue-500/25",
      },
    },
    defaultVariants: {
      tone: "neutral",
    },
  }
);

export function Badge({
  className,
  tone,
  ...props
}: React.HTMLAttributes<HTMLSpanElement> & VariantProps<typeof badgeStyles>) {
  return <span className={cn(badgeStyles({ tone }), className)} {...props} />;
}

export function Input({ className, ...props }: React.InputHTMLAttributes<HTMLInputElement>) {
  return (
    <input
      className={cn(
        "flex h-9 w-full rounded-md border border-input bg-[#0B0F17] px-3 py-1.5 text-sm text-foreground placeholder:text-muted-foreground/70 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring disabled:opacity-50",
        className
      )}
      {...props}
    />
  );
}

export function Select({ className, ...props }: React.SelectHTMLAttributes<HTMLSelectElement>) {
  return (
    <select
      className={cn(
        "flex h-9 w-full rounded-md border border-input bg-[#0B0F17] px-3 py-1.5 text-sm text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring disabled:opacity-50",
        className
      )}
      {...props}
    />
  );
}

export function Label({ className, ...props }: React.LabelHTMLAttributes<HTMLLabelElement>) {
  return <label className={cn("block text-xs font-medium text-muted-foreground mb-1.5", className)} {...props} />;
}

export function AlertBox({
  tone = "info",
  children,
  className,
}: {
  tone?: "info" | "gain" | "loss" | "warn";
  children: React.ReactNode;
  className?: string;
}) {
  const styles = {
    info: "bg-blue-500/10 border-blue-500/30 text-blue-200",
    gain: "bg-emerald-500/10 border-emerald-500/30 text-emerald-200",
    loss: "bg-rose-500/10 border-rose-500/30 text-rose-200",
    warn: "bg-amber-500/10 border-amber-500/30 text-amber-200",
  };
  return (
    <div className={cn("rounded-md border px-3.5 py-2.5 text-xs leading-relaxed", styles[tone], className)}>
      {children}
    </div>
  );
}

export function EmptyState({ title, description }: { title: string; description: string }) {
  return (
    <div className="flex flex-col items-center justify-center py-12 text-center">
      <p className="text-sm font-medium text-foreground">{title}</p>
      <p className="mt-1 text-xs text-muted-foreground max-w-sm">{description}</p>
    </div>
  );
}

export function StatCard({
  label,
  value,
  sub,
  toneClass = "text-foreground",
}: {
  label: string;
  value: string;
  sub?: string;
  toneClass?: string;
}) {
  return (
    <Card className="p-4">
      <p className="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">{label}</p>
      <p className={cn("mt-1.5 text-xl font-semibold font-mono tabular-nums", toneClass)}>{value}</p>
      {sub && <p className="mt-1 text-[11px] text-muted-foreground tabular-nums">{sub}</p>}
    </Card>
  );
}

export function ToggleSwitch({
  checked,
  onChange,
  disabled,
  label,
}: {
  checked: boolean;
  onChange: (next: boolean) => void;
  disabled?: boolean;
  label?: string;
}) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={checked}
      aria-label={label}
      disabled={disabled}
      onClick={() => onChange(!checked)}
      className={cn(
        "relative inline-flex h-5 w-9 shrink-0 cursor-pointer rounded-full border transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring disabled:opacity-50",
        checked ? "bg-emerald-500 border-emerald-400" : "bg-slate-700 border-slate-600"
      )}
    >
      <span
        className={cn(
          "pointer-events-none inline-block h-4 w-4 transform rounded-full bg-white shadow transition-transform",
          checked ? "translate-x-4" : "translate-x-0"
        )}
      />
    </button>
  );
}

export function StatusPill({ status }: { status: string }) {
  const map: Record<string, "gain" | "loss" | "warn" | "info" | "neutral"> = {
    filled: "gain",
    passed: "gain",
    active: "gain",
    enabled: "gain",
    completed: "gain",
    ordered: "gain",
    BUY: "gain",
    pending: "warn",
    partially_filled: "info",
    running: "info",
    generated: "info",
    paused: "neutral",
    cancelled: "neutral",
    skipped: "neutral",
    archived: "neutral",
    rejected: "loss",
    failed: "loss",
    halted: "loss",
    SELL: "loss",
  };
  return <Badge tone={map[status] ?? "neutral"}>{status.replaceAll("_", " ").toUpperCase()}</Badge>;
}
