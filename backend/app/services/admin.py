"""Read-only numbers and the AI settings for the admin dashboard. No personal data leaves here."""

import uuid
from typing import Any

from sqlalchemy import text

from app.db import get_engine

CONFIG_FIELDS = (
    "ai_enabled",
    "provider",
    "primary_model",
    "fallback_model",
    "ai_timeout_ms",
    "per_user_daily_ai",
    "per_ip_daily_ai",
    "monthly_budget_usd",
    "monthly_request_cap",
    "updated_at",
)

_OVERVIEW = text(
    """
    SELECT
      (SELECT count(*) FROM ff.users WHERE deleted_at IS NULL AND NOT is_synthetic) AS users,
      (SELECT count(*) FROM ff.users WHERE deleted_at IS NULL AND is_synthetic) AS synthetic_users,
      (SELECT count(*) FROM ff.users WHERE deleted_at IS NULL AND NOT is_synthetic
         AND created_at > now() - interval '7 days') AS new_users_7d,
      (SELECT count(*) FROM ff.focus_sessions WHERE NOT used_demo_mode
         AND started_at > now() - interval '7 days') AS sessions_7d,
      (SELECT coalesce(sum(focus_sec), 0) / 60 FROM ff.focus_sessions WHERE NOT used_demo_mode
         AND started_at > now() - interval '7 days') AS focus_min_7d,
      (SELECT count(*) FROM ff.ai_requests WHERE created_at > now() - interval '1 day')
         AS ai_calls_24h,
      (SELECT count(*) FROM ff.ai_requests WHERE created_at >= date_trunc('month', now()))
         AS ai_calls_month,
      (SELECT coalesce(sum(cost_usd), 0) FROM ff.ai_requests
         WHERE created_at >= date_trunc('month', now())) AS ai_cost_month_usd,
      (SELECT count(*) FILTER (WHERE ok) FROM ff.ai_requests
         WHERE created_at > now() - interval '7 days') AS ai_ok_7d,
      (SELECT count(*) FROM ff.ai_requests WHERE created_at > now() - interval '7 days')
         AS ai_calls_7d
    """
)

_USAGE = text(
    """
    SELECT created_at::date AS date, model, count(*) AS calls,
           count(*) FILTER (WHERE ok) AS ok, count(*) FILTER (WHERE fallback_used) AS fallback,
           coalesce(round(avg(latency_ms) FILTER (WHERE ok)), 0)::int AS avg_latency_ms,
           coalesce(sum(input_tokens), 0)::int AS input_tokens,
           coalesce(sum(output_tokens), 0)::int AS output_tokens
    FROM ff.ai_requests
    WHERE created_at > current_date - CAST(:days AS integer)
    GROUP BY 1, 2 ORDER BY 1 DESC, 2
    """
)


def overview() -> dict[str, Any]:
    """Headline counts for the Overview page (demo sessions and synthetic users kept apart)."""
    with get_engine().connect() as conn:
        row = dict(conn.execute(_OVERVIEW).one()._mapping)
    row["ai_cost_month_usd"] = float(row["ai_cost_month_usd"])
    calls = row.pop("ai_calls_7d")
    ok = row.pop("ai_ok_7d")
    row["ai_success_rate_7d"] = round(ok / calls, 3) if calls else None
    return row


def ai_usage(days: int) -> list[dict[str, Any]]:
    """AI calls per day and model: counts, failures, latency and tokens (never text)."""
    with get_engine().connect() as conn:
        return [dict(r._mapping) for r in conn.execute(_USAGE, {"days": days})]


def get_config() -> dict[str, Any]:
    """The live AI settings."""
    with get_engine().connect() as conn:
        row = conn.execute(
            text(f"SELECT {', '.join(CONFIG_FIELDS)} FROM ff.app_config WHERE id = 1")  # noqa: S608 - fixed column list
        ).one()
    values = dict(row._mapping)
    values["monthly_budget_usd"] = float(values["monthly_budget_usd"])
    return values


def update_config(admin_id: uuid.UUID, changes: dict[str, Any]) -> dict[str, Any]:
    """Apply only the given fields (names come from a strict schema, never from the client)."""
    if changes:
        allowed = {k: v for k, v in changes.items() if k in CONFIG_FIELDS}
        sets = ", ".join(f"{k} = :{k}" for k in allowed)
        with get_engine().begin() as conn:
            conn.execute(
                text(
                    f"UPDATE ff.app_config SET {sets}, updated_at = now(), "  # noqa: S608 - whitelisted names
                    "updated_by = :admin WHERE id = 1"
                ),
                {**allowed, "admin": admin_id},
            )
    return get_config()
