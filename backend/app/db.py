"""Database engine. SQLAlchemy Core with parameterised queries only (H-SEC-3)."""

from functools import lru_cache

from sqlalchemy import Engine, create_engine, text

from app.config import get_settings


@lru_cache(maxsize=1)
def get_engine() -> Engine:
    """Return the shared engine (pooled, pre-ping, 5 s connect timeout)."""
    return create_engine(
        get_settings().database_url,
        pool_pre_ping=True,
        pool_size=5,
        max_overflow=5,
        connect_args={"connect_timeout": 5},
    )


def ping() -> bool:
    """Return True if the database answers a trivial query."""
    try:
        with get_engine().connect() as conn:
            conn.execute(text("select 1"))
    except Exception:
        return False
    return True
