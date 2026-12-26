#!/bin/sh
# Runs the real summary and coach prompts (sample numbers, no user data) against the primary model
# and says where it fails: network/timeout, empty answer, or a format/safety check. Prints no key and no
# answer text. Run from /opt/focusflow:  sh app/deploy/diagnose-ai.sh
set -eu
cd "$(dirname "$0")/../.."
docker compose exec -T api python - <<'PY'
import json, time
import httpx
from sqlalchemy import text
from app.ai import prompts, service
from app.ai.provider import OllamaCloud, ProviderError
from app.db import get_engine

cfg = service.load_config()
print(f"primary: {cfg.primary_model} | fallback: {cfg.fallback_model} | timeout: {cfg.ai_timeout_ms} ms")
with get_engine().connect() as conn:
    rows = conn.execute(text("select model, ok, fallback_used, latency_ms, output_tokens from ff.ai_requests "
                             "order by created_at desc limit 6")).all()
print("last AI calls (model, ok, fallback, ms, out tokens):")
for r in rows:
    print("  ", tuple(r))
session = {"planned_min": 25, "actual_min": 24, "breaks": 1, "signal_quality": "good",
           "pulse_mean": 72.0, "breath_mean": 14.0}
cases = [("summary", prompts.summary_prompt(session, []), service.parse_summary),
         ("coach", prompts.chat_prompt("I feel restless after lunch", session), service.parse_chat)]
for name, prompt, parse in cases:
    for timeout in (cfg.ai_timeout_ms / 1000, 90):
        t = time.perf_counter()
        try:
            res = OllamaCloud().chat(cfg.primary_model, prompt, timeout)
        except ProviderError as e:
            print(f"{name} @ {timeout:.0f}s limit: provider error after {time.perf_counter()-t:.1f}s: {str(e)[:100]}")
            continue
        stage = "passed all checks"
        try:
            parse(res.content)
        except ValueError as e:
            c = res.content.strip()
            try:
                keys = sorted(json.loads(c[c.find("{"):c.rfind("}") + 1]))
            except ValueError:
                keys = "none parsed"
            stage = f"failed check: {str(e)[:60]} | starts with {c[:1]!r} | keys: {keys}"
        print(f"{name} @ {timeout:.0f}s limit: {res.latency_ms} ms | {res.output_tokens} out tokens | "
              f"{len(res.content)} chars | {stage}")
        break
PY
