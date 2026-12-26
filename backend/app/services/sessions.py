"""Focus-session aggregates, always scoped to their owner (H-SEC-4)."""

import uuid
from datetime import datetime
from typing import Any

from sqlalchemy import text

from app.db import get_engine
from app.schemas import SessionAggregate

FIELDS = list(SessionAggregate.model_fields)
_COLS = ", ".join(FIELDS)
_PARAMS = ", ".join(f":{f}" for f in FIELDS)
_UPDATES = ", ".join(f"{f} = EXCLUDED.{f}" for f in FIELDS)

# Column names come from the model above, never from user input.
_UPSERT = text(
    f"INSERT INTO ff.focus_sessions (id, user_id, {_COLS}) "  # noqa: S608
    f"VALUES (:id, :user_id, {_PARAMS}) "
    f"ON CONFLICT (id) DO UPDATE SET {_UPDATES} "
    "WHERE ff.focus_sessions.user_id = EXCLUDED.user_id "
    "RETURNING (xmax = 0) AS inserted"
)
_SELECT = f"SELECT id, created_at, {_COLS} FROM ff.focus_sessions "  # noqa: S608


def upsert(user_id: uuid.UUID, session_id: uuid.UUID, data: SessionAggregate) -> bool | None:
    """Insert or replace. Returns True if created, False if updated, None if owned by another."""
    with get_engine().begin() as conn:
        row = conn.execute(
            _UPSERT, {"id": session_id, "user_id": user_id, **data.model_dump()}
        ).one_or_none()
    return None if row is None else bool(row[0])


def get(user_id: uuid.UUID, session_id: uuid.UUID) -> dict[str, Any] | None:
    """One session of this user."""
    with get_engine().connect() as conn:
        row = conn.execute(
            text(_SELECT + "WHERE id = :id AND user_id = :u"), {"id": session_id, "u": user_id}
        ).one_or_none()
    return dict(row._mapping) if row else None


def list_recent(user_id: uuid.UUID, limit: int, before: datetime | None) -> list[dict[str, Any]]:
    """Newest sessions of this user, optionally before a time."""
    with get_engine().connect() as conn:
        rows = conn.execute(
            text(
                _SELECT + "WHERE user_id = :u AND (CAST(:before AS timestamptz) IS NULL "
                "OR started_at < :before) ORDER BY started_at DESC LIMIT :limit"
            ),
            {"u": user_id, "before": before, "limit": limit},
        )
        return [dict(r._mapping) for r in rows]


def delete(user_id: uuid.UUID, session_id: uuid.UUID) -> bool:
    """Delete one session of this user. False if not found."""
    with get_engine().begin() as conn:
        result = conn.execute(
            text("DELETE FROM ff.focus_sessions WHERE id = :id AND user_id = :u"),
            {"id": session_id, "u": user_id},
        )
    return result.rowcount == 1
