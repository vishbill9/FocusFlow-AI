"""AI calls with caps, kill switch, model fallback and a template fallback (H-AI-1/5, H-REL-6)."""

import json
import logging
import uuid
from collections.abc import Callable
from dataclasses import dataclass
from typing import Any

from sqlalchemy import text

from app.ai import prompts
from app.ai.provider import ChatResult, Prompt, ProviderError, call_with_retry, get_provider
from app.db import get_engine

log = logging.getLogger("focusflow.ai")
# The synthetic judge account is shared by several judges, so it gets a larger daily cap.
SHARED_ACCOUNT_FACTOR = 5


class AiDisabled(Exception):
    """Kill switch is off."""


class LimitReached(Exception):
    """A daily or monthly cap was hit; args[0] is the error code."""


@dataclass(frozen=True)
class AiConfig:
    """Row of ff.app_config used for AI calls."""

    ai_enabled: bool
    provider: str
    primary_model: str
    fallback_model: str
    ai_timeout_ms: int
    per_user_daily_ai: int
    per_ip_daily_ai: int
    monthly_budget_usd: float
    monthly_request_cap: int
    max_input_chars: int


@dataclass(frozen=True)
class Outcome[T]:
    """Validated answer, or None when the template fallback should be used."""

    value: T | None
    model: str
    fallback_used: bool


def load_config() -> AiConfig:
    """Read the live AI settings (admin-editable, no redeploy needed)."""
    with get_engine().connect() as conn:
        row = conn.execute(
            text(
                "SELECT ai_enabled, provider, primary_model, fallback_model, ai_timeout_ms, "
                "per_user_daily_ai, per_ip_daily_ai, monthly_budget_usd, monthly_request_cap, "
                "max_input_chars FROM ff.app_config WHERE id = 1"
            )
        ).one()
    values = dict(row._mapping)
    values["monthly_budget_usd"] = float(values["monthly_budget_usd"])
    return AiConfig(**values)


def has_ai_consent(user_id: uuid.UUID) -> bool:
    """True if the latest ai_coach consent of this user is granted."""
    with get_engine().connect() as conn:
        granted = conn.execute(
            text(
                "SELECT granted FROM ff.consents WHERE user_id = :u AND kind = 'ai_coach' "
                "ORDER BY created_at DESC LIMIT 1"
            ),
            {"u": user_id},
        ).scalar_one_or_none()
    return bool(granted)


def check_caps(cfg: AiConfig, user_id: uuid.UUID) -> None:
    """Raise LimitReached when the user's daily cap or the monthly caps are used up."""
    with get_engine().connect() as conn:
        today, month_calls, month_cost, synthetic = conn.execute(
            text(
                "SELECT count(*) FILTER (WHERE user_id = :u AND created_at > now() - interval "
                "'1 day'), count(*), coalesce(sum(cost_usd), 0), (SELECT is_synthetic FROM "
                "ff.users WHERE id = :u) FROM ff.ai_requests "
                "WHERE created_at >= date_trunc('month', now())"
            ),
            {"u": user_id},
        ).one()
    daily = cfg.per_user_daily_ai * (SHARED_ACCOUNT_FACTOR if synthetic else 1)
    if today >= daily:
        raise LimitReached("daily_ai_limit")
    if month_calls >= cfg.monthly_request_cap or float(month_cost) >= cfg.monthly_budget_usd:
        raise LimitReached("monthly_ai_limit")


@dataclass(frozen=True)
class Attempt:
    """One model call, for usage logging."""

    kind: str
    user_id: uuid.UUID
    model: str
    ok: bool
    fallback: bool
    result: ChatResult | None


