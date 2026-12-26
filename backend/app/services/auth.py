"""Accounts and refresh-token rotation. Parameterised SQL only."""

import uuid
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta

from sqlalchemy import Connection, text
from sqlalchemy.exc import IntegrityError

from app.config import get_settings
from app.db import get_engine
from app.security import (
    create_access_token,
    hash_password,
    hash_refresh_token,
    new_refresh_token,
    verify_password,
)


@dataclass(frozen=True)
class User:
    """Public view of an account."""

    id: uuid.UUID
    email: str
    display_name: str
    role: str
    cloud_sync_enabled: bool


@dataclass(frozen=True)
class TokenPair:
    """Access JWT plus opaque refresh token."""

    access_token: str
    refresh_token: str


class EmailTaken(Exception):
    """Register with an email that already has an account."""


def _issue(conn: Connection, user: User) -> TokenPair:
    token, token_hash = new_refresh_token()
    expires = datetime.now(UTC) + timedelta(days=get_settings().refresh_ttl_days)
    conn.execute(
        text(
            "INSERT INTO ff.refresh_tokens (id, user_id, token_hash, expires_at) "
            "VALUES (:id, :uid, :h, :exp)"
        ),
        {"id": uuid.uuid4(), "uid": user.id, "h": token_hash, "exp": expires},
    )
    return TokenPair(create_access_token(user.id, user.role), token)


def register(email: str, password: str, display_name: str) -> tuple[User, TokenPair]:
    """Create an account and sign it in."""
    uid = uuid.uuid4()
    try:
        with get_engine().begin() as conn:
            row = conn.execute(
                text(
                    "INSERT INTO ff.users (id, email, password_hash, display_name) "
                    "VALUES (:id, :e, :p, :n) "
                    "RETURNING id, email, display_name, role, cloud_sync_enabled"
                ),
                {"id": uid, "e": email, "p": hash_password(password), "n": display_name},
            ).one()
            user = User(*row)
            return user, _issue(conn, user)
    except IntegrityError as exc:
        raise EmailTaken from exc


def login(email: str, password: str) -> tuple[User, TokenPair] | None:
    """Return the user and new tokens, or None for any wrong email or password."""
    with get_engine().begin() as conn:
        row = conn.execute(
            text(
                "SELECT id, email, display_name, role, cloud_sync_enabled, password_hash "
                "FROM ff.users "
                "WHERE email = :e AND deleted_at IS NULL"
            ),
            {"e": email},
        ).one_or_none()
        stored = row[5] if row else None
        if not verify_password(password, stored) or row is None:
            return None
        user = User(*row[:5])
        return user, _issue(conn, user)


def refresh(token: str) -> TokenPair | None:
    """Rotate a refresh token. Reusing a revoked token revokes all of that user's tokens."""
    with get_engine().begin() as conn:
        row = conn.execute(
            text(
                "SELECT t.id, t.revoked_at, t.expires_at, "
                "u.id, u.email, u.display_name, u.role, u.cloud_sync_enabled "
                "FROM ff.refresh_tokens t JOIN ff.users u ON u.id = t.user_id "
                "WHERE t.token_hash = :h AND u.deleted_at IS NULL FOR UPDATE OF t"
            ),
            {"h": hash_refresh_token(token)},
        ).one_or_none()
        if row is None:
            return None
        token_id, revoked_at, expires_at, *user_cols = row
        user = User(*user_cols)
        if revoked_at is not None:
            _revoke_all(conn, user.id)
            return None
        if expires_at <= datetime.now(UTC):
            return None
        conn.execute(
            text("UPDATE ff.refresh_tokens SET revoked_at = now() WHERE id = :id"),
            {"id": token_id},
        )
        return _issue(conn, user)


def _revoke_all(conn: Connection, user_id: uuid.UUID) -> None:
    conn.execute(
        text(
            "UPDATE ff.refresh_tokens SET revoked_at = now() "
            "WHERE user_id = :u AND revoked_at IS NULL"
        ),
        {"u": user_id},
    )


def logout(token: str) -> None:
    """Revoke one refresh token; unknown tokens are ignored."""
    with get_engine().begin() as conn:
        conn.execute(
            text(
                "UPDATE ff.refresh_tokens SET revoked_at = now() "
                "WHERE token_hash = :h AND revoked_at IS NULL"
            ),
            {"h": hash_refresh_token(token)},
        )


def get_user(user_id: uuid.UUID) -> User | None:
    """Load an active account by id."""
    with get_engine().connect() as conn:
        row = conn.execute(
            text(
                "SELECT id, email, display_name, role, cloud_sync_enabled "
                "FROM ff.users WHERE id = :id AND deleted_at IS NULL"
            ),
            {"id": user_id},
        ).one_or_none()
    return User(*row) if row else None
