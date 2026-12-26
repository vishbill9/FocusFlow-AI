"""Alembic environment: database URL comes from app settings, never from alembic.ini."""

from alembic import context
from sqlalchemy import create_engine

from app.config import get_settings


def run_migrations_online() -> None:
    """Run migrations against FF_DATABASE_URL."""
    engine = create_engine(get_settings().database_url)
    with engine.connect() as connection:
        context.configure(connection=connection, version_table_schema="public")
        with context.begin_transaction():
            context.run_migrations()


run_migrations_online()
