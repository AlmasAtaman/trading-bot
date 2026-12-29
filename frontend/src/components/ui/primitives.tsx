import React from "react";
import { cva, type VariantProps } from "class-variance-authority";
import { cn, humanize } from "@/lib/utils";

const buttonStyles = cva(
  "inline-flex items-center justify-center gap-2 rounded-full text-sm font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring disabled:pointer-events-none disabled:opacity-50",
  {
    variants: {
      variant: {
        default: "bg-primary text-primary-foreground hover:bg-black",
        secondary: "bg-secondary text-secondary-foreground hover:bg-border border border-border",
        ghost: "hover:bg-secondary/80 text-muted-foreground hover:text-foreground",
        danger: "bg-loss text-white hover:opacity-90",
        success: "bg-gain text-white hover:opacity-90",
        outline: "border border-foreground bg-transparent text-foreground hover:bg-primary hover:text-primary-foreground",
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
      className={cn("overflow-hidden rounded-lg bg-card shadow-soft text-card-foreground", className)}
      {...props}
    />
  );
}

export function CardHeader({ className, ...props }: React.HTMLAttributes<HTMLDivElement>) {
  return <div className={cn("flex items-center justify-between px-6 pt-5 pb-3", className)} {...props} />;
}

export function CardTitle({ className, ...props }: React.HTMLAttributes<HTMLHeadingElement>) {
  return <h3 className={cn("text-base font-semibold tracking-tight text-foreground", className)} {...props} />;
}

export function CardBody({ className, ...props }: React.HTMLAttributes<HTMLDivElement>) {
  return <div className={cn("px-6 pb-6 pt-2", className)} {...props} />;
}

const badgeStyles = cva(
  "inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 text-xs font-medium",
  {
    variants: {
      tone: {
        neutral: "bg-secondary text-muted-foreground",
        gain: "bg-emerald-50 text-gain",
        loss: "bg-rose-50 text-loss",
        warn: "bg-amber-50 text-warn",
        info: "bg-secondary text-foreground",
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
        "flex h-10 w-full rounded-md border border-input bg-white px-3 py-1.5 text-sm text-foreground placeholder:text-muted-foreground/70 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring disabled:opacity-50",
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
        "flex h-10 w-full rounded-md border border-input bg-white px-3 py-1.5 text-sm text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring disabled:opacity-50",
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
    info: "bg-white border-border text-foreground",
    gain: "bg-emerald-50 border-emerald-200 text-gain",
    loss: "bg-rose-50 border-rose-200 text-loss",
    warn: "bg-amber-50 border-amber-200 text-warn",
  };
  return (
    <div className={cn("rounded-md border px-4 py-3 text-sm leading-relaxed", styles[tone], className)}>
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
    <Card className="p-4 sm:p-5">
      <p className="text-sm text-muted-foreground">{label}</p>
      <p className={cn("mt-1.5 text-lg font-medium sm:text-xl xl:text-2xl tracking-tight tabular-nums", toneClass)}>{value}</p>
      {sub && <p className="mt-1 text-xs text-muted-foreground tabular-nums">{sub}</p>}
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
        checked ? "bg-primary border-primary" : "bg-neutral-300 border-neutral-300"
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
  return <Badge tone={map[status] ?? "neutral"}>{humanize(status)}</Badge>;
}
