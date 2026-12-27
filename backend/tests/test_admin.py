from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import text

from app import seed
from app.db import get_engine
from tests.helpers import signup, truncate
from tests.test_ai import GOOD, summarise, use, user_with_consent


@pytest.fixture(autouse=True)
def clean(migrated: None) -> Iterator[None]:
    truncate()
    with get_engine().begin() as conn:
        conn.execute(
            text(
                "UPDATE ff.app_config SET ai_enabled = true, per_user_daily_ai = 20, "
                "primary_model = 'nemotron-3.5-super', fallback_model = 'gemma4:31b'"
            )
        )
    yield


def admin_headers(client: TestClient, capsys: pytest.CaptureFixture[str]) -> dict[str, str]:
    assert seed.main(["seed", "admin", "Boss@Example.com"]) == 0
    password = capsys.readouterr().out.split("Password: ")[1].split()[0]
    r = client.post("/api/v1/auth/login", json={"email": "boss@example.com", "password": password})
    assert r.status_code == 200, r.text
    assert r.json()["user"]["role"] == "admin"
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


ROUTES = ["/api/v1/admin/overview", "/api/v1/admin/ai-usage", "/api/v1/admin/config"]


@pytest.mark.parametrize("path", ROUTES)
def test_non_admins_get_404_and_anonymous_401(client: TestClient, path: str) -> None:
    h = signup(client, "user@example.com")
    assert client.get(path, headers=h).status_code == 404
    assert client.get(path).status_code == 401
    assert client.patch("/api/v1/admin/config", json={}, headers=h).status_code == 404


def test_overview_counts_real_and_demo_apart(client: TestClient, capsys, monkeypatch) -> None:
    h = admin_headers(client, capsys)
    seed.seed_judge()
    use(monkeypatch, [GOOD])
    summarise(client, user_with_consent(client, "real@example.com"))
    o = client.get("/api/v1/admin/overview", headers=h).json()
    assert o["users"] == 2  # admin + real user
    assert o["synthetic_users"] == 1
    assert o["sessions_7d"] == 0  # judge sessions are demo data
    assert o["ai_calls_24h"] == 1
    assert o["ai_success_rate_7d"] == 1.0
    assert set(o) >= {"new_users_7d", "focus_min_7d", "ai_calls_month", "ai_cost_month_usd"}


def test_overview_with_no_ai_calls(client: TestClient, capsys) -> None:
    o = client.get("/api/v1/admin/overview", headers=admin_headers(client, capsys)).json()
    assert o["ai_success_rate_7d"] is None


def test_ai_usage_rows_hold_numbers_only(client: TestClient, capsys, monkeypatch) -> None:
    h = admin_headers(client, capsys)
    use(monkeypatch, ["not json", GOOD])
    summarise(client, user_with_consent(client, "real@example.com"))
    rows = client.get("/api/v1/admin/ai-usage?days=7", headers=h).json()["rows"]
    by_model = {r["model"]: r for r in rows}
    assert by_model["nemotron-3.5-super"]["ok"] == 0
    assert by_model["gemma4:31b"]["ok"] == 1
    assert by_model["gemma4:31b"]["fallback"] == 1
    assert set(rows[0]) == {
        "date",
        "model",
        "calls",
        "ok",
        "fallback",
        "avg_latency_ms",
        "input_tokens",
        "output_tokens",
    }
    assert client.get("/api/v1/admin/ai-usage?days=0", headers=h).status_code == 422


def test_kill_switch_takes_effect_at_once(client: TestClient, capsys, monkeypatch) -> None:
    h = admin_headers(client, capsys)
    r = client.patch("/api/v1/admin/config", json={"ai_enabled": False}, headers=h)
    assert r.status_code == 200 and r.json()["ai_enabled"] is False
    use(monkeypatch, [GOOD])
    assert summarise(client, user_with_consent(client, "real@example.com")).status_code == 503
    client.patch("/api/v1/admin/config", json={"ai_enabled": True}, headers=h)
    assert client.get("/api/v1/admin/config", headers=h).json()["ai_enabled"] is True


def test_config_patch_validates_and_keeps_other_fields(client: TestClient, capsys) -> None:
    h = admin_headers(client, capsys)
    r = client.patch(
        "/api/v1/admin/config",
        json={"primary_model": "nemotron-3-super", "per_user_daily_ai": 10},
        headers=h,
    )
    assert r.json()["primary_model"] == "nemotron-3-super"
    assert r.json()["fallback_model"] == "gemma4:31b"
    for bad in (
        {"primary_model": "x; DROP TABLE"},
        {"ai_timeout_ms": 100},
        {"role": "admin"},
        {"ai_enabled": None},
        {"provider": "someone-else"},
    ):
        assert client.patch("/api/v1/admin/config", json=bad, headers=h).status_code == 422, bad
    assert client.patch("/api/v1/admin/config", json={}, headers=h).status_code == 200


def test_promote_existing_and_reset_password(client: TestClient, capsys) -> None:
    signup(client, "user@example.com")
    assert seed.ensure_admin("user@example.com", new_password=False) is None
    assert seed.ensure_admin("user@example.com", new_password=True)
    assert seed.main(["seed", "admin", "user@example.com"]) == 0
    assert "Password unchanged" in capsys.readouterr().out
    assert seed.main(["seed", "admin"]) == 2
    assert seed.main(["seed", "admin", "not-an-email"]) == 2
