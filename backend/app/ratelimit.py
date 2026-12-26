"""Fixed-window rate limits kept in Postgres so app instances stay stateless (H-SEC-5)."""

from fastapi import HTTPException, Request
from sqlalchemy import text

from app.db import get_engine

_UPSERT = text(
    """
    INSERT INTO ff.rate_limits AS r (key, window_start, count)
    VALUES (:key, now(), 1)
    ON CONFLICT (key) DO UPDATE SET
      count = CASE WHEN r.window_start < now() - make_interval(secs => :window)
                   THEN 1 ELSE r.count + 1 END,
      window_start = CASE WHEN r.window_start < now() - make_interval(secs => :window)
                          THEN now() ELSE r.window_start END
    RETURNING count
    """
)


def client_ip(request: Request) -> str:
    """Client address as seen after the trusted proxy (uvicorn --proxy-headers)."""
    return request.client.host if request.client else "unknown"


def hit(key: str, limit: int, window_sec: int) -> None:
    """Count one hit on `key`; raise 429 once `limit` is passed in the window."""
    with get_engine().begin() as conn:
        count = conn.execute(_UPSERT, {"key": key, "window": window_sec}).scalar_one()
    if count > limit:
        raise HTTPException(
            status_code=429, detail="rate_limited", headers={"Retry-After": str(window_sec)}
        )
