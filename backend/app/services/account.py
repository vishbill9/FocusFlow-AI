"""Profile, consents, export and deletion for the signed-in user."""

import uuid
from datetime import timedelta
from typing import Any

from sqlalchemy import text

from app.db import get_engine
from app.schemas import ConsentIn, MePatch
from app.services import sessions

DELETE_GRACE = timedelta(days=7)


def update_profile(user_id: uuid.UUID, patch: MePatch) -> None:
    """Change display name and/or the cloud-sync switch."""
    with get_engine().begin() as conn:
        conn.execute(
            text(
                "UPDATE ff.users SET "
                "display_name = coalesce(:n, display_name), "
                "cloud_sync_enabled = coalesce(:s, cloud_sync_enabled) "
                "WHERE id = :id"
            ),
            {"n": patch.display_name, "s": patch.cloud_sync_enabled, "id": user_id},
        )


def add_consent(user_id: uuid.UUID, consent: ConsentIn) -> dict[str, Any]:
    """Append a consent choice (history is kept; latest wins)."""
    with get_engine().begin() as conn:
        row = conn.execute(
            text(
                "INSERT INTO ff.consents (id, user_id, kind, version, granted) "
                "VALUES (:id, :u, :k, :v, :g) RETURNING kind, version, granted, created_at"
            ),
            {
                "id": uuid.uuid4(),
                "u": user_id,
                "k": consent.kind,
                "v": consent.version,
                "g": consent.granted,
            },
        ).one()
    return dict(row._mapping)


def latest_consents(user_id: uuid.UUID) -> list[dict[str, Any]]:
    """Latest choice per consent kind."""
    with get_engine().connect() as conn:
        rows = conn.execute(
            text(
                "SELECT DISTINCT ON (kind) kind, version, granted, created_at "
                "FROM ff.consents WHERE user_id = :u ORDER BY kind, created_at DESC"
            ),
            {"u": user_id},
        )
        return [dict(r._mapping) for r in rows]


def export(user_id: uuid.UUID) -> dict[str, Any]:
    """Everything the server holds for this user (no password hash, no token hashes)."""
    with get_engine().connect() as conn:
        user = conn.execute(
            text(
                "SELECT id, email, display_name, role, cloud_sync_enabled, created_at "
                "FROM ff.users WHERE id = :u"
            ),
            {"u": user_id},
        ).one()
        consents = conn.execute(
            text(
                "SELECT kind, version, granted, created_at FROM ff.consents "
                "WHERE user_id = :u ORDER BY created_at"
            ),
            {"u": user_id},
        )
        ai = conn.execute(
            text(
                "SELECT kind, body_json, created_at FROM ff.ai_outputs "
                "WHERE user_id = :u ORDER BY created_at"
            ),
            {"u": user_id},
        )
        return {
            "user": dict(user._mapping),
            "consents": [dict(r._mapping) for r in consents],
            "sessions": sessions.list_recent(user_id, limit=10_000, before=None),
            "ai_outputs": [dict(r._mapping) for r in ai],
        }


class DemoAccount(Exception):
    """The shared synthetic judge account can't be deleted through the API."""


def request_deletion(user_id: uuid.UUID) -> None:
    """Soft-delete now (sign-in stops, tokens revoked); purge() removes the rows later."""
    with get_engine().begin() as conn:
        synthetic = conn.execute(
            text("SELECT is_synthetic FROM ff.users WHERE id = :u"), {"u": user_id}
        ).scalar_one_or_none()
        if synthetic:
            raise DemoAccount
        conn.execute(
            text("UPDATE ff.users SET deleted_at = now() WHERE id = :u AND deleted_at IS NULL"),
            {"u": user_id},
        )
        conn.execute(
            text(
                "UPDATE ff.refresh_tokens SET revoked_at = now() "
                "WHERE user_id = :u AND revoked_at IS NULL"
            ),
            {"u": user_id},
        )


def purge(grace: timedelta = DELETE_GRACE) -> int:
    """Hard-delete accounts soft-deleted longer ago than `grace`; cascades remove their data."""
    with get_engine().begin() as conn:
        result = conn.execute(
            text("DELETE FROM ff.users WHERE deleted_at < now() - :g"), {"g": grace}
        )
    return result.rowcount
