from fastapi.testclient import TestClient

from app import db
from app.config import get_settings


def test_healthz_ok(client: TestClient) -> None:
    r = client.get("/healthz")
    assert r.status_code == 200
    assert r.json() == {"status": "ok", "db": "ok", "version": "dev"}


def test_healthz_503_when_db_down(client: TestClient, monkeypatch) -> None:
    monkeypatch.setattr(db, "ping", lambda: False)
    r = client.get("/healthz")
    assert r.status_code == 503
    assert r.json()["db"] == "down"


def test_ping_false_on_bad_url(monkeypatch) -> None:
    db.get_engine.cache_clear()
    get_settings.cache_clear()
    monkeypatch.setenv("FF_DATABASE_URL", "postgresql+psycopg://x:y@127.0.0.1:1/none")
    try:
        assert db.ping() is False
    finally:
        db.get_engine.cache_clear()
        get_settings.cache_clear()
