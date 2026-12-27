import AxeBuilder from "@axe-core/playwright";
import { expect, type Page, test } from "@playwright/test";

// The API is mocked: the smoke test checks the admin site itself, with made-up numbers.
const config = {
  ai_enabled: true,
  provider: "ollama_cloud",
  primary_model: "nemotron-3.5-super",
  fallback_model: "gemma4:31b",
  ai_timeout_ms: 20000,
  per_user_daily_ai: 20,
  per_ip_daily_ai: 60,
  monthly_budget_usd: 5,
  monthly_request_cap: 3000,
  updated_at: "2026-12-27T08:00:00Z",
};

async function mockApi(page: Page, role = "admin") {
  const state = { ...config };
  await page.route("http://api.test/**", async (route) => {
    const url = new URL(route.request().url());
    const json = (body: unknown, status = 200) =>
      route.fulfill({ status, contentType: "application/json", body: JSON.stringify(body) });
    if (url.pathname === "/api/v1/auth/login") {
      const { password } = route.request().postDataJSON();
      if (password !== "right-password") {
        return json({ error: { code: "invalid_credentials" } }, 401);
      }
      return json({ access_token: "t", refresh_token: "r", user: { role } });
    }
    if (url.pathname === "/api/v1/admin/overview") {
      return json({
        users: 12, synthetic_users: 1, new_users_7d: 4, sessions_7d: 31, focus_min_7d: 640,
        ai_calls_24h: 9, ai_calls_month: 57, ai_cost_month_usd: 0, ai_success_rate_7d: 0.96,
      });
    }
    if (url.pathname === "/api/v1/admin/ai-usage") {
      return json({
        days: 14,
        rows: [{ date: "2026-12-27", model: "nemotron-3.5-super", calls: 9, ok: 9, fallback: 0,
          avg_latency_ms: 1400, input_tokens: 4200, output_tokens: 610 }],
      });
    }
    if (url.pathname === "/api/v1/admin/config") {
      if (route.request().method() === "PATCH") Object.assign(state, route.request().postDataJSON());
      return json(state);
    }
    return json({ error: { code: "not_found" } }, 404);
  });
}

async function signIn(page: Page, password = "right-password") {
  await page.goto("/");
  await page.getByLabel("Email").fill("admin@example.com");
  await page.getByLabel("Password").fill(password);
  await page.getByRole("button", { name: "Sign in" }).click();
}

test("wrong password shows a plain message", async ({ page }) => {
  await mockApi(page);
  await signIn(page, "wrong");
  await expect(page.getByRole("alert")).toHaveText("That email and password don't match.");
});

test("a non-admin account is turned away", async ({ page }) => {
  await mockApi(page, "user");
  await signIn(page);
  await expect(page.getByRole("alert")).toHaveText("This account isn't an admin.");
});

test("admin sees overview and usage, and can switch the AI off", async ({ page }) => {
  await mockApi(page);
  await signIn(page);
  await expect(page.getByText("Sessions, 7 days")).toBeVisible();
  await expect(page.getByText("96%")).toBeVisible();

  await page.getByRole("button", { name: "AI usage" }).click();
  await expect(page.getByRole("cell", { name: "nemotron-3.5-super" })).toBeVisible();

  await page.getByRole("button", { name: "AI settings" }).click();
  page.once("dialog", (d) => d.accept());
  await page.getByRole("button", { name: "Turn AI off" }).click();
  await expect(page.getByRole("status")).toHaveText("AI coach is off.");
  await expect(page.getByRole("button", { name: "Turn AI on" })).toBeVisible();
});

for (const name of ["Sign in", "Overview", "AI usage", "AI settings"]) {
  test(`no accessibility violations: ${name}`, async ({ page }) => {
    await mockApi(page);
    if (name === "Sign in") {
      await page.goto("/");
    } else {
      await signIn(page);
      await page.getByRole("button", { name }).click();
      await expect(page.getByRole("heading", { level: 2, name })).toBeVisible();
    }
    const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa"]).analyze();
    expect(result.violations.map((v) => v.id)).toEqual([]);
  });
}
