// Thin client for the FocusFlow admin API. Tokens live in memory only, so a reload signs out.

export const API_BASE: string =
  import.meta.env.VITE_API_BASE_URL ?? "https://ff-api.srv1857116.hstgr.cloud";

export class ApiError extends Error {
  constructor(
    public status: number,
    public code: string,
  ) {
    super(code);
  }
}

export interface Overview {
  users: number;
  synthetic_users: number;
  new_users_7d: number;
  sessions_7d: number;
  focus_min_7d: number;
  ai_calls_24h: number;
  ai_calls_month: number;
  ai_cost_month_usd: number;
  ai_success_rate_7d: number | null;
}

export interface UsageRow {
  date: string;
  model: string;
  calls: number;
  ok: number;
  fallback: number;
  avg_latency_ms: number;
  input_tokens: number;
  output_tokens: number;
}

export interface AiConfig {
  ai_enabled: boolean;
  provider: "ollama_cloud" | "openrouter";
  primary_model: string;
  fallback_model: string;
  ai_timeout_ms: number;
  per_user_daily_ai: number;
  per_ip_daily_ai: number;
  monthly_budget_usd: number;
  monthly_request_cap: number;
  updated_at: string;
}

let token: string | null = null;

async function call<T>(method: string, path: string, body?: unknown): Promise<T> {
  let res: Response;
  try {
    res = await fetch(`${API_BASE}${path}`, {
      method,
      headers: {
        "Content-Type": "application/json",
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
  } catch {
    throw new ApiError(0, "network_error");
  }
  if (!res.ok) {
    let code = `http_${res.status}`;
    try {
      code = (await res.json()).error?.code ?? code;
    } catch {
      // keep the status-based code
    }
    throw new ApiError(res.status, code);
  }
  return (await res.json()) as T;
}

export async function signIn(email: string, password: string): Promise<void> {
  const out = await call<{ access_token: string; user: { role: string } }>(
    "POST",
    "/api/v1/auth/login",
    { email, password },
  );
  if (out.user.role !== "admin") throw new ApiError(403, "not_admin");
  token = out.access_token;
}

export function signOut(): void {
  token = null;
}

export const getOverview = () => call<Overview>("GET", "/api/v1/admin/overview");
export const getUsage = (days: number) =>
  call<{ rows: UsageRow[] }>("GET", `/api/v1/admin/ai-usage?days=${days}`).then((r) => r.rows);
export const getConfig = () => call<AiConfig>("GET", "/api/v1/admin/config");
export const patchConfig = (changes: Partial<AiConfig>) =>
  call<AiConfig>("PATCH", "/api/v1/admin/config", changes);

/** Plain words for error codes. */
export function explain(e: unknown): string {
  const code = e instanceof ApiError ? e.code : "unknown";
  const words: Record<string, string> = {
    invalid_credentials: "That email and password don't match.",
    not_admin: "This account isn't an admin.",
    rate_limited: "Too many tries. Wait a few minutes.",
    network_error: "Can't reach the FocusFlow API.",
    not_authenticated: "Your sign-in ran out. Sign in again.",
    invalid_request: "One of the values is out of range.",
  };
  return words[code] ?? `Something went wrong (${code}).`;
}
