#!/bin/sh
# Shows which Nemotron and Gemma names your Ollama key can use, and how the configured models answer one tiny
# request (HTTP status, whether there was text, thinking length). Prints no key and no prompt text.
# Run from /opt/focusflow:  sh app/deploy/check-models.sh
set -eu
cd "$(dirname "$0")/../.."
docker compose exec -T api python - <<'PY'
import httpx
from sqlalchemy import text
from app.config import get_settings
from app.db import get_engine

s = get_settings()
key = s.ollama_api_key.get_secret_value() if s.ollama_api_key else ""
h = {"Authorization": f"Bearer {key}"}
tags = httpx.get(f"{s.ollama_base_url}/api/tags", headers=h, timeout=30).json()
names = sorted(m.get("name", "") for m in tags.get("models", []))
print("models with nemotron/gemma4 in the name:")
for n in names:
    if "nemotron" in n or "gemma4" in n:
        print("  ", n)
with get_engine().connect() as conn:
    primary, fallback = conn.execute(text("select primary_model, fallback_model from ff.app_config")).one()
for model in [primary, fallback]:
    body = {"model": model, "stream": False, "think": False,
            "messages": [{"role": "user", "content": "Reply with the JSON {\"ok\": true}"}],
            "format": {"type": "object", "properties": {"ok": {"type": "boolean"}}, "required": ["ok"]}}
    try:
        r = httpx.post(f"{s.ollama_base_url}/api/chat", json=body, headers=h, timeout=60)
        j = r.json() if r.headers.get("content-type", "").startswith("application/json") else {}
        msg = j.get("message") or {}
        print(f"{model}: HTTP {r.status_code} | text: {len((msg.get('content') or '').strip())} chars | "
              f"thinking: {len(msg.get('thinking') or '')} chars | error: {str(j.get('error', ''))[:120]}")
    except Exception as e:
        print(f"{model}: {type(e).__name__}")
PY