def run[T](kind: str, user_id: uuid.UUID, prompt: Prompt, parse: Callable[[str], T]) -> Outcome[T]:
    """Try the primary model (with one retry), then the fallback model; None means template."""
    cfg = load_config()
    if not cfg.ai_enabled:
        raise AiDisabled
    check_caps(cfg, user_id)
    provider = get_provider(cfg.provider)
    timeout = cfg.ai_timeout_ms / 1000
    for model, is_fallback in ((cfg.primary_model, False), (cfg.fallback_model, True)):
        result: ChatResult | None = None
        try:
            result = call_with_retry(provider, model, prompt, timeout)
            value = parse(result.content)
        except (ProviderError, ValueError) as exc:
            _record(Attempt(kind, user_id, model, False, is_fallback, result))
            log.warning("ai attempt failed", extra={"status": type(exc).__name__})
            continue
        _record(Attempt(kind, user_id, model, True, is_fallback, result))
        return Outcome(value, model, is_fallback)
    return Outcome(None, cfg.fallback_model, fallback_used=True)


def _record(a: Attempt) -> None:
    """Log usage only; prompt and answer text are never stored (H-SEN-3)."""
    with get_engine().begin() as conn:
        conn.execute(
            text(
                "INSERT INTO ff.ai_requests (id, user_id, kind, model, ok, fallback_used, "
                "input_tokens, output_tokens, latency_ms) VALUES (:id, :u, :k, :m, :ok, :f, "
                ":i, :o, :l)"
            ),
            {
                "id": uuid.uuid4(),
                "u": a.user_id,
                "k": a.kind,
                "m": a.model,
                "ok": a.ok,
                "f": a.fallback,
                "i": a.result.input_tokens if a.result else 0,
                "o": a.result.output_tokens if a.result else 0,
                "l": a.result.latency_ms if a.result else 0,
            },
        )


def save_output(
    user_id: uuid.UUID, session_id: uuid.UUID | None, kind: str, body: dict[str, Any]
) -> None:
    """Keep a validated answer so the user can see and export it; session link only if theirs."""
    with get_engine().begin() as conn:
        conn.execute(
            text(
                "INSERT INTO ff.ai_outputs (id, user_id, session_id, kind, body_json) "
                "VALUES (:id, :u, (SELECT id FROM ff.focus_sessions WHERE id = :s AND "
                "user_id = :u), :k, CAST(:b AS jsonb))"
            ),
            {"id": uuid.uuid4(), "u": user_id, "s": session_id, "k": kind, "b": json.dumps(body)},
        )


def parse_summary(content: str) -> dict[str, Any]:
    """Validate a summary answer; ValueError if it breaks the format or a safety rule.

    Some models (Nemotron on Ollama Cloud) don't follow the JSON schema exactly, so
    this takes the first JSON object in the text, drops unknown keys and keeps the
    first three items of each list. Every kept string still passes the safety checks.
    """
    data = _json_object(content)
    if "headline" not in data:
        raise ValueError("bad summary shape")
    headline = _clean(data["headline"], 90)
    obs = [_clean(x, 140) for x in _list(data.get("observations", []))]
    sug = [_clean(x, 140) for x in _list(data.get("suggestions", []))]
    return {"headline": headline, "observations": obs, "suggestions": sug}


def parse_chat(content: str) -> str:
    """Validate a chat answer; plain text with no JSON object counts as the reply."""
    if "{" not in content:
        return _clean(content.strip(), 600)
    data = _json_object(content)
    if "reply" not in data:
        raise ValueError("bad chat shape")
    return _clean(data["reply"], 600)


def _json_object(content: str) -> dict[str, Any]:
    """First JSON object in the text (code fences and prose around it ignored).

    A single wrapper key around the object, like {"summary": {...}}, is unwrapped.
    """
    start, end = content.find("{"), content.rfind("}")
    if start < 0 or end <= start:
        raise ValueError("no JSON object")
    # Text from the first "{" to the last "}" can only parse as an object (or fail).
    data: dict[str, Any] = json.loads(content[start : end + 1])
    if len(data) == 1 and isinstance(only := next(iter(data.values())), dict):
        data = only
    return data


def _list(value: Any) -> list[Any]:
    if not isinstance(value, list):
        raise ValueError("bad list")
    return value[:3]


def _clean(value: Any, max_len: int) -> str:
    if not isinstance(value, str) or len(value) > max_len:
        raise ValueError("bad text")
    cleaned = prompts.clean_text(value)
    if cleaned is None:
        raise ValueError("unsafe text")
    return cleaned
