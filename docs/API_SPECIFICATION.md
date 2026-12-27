# FocusFlow AI — API Specification

Status: v0.2 · 26 Dec 2026 · Base: `https://<api-host>/api/v1` · JSON only · OpenAPI served at `/api/v1/openapi.json` (docs UI off in prod).

## Conventions
- Auth: `Authorization: Bearer <access JWT>` (15 min). Refresh via `/auth/refresh`.
- Errors: `{"error": {"code": "string", "message": "string", "request_id": "string"}}`. No stack traces.
- Validation: Pydantic strict models, unknown fields rejected (422).
- Owner scope: another user's id → 404.
- Rate limits → 429 with `Retry-After`.
- Every response carries `X-Request-ID`.

## Health
| Method | Path | Auth | Response |
|---|---|---|---|
| GET | `/healthz` (root, not under /api/v1) | none | `{"status":"ok","db":"ok","version":"<sha>"}` |

## Auth
| Method | Path | Body | Response | Limits |
|---|---|---|---|---|
| POST | `/auth/register` | `{email, password(12–128), display_name(1–60)}` | 201 `{user, access_token, refresh_token, token_type}`; 409 `email_taken` | 5/h per IP |
| POST | `/auth/login` | `{email, password}` | 200 same; 401 `invalid_credentials` | 10/15 min per IP+email, 30/15 min per IP |
| POST | `/auth/refresh` | `{refresh_token}` | 200 `{access_token, refresh_token, token_type}` (old revoked; reusing a revoked token revokes all of the user's tokens) | 60/15 min per IP |
| POST | `/auth/logout` | `{refresh_token}` | 204 | |

## Me
| Method | Path | Body | Response |
|---|---|---|---|
| GET | `/me` | | `{id, email, display_name, role, cloud_sync_enabled}` |
| PATCH | `/me` | `{display_name?, cloud_sync_enabled?}` | updated user |
| POST | `/me/consents` | `{kind, version, granted}` | 201 consent |
| GET | `/me/consents` | | latest per kind |
| DELETE | `/me` | | 202 (account + server data deleted within 7 days); 403 `demo_account` for the shared judge account |
| GET | `/me/export` | | all server-side data for this user as JSON |

## Sessions (aggregates only)
| Method | Path | Body / Query | Response |
|---|---|---|---|
| PUT | `/sessions/{id}` | `SessionAggregate` (see below), idempotent | 200/201 |
| GET | `/sessions?limit=20&before=<iso>` | | `{items:[SessionAggregate]}` |
| GET | `/sessions/{id}` | | SessionAggregate |
| DELETE | `/sessions/{id}` | | 204 |
`PUT` requires `cloud_sync_enabled = true`, else 409 `sync_disabled`; 120 writes/h per user. `GET` and `DELETE` work with sync off. `PUT` returns 201 when created, 200 when replaced. Validation: `ended_at >= started_at`, `cues_accepted <= cues_shown`, `*_min <= *_mean <= *_max` (all three or none), timestamps must carry a timezone.

`SessionAggregate`: `{id, started_at, ended_at, target_min, focus_sec, breaks_taken, cues_shown, cues_accepted, valid_readings, pulse_mean?, pulse_min?, pulse_max?, breath_mean?, breath_min?, breath_max?, hrv_rmssd_mean?, blink_per_min?, used_demo_mode}`. Ranges enforced (pulse 30–220, breath 4–60).

## AI (Ollama Cloud behind the server; OpenRouter switchable)
| Method | Path | Body | Response |
|---|---|---|---|
| POST | `/ai/session-summary` | `{session: SessionAggregate, recent?: [SessionAggregate] (≤7)}` | `AiSummary` |
| POST | `/ai/coach-chat` | `{message (≤800 chars), context?: SessionAggregate}` | `{reply, ai_made: true, model, fallback_used}` |

`AiSummary` (validated before return): `{headline (≤90), observations: [string ≤140] (≤3), suggestions: [string ≤140] (≤3), ai_made: true, model, fallback_used, disclaimer: "Wellness guidance only, not medical advice."}`.
Failure → 200 with `{template: true, ...}` built from rules (H-AIX-4), or 503 `ai_disabled` when the kill switch is off.
Limits: per user 20/day, per IP 60/day (configurable), max input 4 KB, monthly budget cap.
Both routes need a valid access token and a granted `ai_coach` consent (else 403 `consent_required`). The old Node proxy paths are not kept: the app switches to these in T8.
Errors: 503 `ai_disabled` (kill switch), 429 `daily_ai_limit` / `monthly_ai_limit` / `rate_limited` (per-IP).
Models (in `ff.app_config`, changeable without redeploy): provider `ollama_cloud`, primary `nemotron-3.5-super`, fallback `gemma4:31b`. Ollama Cloud call: `POST https://ollama.com/api/chat`, `Authorization: Bearer $FF_OLLAMA_API_KEY`, `format` = the JSON schema, `stream: false`, `think: false`.

## Admin (role = admin)
| Method | Path | Response |
|---|---|---|
| GET | `/admin/overview?days=14` | `{daily:[{date, active_users, sessions, focus_min, ai_calls, ai_cost_usd}], totals}` (real and synthetic split) |
| GET | `/admin/ai-usage?days=14` | per model: calls, ok rate, fallback rate, p50/p95 latency, tokens, cost |
| GET | `/admin/config` | AppConfig |
| PATCH | `/admin/config` | partial AppConfig (kill switch, models, caps) → audit row |
| GET | `/admin/users?limit=50` | `{id, display_name, created_at, sessions, is_synthetic}` (no vitals, no email beyond masked) |
| POST | `/admin/demo/reset` | reseeds synthetic data |

## Flutter ↔ Kotlin channel contract (on device)
MethodChannel `AppConstants.smartSpectraMethodChannel`: `getCapabilities`, `initialize{useOAuth}`, `startMonitoring`, `stopMonitoring`, `pauseMonitoring`, `dispose`.
EventChannel `AppConstants.smartSpectraEventChannel` events: `{type:"metrics", pulse, pulseConfidence, pulseStable, breathingRate, breathingConfidence, breathingStable, hrvRmssd, hrvSdnn, hrvMeanNn, hrvBaevsky, hrvConfidence, hrvStable, timestamp}`, `{type:"processingStatus", status, timestamp}`, `{type:"validationStatus", code, message}`, `{type:"error", code, message, retryable}`.
