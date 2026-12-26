"""/api/v1/sessions: per-session aggregates, owner-scoped (other users get 404)."""

import uuid
from datetime import datetime
from typing import Annotated

from fastapi import APIRouter, HTTPException, Query, Response

from app import ratelimit
from app.deps import CurrentUser
from app.schemas import SessionAggregate, SessionList, SessionOut
from app.services import sessions

router = APIRouter(prefix="/api/v1/sessions", tags=["sessions"])


@router.put("/{session_id}", response_model=SessionOut)
def put_session(
    session_id: uuid.UUID, body: SessionAggregate, user: CurrentUser, response: Response
) -> SessionOut:
    """Create or replace a session (idempotent). Needs cloud sync switched on."""
    if not user.cloud_sync_enabled:
        raise HTTPException(409, "sync_disabled")
    ratelimit.hit(f"sessions:user:{user.id}", limit=120, window_sec=3600)
    created = sessions.upsert(user.id, session_id, body)
    if created is None:
        raise HTTPException(404, "not_found")
    response.status_code = 201 if created else 200
    return _one(user.id, session_id)


@router.get("", response_model=SessionList)
def list_sessions(
    user: CurrentUser,
    limit: Annotated[int, Query(ge=1, le=100)] = 20,
    before: datetime | None = None,
) -> SessionList:
    """Newest first."""
    items = sessions.list_recent(user.id, limit, before)
    return SessionList(items=[SessionOut.model_validate(i) for i in items])


@router.get("/{session_id}", response_model=SessionOut)
def get_session(session_id: uuid.UUID, user: CurrentUser) -> SessionOut:
    """One session."""
    return _one(user.id, session_id)


@router.delete("/{session_id}", status_code=204, response_class=Response)
def delete_session(session_id: uuid.UUID, user: CurrentUser) -> Response:
    """Delete one session (works with sync off, so people can always remove data)."""
    if not sessions.delete(user.id, session_id):
        raise HTTPException(404, "not_found")
    return Response(status_code=204)


def _one(user_id: uuid.UUID, session_id: uuid.UUID) -> SessionOut:
    row = sessions.get(user_id, session_id)
    if row is None:
        raise HTTPException(404, "not_found")
    return SessionOut.model_validate(row)
