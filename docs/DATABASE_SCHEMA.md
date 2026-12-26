# FocusFlow AI — Database Schema

Status: v0.2 · 26 Dec 2026. Two stores: **SQLite on the phone** (already built) and **PostgreSQL on the server** (new).

## 1. PostgreSQL (server, schema `ff`)
Migrations: Alembic. All ids UUID v4. All times `timestamptz` UTC.

### users
| column | type | notes |
|---|---|---|
| id | uuid PK | |
| email | citext UNIQUE NOT NULL | |
| password_hash | text NOT NULL | Argon2id |
| display_name | text NOT NULL | max 60 |
| role | text NOT NULL DEFAULT 'user' | CHECK in ('user','admin') |
| is_synthetic | boolean NOT NULL DEFAULT false | judge / demo accounts |
| cloud_sync_enabled | boolean NOT NULL DEFAULT false | opt-in |
| created_at, deleted_at | timestamptz | soft delete → hard delete job after 7 days |

### refresh_tokens
id uuid PK · user_id → users ON DELETE CASCADE · token_hash text UNIQUE (SHA-256) · expires_at · revoked_at · created_at

### consents
id · user_id → users CASCADE · kind text CHECK in ('camera_processing','cloud_sync','ai_coach','sdk_telemetry') · version text · granted boolean · created_at. Append-only; latest row per (user, kind) wins.

### focus_sessions (aggregates only, never per-reading vitals)
| column | type | notes |
|---|---|---|
| id | uuid PK | client-generated, idempotent upsert |
| user_id | uuid → users CASCADE | owner scope |
| started_at, ended_at | timestamptz | |
| target_min | smallint | 1–180 |
| focus_sec | integer | |
| breaks_taken | smallint | |
| cues_shown, cues_accepted | smallint | adaptive engine |
| valid_readings | integer | readings that passed quality gate |
| pulse_mean, pulse_min, pulse_max | real NULL | bpm, null if no valid readings |
| breath_mean, breath_min, breath_max | real NULL | breaths/min |
| hrv_rmssd_mean | real NULL | ms, only when SDK marked stable |
| blink_per_min | real NULL | Should-level |
| used_demo_mode | boolean NOT NULL | demo data never mixed into stats |
| created_at | timestamptz | |
Index: (user_id, started_at desc).

### ai_requests (usage + cost, never prompt or completion text)
id · user_id → users SET NULL · kind ('session_summary','coach_chat') · model text · ok boolean · fallback_used boolean · input_tokens int · output_tokens int · latency_ms int · cost_usd numeric(10,6) · created_at. Index (user_id, created_at), (created_at).

### ai_outputs
id · user_id → users CASCADE · session_id → focus_sessions CASCADE NULL · kind · body_json jsonb (validated schema) · created_at. Owner-scoped. Deleted with the account.

### app_config (single row, admin-editable)
id smallint PK = 1 · ai_enabled boolean (kill switch, H-REL-6) · primary_model text · fallback_model text · ai_timeout_ms int · per_user_daily_ai int · per_ip_daily_ai int · monthly_budget_usd numeric · max_input_chars int · updated_at · updated_by uuid.

### rate_limits
key text PK (e.g. `login:ip:1.2.3.4`) · window_start timestamptz · count int. Lets app instances stay stateless (H-REL-4).

### Admin views
`v_daily_usage` (date, active_users, sessions, focus_min, ai_calls, ai_cost) — synthetic and real split, no per-user vitals.

## 2. SQLite (phone, existing `lib/core/database/app_database.dart`)
`user_profiles`, `focus_sessions`, `biometric_readings` (per reading: pulse, breathing_rate, hrv_rmssd, hrv_sdnn, signal_quality, confidence, is_stable, is_demo), `ai_insights`, `consent_records`, `coach_messages`.
Changes planned: add `server_synced_at` to `focus_sessions`; add `blink_count`; keep `biometric_readings` local only.

## 3. Retention and deletion
- Phone: "Delete my data" wipes all SQLite tables.
- Server: `DELETE /api/v1/me` soft-deletes and revokes tokens; a job hard-deletes after 7 days. Synthetic demo data reset nightly (H-REL-5).
