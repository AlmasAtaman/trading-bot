import { describe, expect, it, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { AuthProvider } from "@/context/AuthContext";
import { LoginPage } from "@/pages/LoginPage";

describe("LoginPage", () => {
  it("renders sign-in form and populates demo credentials", async () => {
    const user = userEvent.setup();
    render(
      <AuthProvider>
        <LoginPage />
      </AuthProvider>
    );

    expect(screen.getByText(/Your Strategy, Simulated/i)).toBeInTheDocument();
    expect(screen.getByText(/Simulation only/i)).toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: /Use demo login/i }));

    expect(screen.getByLabelText(/Email/i)).toHaveValue("demo@meridian.local");
    expect(screen.getByLabelText(/Password/i)).toHaveValue("DemoPass123!");
  });

  it("switches to account registration mode", async () => {
    const user = userEvent.setup();
    vi.stubGlobal("fetch", vi.fn());
    render(
      <AuthProvider>
        <LoginPage />
      </AuthProvider>
    );

    await user.click(screen.getByRole("button", { name: /Create account/i }));
    expect(screen.getByLabelText(/Full name/i)).toBeInTheDocument();
    expect(screen.getByRole("button", { name: /\$100k Paper Cash/i })).toBeInTheDocument();
    vi.unstubAllGlobals();
  });
});
