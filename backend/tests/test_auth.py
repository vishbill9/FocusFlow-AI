import uuid
from collections.abc import Iterator
from datetime import UTC, datetime, timedelta

import jwt
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import text

from app.config import Settings, get_settings
from app.db import get_engine
from app.security import ALGORITHM, create_access_token, decode_access_token, verify_password

PW = "correct horse battery"


@pytest.fixture(autouse=True)
def clean(migrated: None) -> Iterator[None]:
    with get_engine().begin() as conn:
        conn.execute(text("TRUNCATE ff.users, ff.rate_limits CASCADE"))
    yield


def register(client: TestClient, email: str = "judge@example.com", pw: str = PW):
    return client.post(
        "/api/v1/auth/register",
        json={"email": email, "password": pw, "display_name": "Judge"},
    )


def test_register_login_me_happy_path(client: TestClient) -> None:
    r = register(client)
    assert r.status_code == 201
    body = r.json()
    assert body["user"]["email"] == "judge@example.com"
    assert body["user"]["role"] == "user"
    assert body["user"]["cloud_sync_enabled"] is False
    r = client.post("/api/v1/auth/login", json={"email": "Judge@Example.com", "password": PW})
    assert r.status_code == 200
    me = client.get("/api/v1/me", headers={"Authorization": f"Bearer {r.json()['access_token']}"})
    assert me.status_code == 200
    assert me.json()["display_name"] == "Judge"


def test_password_is_stored_as_argon2id(client: TestClient) -> None:
    register(client)
    with get_engine().connect() as conn:
        stored = conn.execute(text("SELECT password_hash FROM ff.users")).scalar_one()
    assert stored.startswith("$argon2id$")
    assert PW not in stored


def test_duplicate_email_409(client: TestClient) -> None:
    register(client)
    r = register(client, email="JUDGE@example.com")
    assert r.status_code == 409
    assert r.json()["error"]["code"] == "email_taken"


@pytest.mark.parametrize(
    "payload",
    [
        {"email": "a@example.com", "password": "short", "display_name": "A"},
        {"email": "not-an-email", "password": PW, "display_name": "A"},
        {"email": "a@example.com", "password": PW, "display_name": ""},
        {"email": "a@example.com", "password": PW, "display_name": "A", "role": "admin"},
    ],
)
def test_register_rejects_bad_input(client: TestClient, payload: dict[str, str]) -> None:
    r = client.post("/api/v1/auth/register", json=payload)
    assert r.status_code == 422


def test_wrong_password_and_unknown_email_look_the_same(client: TestClient) -> None:
    register(client)
    a = client.post("/api/v1/auth/login", json={"email": "judge@example.com", "password": "nope"})
    b = client.post("/api/v1/auth/login", json={"email": "ghost@example.com", "password": "nope"})
    assert a.status_code == b.status_code == 401
    assert a.json()["error"]["code"] == b.json()["error"]["code"] == "invalid_credentials"


def test_refresh_rotates_and_reuse_revokes_everything(client: TestClient) -> None:
    first = register(client).json()["refresh_token"]
    r = client.post("/api/v1/auth/refresh", json={"refresh_token": first})
    assert r.status_code == 200
    second = r.json()["refresh_token"]
    assert second != first
    reuse = client.post("/api/v1/auth/refresh", json={"refresh_token": first})
    assert reuse.status_code == 401
    after = client.post("/api/v1/auth/refresh", json={"refresh_token": second})
    assert after.status_code == 401


def test_expired_refresh_token_401(client: TestClient) -> None:
    token = register(client).json()["refresh_token"]
    with get_engine().begin() as conn:
        conn.execute(text("UPDATE ff.refresh_tokens SET expires_at = now() - interval '1 minute'"))
    r = client.post("/api/v1/auth/refresh", json={"refresh_token": token})
    assert r.status_code == 401


