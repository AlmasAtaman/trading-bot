import { describe, expect, it } from "vitest";
import { formatCurrency, formatPct, generateIdempotencyKey, pnlTone, shortUuid } from "@/lib/utils";

describe("Financial formatting utilities", () => {
  it("formats currency cleanly", () => {
    expect(formatCurrency("100000.5")).toBe("$100,000.50");
    expect(formatCurrency("-250.25")).toBe("-$250.25");
  });

  it("formats percentage with explicit sign for gains", () => {
    expect(formatPct("12.345")).toBe("+12.35%");
    expect(formatPct("-4.5")).toBe("-4.50%");
    expect(formatPct("0")).toBe("0.00%");
  });

  it("returns appropriate P&L color classes", () => {
    expect(pnlTone("10")).toBe("text-gain");
    expect(pnlTone("-0.01")).toBe("text-loss");
    expect(pnlTone("0")).toBe("text-muted-foreground");
  });

  it("generates unique idempotency keys and shortens UUIDs", () => {
    const k1 = generateIdempotencyKey("ord");
    const k2 = generateIdempotencyKey("ord");
    expect(k1).not.toBe(k2);
    expect(k1.startsWith("ord-")).toBe(true);
    expect(shortUuid("12345678-1234-1234-1234-123456789abc")).toBe("12345678…9abc");
  });
});
