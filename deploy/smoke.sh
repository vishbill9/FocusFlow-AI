#!/bin/sh
# Live check of the FocusFlow API from inside the api container: signs up a throwaway test user, gives AI-coach
# consent, asks for one session summary and one coach reply, prints which model answered, then deletes the test
# user. Uses made-up session numbers only. Run from /opt/focusflow:  sh app/deploy/smoke.sh
set -eu
cd "$(dirname "$0")/../.."
docker compose exec -T api python - <<'PY'
import secrets, sys
import httpx
from sqlalchemy import text
from app.config import get_settings
from app.db import get_engine

base = "http://127.0.0.1:8000"
key = get_settings().ollama_api_key
print("Ollama key set:", bool(key and key.get_secret_value()))
email = f"smoke-{secrets.token_hex(4)}@example.com"
c = httpx.Client(base_url=base, timeout=60)
try:
    r = c.post("/api/v1/auth/register", json={"email": email, "password": secrets.token_urlsafe(16), "display_name": "Smoke test"})
    r.raise_for_status()
    h = {"Authorization": "Bearer " + r.json()["access_token"]}
    print("sign-up:", r.status_code)
    c.post("/api/v1/me/consents", json={"kind": "ai_coach", "version": "1.0.0", "granted": True}, headers=h).raise_for_status()
    session = {"started_at": "2026-12-26T10:00:00+05:30", "ended_at": "2026-12-26T10:25:00+05:30",
               "target_min": 25, "focus_sec": 1500, "breaks_taken": 1, "cues_shown": 1, "cues_accepted": 1,
               "valid_readings": 100, "pulse_mean": 72.0, "pulse_min": 66.0, "pulse_max": 84.0,
               "breath_mean": 14.0, "breath_min": 12.0, "breath_max": 17.0, "used_demo_mode": False}
    s = c.post("/api/v1/ai/session-summary", json={"session": session}, headers=h)
    out = s.json()
    print("summary:", s.status_code, "| model:", out.get("model"), "| ai_made:", out.get("ai_made"),
          "| template:", out.get("template"), "| fallback_used:", out.get("fallback_used"))
    print("  headline:", out.get("headline"))
    ch = c.post("/api/v1/ai/coach-chat", json={"message": "I feel a bit restless, any tip?"}, headers=h)
    out = ch.json()
    print("coach:", ch.status_code, "| model:", out.get("model"), "| ai_made:", out.get("ai_made"),
          "| template:", out.get("template"))
    print("  reply:", (out.get("reply") or "")[:200])
finally:
    with get_engine().begin() as conn:
        n = conn.execute(text("DELETE FROM ff.users WHERE email = :e"), {"e": email}).rowcount
    print("test user removed:", n == 1)
PY
