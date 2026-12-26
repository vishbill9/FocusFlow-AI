import uuid

import pytest
from alembic import command
from alembic.config import Config
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError

from app.db import get_engine

TABLES = {
    "users",
    "refresh_tokens",
    "consents",
    "focus_sessions",
    "ai_requests",
    "ai_outputs",
    "app_config",
    "rate_limits",
}


def _tables() -> set[str]:
    with get_engine().connect() as conn:
        rows = conn.execute(
            text(
                "select table_name from information_schema.tables "
                "where table_schema = 'ff' and table_type = 'BASE TABLE'"
            )
        )
        return {r[0] for r in rows}


def test_head_has_all_tables(migrated: None) -> None:
    assert _tables() == TABLES


def test_downgrade_and_upgrade_roundtrip(migrated: None, alembic_cfg: Config) -> None:
    command.downgrade(alembic_cfg, "base")
    assert _tables() == set()
    command.upgrade(alembic_cfg, "head")
    assert _tables() == TABLES


def test_session_checks_reject_bad_pulse(migrated: None) -> None:
    uid = uuid.uuid4()
    with get_engine().begin() as conn:
        conn.execute(
            text(
                "insert into ff.users (id, email, password_hash, display_name) "
                "values (:id, :e, 'x', 'T')"
            ),
            {"id": uid, "e": f"{uid}@example.com"},
        )
    with pytest.raises(IntegrityError), get_engine().begin() as conn:
        conn.execute(
            text(
                "insert into ff.focus_sessions (id, user_id, started_at, ended_at, "
                "target_min, focus_sec, used_demo_mode, pulse_mean) values "
                "(:id, :u, now(), now(), 25, 0, false, 500)"
            ),
            {"id": uuid.uuid4(), "u": uid},
        )
