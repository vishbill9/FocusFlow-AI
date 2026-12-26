"""AI provider setting and Ollama Cloud model defaults.

Revision ID: 0002
Revises: 0001
"""

from alembic import op

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade() -> None:
    """Add provider + monthly request cap; set Nemotron primary and Gemma fallback."""
    op.execute(
        """
        ALTER TABLE ff.app_config
          ADD COLUMN provider text NOT NULL DEFAULT 'ollama_cloud'
            CHECK (provider IN ('ollama_cloud', 'openrouter')),
          ADD COLUMN monthly_request_cap integer NOT NULL DEFAULT 3000;
        UPDATE ff.app_config
           SET primary_model = 'nemotron-3.5-super', fallback_model = 'gemma4:31b'
         WHERE id = 1;
        """
    )


def downgrade() -> None:
    """Remove the columns added above."""
    op.execute("ALTER TABLE ff.app_config DROP COLUMN provider, DROP COLUMN monthly_request_cap;")
