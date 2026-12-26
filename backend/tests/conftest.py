"""Test setup: a real PostgreSQL from FF_DATABASE_URL, migrated to head."""

import os
from collections.abc import Iterator

import pytest
from alembic import command
from alembic.config import Config
from fastapi.testclient import TestClient

os.environ.setdefault("FF_ENV", "test")
os.environ.setdefault(
    "FF_DATABASE_URL", "postgresql+psycopg://focusflow:focusflow@localhost:5432/focusflow_test"
)


def _alembic() -> Config:
    here = os.path.dirname(os.path.dirname(__file__))
    cfg = Config(os.path.join(here, "alembic.ini"))
    cfg.set_main_option("script_location", os.path.join(here, "migrations"))
    return cfg


@pytest.fixture(scope="session")
def migrated() -> Iterator[None]:
    """Start from an empty ff schema and migrate to head once per run."""
    cfg = _alembic()
    command.downgrade(cfg, "base")
    command.upgrade(cfg, "head")
    yield


@pytest.fixture()
def client(migrated: None) -> Iterator[TestClient]:
    """App client; raise_server_exceptions off so 500 handling is tested as users see it."""
    from app.main import create_app  # noqa: PLC0415 - import after test env vars are set

    with TestClient(create_app(), raise_server_exceptions=False) as c:
        yield c


@pytest.fixture()
def alembic_cfg() -> Config:
    """Alembic config for migration tests."""
    return _alembic()
