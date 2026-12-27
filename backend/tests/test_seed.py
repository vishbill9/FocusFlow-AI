from collections.abc import Iterator
from datetime import UTC, datetime

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import text

from app import seed
from app.ai import service
from app.db import get_engine
from tests.helpers import truncate
from tests.test_ai import GOOD, use


@pytest.fixture(autouse=True)
def clean(migrated: None) -> Iterator[None]:
    truncate()
    with get_engine().begin() as conn:
        conn.execute(text("UPDATE ff.app_config SET ai_enabled = true, per_user_daily_ai = 2"))
    yield


def login(client: TestClient, password: str) -> dict[str, str]:
    r = client.post("/api/v1/auth/login", json={"email": seed.JUDGE_EMAIL, "password": password})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


def test_judge_account_signs_in_and_sees_seven_demo_sessions(client: TestClient, capsys) -> None:
    assert seed.main(["seed", "judge"]) == 0
    password = capsys.readouterr().out.split("Password: ")[1].split()[0]
    h = login(client, password)
    me = client.get("/api/v1/me", headers=h).json()
    assert me["cloud_sync_enabled"] is True
    rows = client.get("/api/v1/sessions?limit=20", headers=h).json()["items"]
    assert len(rows) == 7
    assert all(r["used_demo_mode"] for r in rows)
    consents = {
        c["kind"]: c["granted"] for c in client.get("/api/v1/me/consents", headers=h).json()
    }
    assert consents == {
        "camera_processing": True,
        "cloud_sync": True,
        "ai_coach": True,
        "sdk_telemetry": False,
    }


def test_rerun_keeps_password_and_replaces_sessions(client: TestClient, capsys) -> None:
    _, first = seed.seed_judge()
    assert first
    _, again = seed.seed_judge()
    assert again is None
    assert seed.main(["seed", "judge"]) == 0
    assert "Password unchanged" in capsys.readouterr().out
    h = login(client, first)
    assert len(client.get("/api/v1/sessions?limit=20", headers=h).json()["items"]) == 7


def test_new_password_replaces_old(client: TestClient) -> None:
    _, old = seed.seed_judge()
    _, new = seed.seed_judge(new_password=True)
    assert old and new and old != new
    bad = client.post("/api/v1/auth/login", json={"email": seed.JUDGE_EMAIL, "password": old})
    assert bad.status_code == 401
    login(client, new)


def test_judge_account_cannot_be_deleted(client: TestClient) -> None:
    _, password = seed.seed_judge()
    assert password
    h = login(client, password)
    r = client.delete("/api/v1/me", headers=h)
    assert r.status_code == 403
    assert r.json()["error"]["code"] == "demo_account"
    login(client, password)


def test_shared_judge_account_gets_larger_daily_ai_cap(client: TestClient, monkeypatch) -> None:
    _, password = seed.seed_judge()
    assert password
    h = login(client, password)
    use(monkeypatch, [GOOD] * 5)
    for _ in range(3):  # normal users stop at 2 with this config
        r = client.post("/api/v1/ai/session-summary", json={"session": _one()}, headers=h)
        assert r.status_code == 200, r.text
    assert service.SHARED_ACCOUNT_FACTOR == 5


def _one() -> dict[str, object]:
    return seed.sample_sessions(datetime.now(UTC))[0][1].model_dump(mode="json")


def test_bad_usage() -> None:
    assert seed.main(["seed"]) == 2
    assert seed.main(["seed", "judge", "--oops"]) == 2
