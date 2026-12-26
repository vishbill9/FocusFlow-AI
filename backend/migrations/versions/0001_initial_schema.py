"""Initial schema, as in docs/DATABASE_SCHEMA.md.

Revision ID: 0001
Revises:
"""

from alembic import op

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None

UPGRADE = """
CREATE EXTENSION IF NOT EXISTS citext;
CREATE SCHEMA IF NOT EXISTS ff;

CREATE TABLE ff.users (
  id uuid PRIMARY KEY,
  email citext UNIQUE NOT NULL,
  password_hash text NOT NULL,
  display_name text NOT NULL CHECK (char_length(display_name) BETWEEN 1 AND 60),
  role text NOT NULL DEFAULT 'user' CHECK (role IN ('user','admin')),
  is_synthetic boolean NOT NULL DEFAULT false,
  cloud_sync_enabled boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  deleted_at timestamptz
);

CREATE TABLE ff.refresh_tokens (
  id uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES ff.users(id) ON DELETE CASCADE,
  token_hash text UNIQUE NOT NULL,
  expires_at timestamptz NOT NULL,
  revoked_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX refresh_tokens_user_idx ON ff.refresh_tokens(user_id);

CREATE TABLE ff.consents (
  id uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES ff.users(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('camera_processing','cloud_sync','ai_coach','sdk_telemetry')),
  version text NOT NULL,
  granted boolean NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX consents_user_kind_idx ON ff.consents(user_id, kind, created_at DESC);

CREATE TABLE ff.focus_sessions (
  id uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES ff.users(id) ON DELETE CASCADE,
  started_at timestamptz NOT NULL,
  ended_at timestamptz NOT NULL,
  target_min smallint NOT NULL CHECK (target_min BETWEEN 1 AND 180),
  focus_sec integer NOT NULL CHECK (focus_sec >= 0),
  breaks_taken smallint NOT NULL DEFAULT 0 CHECK (breaks_taken >= 0),
  cues_shown smallint NOT NULL DEFAULT 0 CHECK (cues_shown >= 0),
  cues_accepted smallint NOT NULL DEFAULT 0 CHECK (cues_accepted >= 0),
  valid_readings integer NOT NULL DEFAULT 0 CHECK (valid_readings >= 0),
  pulse_mean real, pulse_min real, pulse_max real,
  breath_mean real, breath_min real, breath_max real,
  hrv_rmssd_mean real,
  blink_per_min real,
  used_demo_mode boolean NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (ended_at >= started_at),
  CHECK (pulse_mean IS NULL OR pulse_mean BETWEEN 30 AND 220),
  CHECK (breath_mean IS NULL OR breath_mean BETWEEN 4 AND 60)
);
CREATE INDEX focus_sessions_user_started_idx ON ff.focus_sessions(user_id, started_at DESC);

CREATE TABLE ff.ai_requests (
  id uuid PRIMARY KEY,
  user_id uuid REFERENCES ff.users(id) ON DELETE SET NULL,
  kind text NOT NULL CHECK (kind IN ('session_summary','coach_chat')),
  model text NOT NULL,
  ok boolean NOT NULL,
  fallback_used boolean NOT NULL DEFAULT false,
  input_tokens integer NOT NULL DEFAULT 0,
  output_tokens integer NOT NULL DEFAULT 0,
  latency_ms integer NOT NULL DEFAULT 0,
  cost_usd numeric(10,6) NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ai_requests_user_created_idx ON ff.ai_requests(user_id, created_at);
CREATE INDEX ai_requests_created_idx ON ff.ai_requests(created_at);

CREATE TABLE ff.ai_outputs (
  id uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES ff.users(id) ON DELETE CASCADE,
  session_id uuid REFERENCES ff.focus_sessions(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('session_summary','coach_chat')),
  body_json jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE ff.app_config (
  id smallint PRIMARY KEY CHECK (id = 1),
  ai_enabled boolean NOT NULL DEFAULT true,
  primary_model text NOT NULL,
  fallback_model text NOT NULL,
  ai_timeout_ms integer NOT NULL DEFAULT 20000,
  per_user_daily_ai integer NOT NULL DEFAULT 20,
  per_ip_daily_ai integer NOT NULL DEFAULT 60,
  monthly_budget_usd numeric(10,2) NOT NULL DEFAULT 5,
  max_input_chars integer NOT NULL DEFAULT 4000,
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid REFERENCES ff.users(id) ON DELETE SET NULL
);
INSERT INTO ff.app_config (id, primary_model, fallback_model)
VALUES (1, 'set-in-admin/primary', 'set-in-admin/fallback');

CREATE TABLE ff.rate_limits (
  key text PRIMARY KEY,
  window_start timestamptz NOT NULL,
  count integer NOT NULL
);

CREATE VIEW ff.v_daily_usage AS
SELECT d::date AS date,
       u.is_synthetic,
       count(DISTINCT s.user_id) AS active_users,
       count(s.id) AS sessions,
       coalesce(sum(s.focus_sec), 0) / 60 AS focus_min
FROM generate_series(current_date - 29, current_date, interval '1 day') AS d
LEFT JOIN ff.focus_sessions s ON s.started_at::date = d::date AND NOT s.used_demo_mode
LEFT JOIN ff.users u ON u.id = s.user_id
GROUP BY 1, 2;
"""

DOWNGRADE = "DROP SCHEMA ff CASCADE;"


def upgrade() -> None:
    """Create the ff schema."""
    op.execute(UPGRADE)


def downgrade() -> None:
    """Drop the ff schema."""
    op.execute(DOWNGRADE)