def test_unknown_refresh_token_401(client: TestClient) -> None:
    r = client.post("/api/v1/auth/refresh", json={"refresh_token": "x" * 40})
    assert r.status_code == 401


def test_logout_revokes_refresh_token(client: TestClient) -> None:
    token = register(client).json()["refresh_token"]
    assert client.post("/api/v1/auth/logout", json={"refresh_token": token}).status_code == 204
    r = client.post("/api/v1/auth/refresh", json={"refresh_token": token})
    assert r.status_code == 401


def test_me_requires_valid_token(client: TestClient) -> None:
    assert client.get("/api/v1/me").status_code == 401
    bad = client.get("/api/v1/me", headers={"Authorization": "Bearer garbage"})
    assert bad.status_code == 401
    assert bad.json()["error"]["code"] == "not_authenticated"


def test_expired_access_token_rejected(client: TestClient) -> None:
    secret = get_settings().jwt_secret.get_secret_value()
    past = datetime.now(UTC) - timedelta(hours=1)
    token = jwt.encode(
        {
            "sub": "00000000-0000-0000-0000-000000000000",
            "typ": "access",
            "iat": past,
            "exp": past + timedelta(minutes=1),
        },
        secret,
        algorithm=ALGORITHM,
    )
    assert client.get("/api/v1/me", headers={"Authorization": f"Bearer {token}"}).status_code == 401


def test_token_for_deleted_or_unknown_user_rejected(client: TestClient) -> None:
    token = create_access_token(uuid.uuid4(), "user")
    assert client.get("/api/v1/me", headers={"Authorization": f"Bearer {token}"}).status_code == 401


def test_token_with_bad_sub_rejected(client: TestClient) -> None:
    secret = get_settings().jwt_secret.get_secret_value()
    now = datetime.now(UTC)
    token = jwt.encode(
        {"sub": "not-a-uuid", "typ": "access", "iat": now, "exp": now + timedelta(minutes=5)},
        secret,
        algorithm=ALGORITHM,
    )
    assert client.get("/api/v1/me", headers={"Authorization": f"Bearer {token}"}).status_code == 401


def test_refresh_typ_token_is_not_an_access_token() -> None:
    secret = get_settings().jwt_secret.get_secret_value()
    now = datetime.now(UTC)
    token = jwt.encode(
        {"sub": "x", "typ": "refresh", "iat": now, "exp": now + timedelta(minutes=5)},
        secret,
        algorithm=ALGORITHM,
    )
    assert decode_access_token(token) is None


def test_login_rate_limit_429(client: TestClient) -> None:
    register(client)
    codes = [
        client.post(
            "/api/v1/auth/login", json={"email": "judge@example.com", "password": "x"}
        ).status_code
        for _ in range(11)
    ]
    assert codes[:10] == [401] * 10
    assert codes[10] == 429


def test_register_rate_limit_429_with_retry_after(client: TestClient) -> None:
    for i in range(5):
        assert register(client, email=f"u{i}@example.com").status_code == 201
    r = register(client, email="u9@example.com")
    assert r.status_code == 429
    assert r.headers["retry-after"] == "3600"


def test_rate_limit_window_resets(client: TestClient) -> None:
    for i in range(5):
        register(client, email=f"w{i}@example.com")
    with get_engine().begin() as conn:
        conn.execute(text("UPDATE ff.rate_limits SET window_start = now() - interval '2 hours'"))
    assert register(client, email="w9@example.com").status_code == 201


def test_verify_password_handles_garbage_hash() -> None:
    assert verify_password(PW, "not-a-hash") is False
    assert verify_password(PW, None) is False


def test_prod_rejects_default_jwt_secret() -> None:
    with pytest.raises(ValueError, match="FF_JWT_SECRET"):
        Settings(env="prod")
    ok = Settings(env="prod", jwt_secret="x" * 40)  # type: ignore[arg-type]
    assert ok.is_prod
