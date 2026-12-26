import uuid
from collections.abc import Iterator
from datetime import timedelta

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import text

from app import jobs
from app.db import get_engine
from app.services import account
from tests.helpers import PW, signup, truncate
from tests.test_sessions import body


@pytest.fixture(autouse=True)
def clean(migrated: None) -> Iterator[None]:
    truncate()
    yield


def test_patch_me(client: TestClient) -> None:
    h = signup(client, "a@example.com", sync=False)
    r = client.patch("/api/v1/me", json={"display_name": "  Asha  "}, headers=h)
    assert r.json()["display_name"] == "Asha"
    assert r.json()["cloud_sync_enabled"] is False
    r = client.patch("/api/v1/me", json={"cloud_sync_enabled": True}, headers=h)
    assert r.json()["cloud_sync_enabled"] is True
    assert r.json()["display_name"] == "Asha"
    assert client.patch("/api/v1/me", json={"role": "admin"}, headers=h).status_code == 422


def test_consents_latest_per_kind(client: TestClient) -> None:
    h = signup(client, "a@example.com")
    for granted in (True, False):
        r = client.post(
            "/api/v1/me/consents",
            json={"kind": "ai_coach", "version": "1.0.0", "granted": granted},
            headers=h,
        )
        assert r.status_code == 201
    client.post(
        "/api/v1/me/consents",
        json={"kind": "camera_processing", "version": "1.0.0", "granted": True},
        headers=h,
    )
    latest = {c["kind"]: c["granted"] for c in client.get("/api/v1/me/consents", headers=h).json()}
    assert latest == {"ai_coach": False, "camera_processing": True}
    bad = client.post(
        "/api/v1/me/consents",
        json={"kind": "selling_data", "version": "1", "granted": True},
        headers=h,
    )
    assert bad.status_code == 422


def test_export_has_own_data_only_and_no_secrets(client: TestClient) -> None:
    a = signup(client, "a@example.com")
    b = signup(client, "b@example.com")
    client.put(f"/api/v1/sessions/{uuid.uuid4()}", json=body(), headers=a)
    client.put(f"/api/v1/sessions/{uuid.uuid4()}", json=body(), headers=b)
    client.post(
        "/api/v1/me/consents",
        json={"kind": "cloud_sync", "version": "1.0.0", "granted": True},
        headers=a,
    )
    r = client.get("/api/v1/me/export", headers=a)
    assert r.status_code == 200
    data = r.json()
    assert data["user"]["email"] == "a@example.com"
    assert len(data["sessions"]) == 1
    assert len(data["consents"]) == 1
    assert data["ai_outputs"] == []
    assert "argon2" not in r.text
    assert "password" not in r.text


def test_delete_me_blocks_sign_in_and_purge_removes_rows(client: TestClient) -> None:
    h = signup(client, "a@example.com")
    client.put(f"/api/v1/sessions/{uuid.uuid4()}", json=body(), headers=h)
    login = client.post("/api/v1/auth/login", json={"email": "a@example.com", "password": PW})
    refresh = login.json()["refresh_token"]
    assert client.delete("/api/v1/me", headers=h).status_code == 202
    assert client.get("/api/v1/me", headers=h).status_code == 401
    again = client.post("/api/v1/auth/login", json={"email": "a@example.com", "password": PW})
    assert again.status_code == 401
    assert client.post("/api/v1/auth/refresh", json={"refresh_token": refresh}).status_code == 401
    assert account.purge() == 0  # still inside the 7-day grace period
    assert account.purge(grace=timedelta(0)) == 1
    with get_engine().connect() as conn:
        left = conn.execute(text("SELECT count(*) FROM ff.focus_sessions")).scalar_one()
    assert left == 0


def test_purge_job_cli(client: TestClient, capsys: pytest.CaptureFixture[str]) -> None:
    assert jobs.main(["jobs", "purge"]) == 0
    assert jobs.main(["jobs"]) == 2
    assert "usage" in capsys.readouterr().err
