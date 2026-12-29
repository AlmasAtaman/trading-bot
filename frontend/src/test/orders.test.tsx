import { afterEach, describe, expect, it, vi } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { OrdersPage } from "@/pages/OrdersPage";

vi.mock("@/context/AccountContext", () => ({
  useAccount: () => ({ activeAccountId: 1, refetchAccounts: vi.fn() }),
}));

function setup(postStatus: number, postBody: unknown) {
  const keys: string[] = [];
  vi.stubGlobal(
    "fetch",
    vi.fn(async (_url: string, init?: RequestInit) => {
      const isPost = init?.method === "POST";
      if (isPost) keys.push((init?.headers as Record<string, string>)["Idempotency-Key"]);
      return new Response(JSON.stringify(isPost ? postBody : { data: [] }), { status: isPost ? postStatus : 200 });
    })
  );
  render(
    <QueryClientProvider client={new QueryClient()}>
      <OrdersPage />
    </QueryClientProvider>
  );
  return keys;
}

const filled = { data: { id: 1, status: "filled", side: "BUY", quantity: "10", symbol: "AAPL" } };

describe("OrdersPage idempotency key", () => {
  afterEach(() => vi.unstubAllGlobals());

  it("is reused for an identical resubmit and replaced when the ticket changes", async () => {
    const user = userEvent.setup();
    const keys = setup(201, filled);
    const submit = screen.getByRole("button", { name: /Place BUY Order/i });

    await user.click(submit);
    await waitFor(() => expect(submit).toBeEnabled());
    await user.click(submit);
    await waitFor(() => expect(keys).toHaveLength(2));
    expect(keys[1]).toBe(keys[0]);

    await user.type(screen.getByLabelText("Quantity"), "5");
    await user.click(submit);
    await waitFor(() => expect(keys).toHaveLength(3));
    expect(keys[2]).not.toBe(keys[0]);
  });

  it("is replaced after a rejection so the order can be tried again", async () => {
    const user = userEvent.setup();
    const keys = setup(422, { message: "kill switch is active" });
    const submit = screen.getByRole("button", { name: /Place BUY Order/i });

    await user.click(submit);
    await screen.findByText(/kill switch is active/i);
    await user.click(submit);
    await waitFor(() => expect(keys).toHaveLength(2));
    expect(keys[1]).not.toBe(keys[0]);
  });
});
