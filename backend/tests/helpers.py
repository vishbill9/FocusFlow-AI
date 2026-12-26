"""Shared test helpers."""

from fastapi.testclient import TestClient
from sqlalchemy import text

from app.db import get_engine

PW = "correct horse battery"


def truncate() -> None:
    with get_engine().begin() as conn:
        # DELETE, not TRUNCATE ... CASCADE: a cascade would also empty ff.app_config.
        conn.execute(text("DELETE FROM ff.users"))
        conn.execute(text("TRUNCATE ff.rate_limits, ff.ai_requests"))


def signup(client: TestClient, email: str, sync: bool = True) -> dict[str, str]:
    """Register a user and return auth headers; optionally switch sync on."""
    r = client.post(
        "/api/v1/auth/register",
        json={"email": email, "password": PW, "display_name": email.split("@", maxsplit=1)[0]},
    )
    assert r.status_code == 201, r.text
    headers = {"Authorization": f"Bearer {r.json()['access_token']}"}
    if sync:
        assert (
            client.patch(
                "/api/v1/me", json={"cloud_sync_enabled": True}, headers=headers
            ).status_code
            == 200
        )
    return headers
