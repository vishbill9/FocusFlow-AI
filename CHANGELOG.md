# Changelog

## 2026-12-27 — T13–T15: video, DEV post draft, submission release
- Demo video (1:52, 1080p) made from slides with an ElevenLabs voice-over; no phone screen recording (Vishal: "submit without my video"), so live signals are shown in the app itself, not in the video.
- DEV post drafted as a Claude Doc for Vishal to publish.
- Android workflow: a `submission-*` tag builds the APK and attaches it to a permanent release named after the tag, with docs/RELEASE_NOTES.md.

## 2026-12-27 — T12: README for judges
- README rewritten: five-minute judge walkthrough, how SmartSpectra is used, Gen AI table (line shown in the app, model chain, data sent, safeguards, limits, kill switch, injection tests), Consent and Data Handling table (camera consent and processing, SDK telemetry, phone and server storage, sharing, retention, deletion, demo data), architecture, build, checks, known limits and waivers.
- Added scripts/check.sh (one command for all local checks). App: one-line AI explanation on the coach screen; summary label says it comes from session totals, never video.
- docs/TESTING.md corrected (no Vitest or gitleaks in CI) and latest results added.

## 2026-12-27 — T10–T11: admin API and dashboard (CI green: 52042197629, 52042197637, 52042197706; Playwright 7 passed, npm audit 0)
- Backend: `GET /api/v1/admin/overview`, `GET /api/v1/admin/ai-usage?days=`, `GET|PATCH /api/v1/admin/config` (kill switch, provider, models, time limit, caps; whitelisted fields, validated, 30 changes/h). Admin role only; other accounts get 404. `python -m app.seed admin EMAIL [--new-password]`. 114 tests, 100% coverage (24b6fdd, Backend CI green).
- Admin site (admin/): React 19 + TypeScript + Vite; sign-in (token in memory only), Overview, AI usage, AI settings with the kill switch; counts only, demo data apart. nginx image with CSP, HSTS, frame and referrer headers. CI: typecheck, `npm audit`, Playwright smoke (mocked API) and axe WCAG 2 A/AA checks on all four pages, image header check.
- Deploy: compose `admin` service with Traefik labels for `ff-admin.<suffix>`; setup.sh adds ADMIN_HOST to an older .env and waits for the admin site.

## 2026-12-27 — T9: synthetic judge account
- Added: backend/app/seed.py (`python -m app.seed judge [--new-password]`), deploy/judge.sh, tests/test_seed.py.
- Behaviour: creates judge@example.com (is_synthetic, cloud sync on, consents camera/cloud/AI on, SDK telemetry off) with a random password printed once, plus 7 made-up sessions (all `used_demo_mode: true`, stable ids so a re-run replaces them). `DELETE /api/v1/me` on this account → 403 `demo_account`; its daily AI cap is 5× the normal one because judges share it. The app shows a plain message for `demo_account`.
- Tests: 105 passed locally, 100% line and branch coverage; ruff, format, mypy clean.

## 2026-12-27 — Nemotron answers accepted
- diagnose-ai.sh (Vishal, on the server): Nemotron 3.5 Super answers in about 1-2 s, but the summary failed the exact-shape check and the coach reply was not JSON, so every call fell back to gemma4:31b.
- Changed: answers are now read leniently but safely: first JSON object in the text (code fences or prose around it ignored), one wrapper key unwrapped, unknown keys dropped, lists cut to 3, a plain-text coach reply accepted. Every kept string still passes the length, medical-term, link, markup and canary checks. Prompts now spell out the JSON shape.
- Tests: 99 passed locally, 100% line and branch coverage; ruff, format and mypy clean; Backend run 52018318741 green.
- Live (Vishal's smoke.sh on f91b50e): summary and coach both answered by nemotron-3.5-super, fallback_used False, test user removed.

## 2026-12-26 — T8: app wired to the FocusFlow API (CI green)
- Added: lib/core/api/{api_client,token_store,session_aggregate}.dart, lib/features/auth/{auth_controller,sign_in_screen,account_section}.dart, lib/features/ai_coach/data/focusflow_ai_service.dart, route `/sign-in`, Settings > Account (sign in, back up session totals, sign out, delete account); tests api_client_test.dart, session_aggregate_test.dart; dep flutter_secure_storage.
- Changed: AI summary and coach chat now call `/api/v1/ai/*` (no key in the APK); answers show "AI-made (model)" or "Made on your phone", with Regenerate; consents (ai_coach, camera_processing, cloud_sync) sent on sign-in and toggle; session totals uploaded after a session only when cloud sync is on; `API_BASE_URL` dart-define replaces `AI_PROXY_URL`; OpenRouter wording removed from consent, settings and coach screens.
- Removed: backend_proxy/ (Node OpenRouter proxy, replaced by backend/) and its CI job; test/ai_payload_builder_test.dart.
- Tests: Android run 52016219443 (branch) and 52017010541 (main): analyze 34 infos, 0 warnings; 23 Flutter tests passed; release APK 127.4 MB on pre-release apk-main. Backend run 52016221727 green. Not yet tested on a phone.
- Repo made public by Vishal (Dec 27, 03:40 IST) after private-repo Actions stopped over billing.
- Server: Nemotron 3.5 Super answers a tiny request (HTTP 200) but the live summary and coach calls fell back to gemma4:31b; deploy/diagnose-ai.sh added to find where.

## 2026-12-26 — T7 (part 2): live on srv1857116
- Vishal ran deploy/setup.sh: containers db, api, jobs healthy; `https://ff-api.srv1857116.hstgr.cloud/healthz` → `{"status":"ok","db":"ok","version":"c536036"}` (his output, and fetched again from outside).
- Added: deploy/smoke.sh (throwaway user → AI summary + coach reply → user deleted). Run locally against the API: sign-up 201, both AI calls 200 with the template fallback (no key here), test user removed.
- Open: Ollama key on the server and a live Nemotron answer via smoke.sh.

## 2026-12-26 — T7 (part 1): VPS deploy files
- Added: deploy/compose.yml (db, api with Traefik labels, daily purge `jobs`), deploy/compose.edge.yml, deploy/setup.sh (reads Traefik network, entry point and resolver from an app it already serves; writes `.env` with random secrets once; sets FF_RELEASE to the commit; waits for `https://ff-api.<suffix>/healthz`; prints the in-container health and the Traefik-restart hint if HTTPS fails), deploy/README.md; CI job "Deploy files check".
- Checked here: `sh -n setup.sh`; `docker compose config` with a sample .env resolves labels and the external Traefik network; prod settings parse `FF_CORS_ORIGINS` and empty keys.
- Not done: running it on srv1857116 (Vishal's step), live `/healthz`, live Nemotron call.

## 2026-12-26 — T6: AI coach on Ollama Cloud (CI green)
- Vishal chose Ollama Cloud with "latest NVIDIA Nemotron": primary `nemotron-3.5-super` (Ollama library, newest Nemotron listed 26 Dec), fallback `gemma4:31b` (named in Ollama's cloud docs). OpenRouter kept as a switchable provider.
- Added: backend/app/ai/{provider,prompts,service,templates}.py, app/routes/ai.py, migration 0002 (provider, monthly_request_cap, model defaults), tests/test_ai.py; dep httpx.
- Behaviour: `POST /api/v1/ai/session-summary`, `POST /api/v1/ai/coach-chat`; consent `ai_coach` required; kill switch 503; per-user daily, per-IP daily and monthly caps 429; empty or reasoning-only answers, bad JSON, leaked prompt, medical terms, links or markup → next model, then template; usage rows hold model, tokens and latency only.
- Tests: Backend run 51984429272 — 88 passed, 100% line and branch coverage (includes 6 prompt-injection/unsafe-output cases and an empty-answer case); ruff, mypy --strict, pip-audit clean; Docker smoke test ok.
- Not verified: a live call to Ollama Cloud (needs Vishal's key on the server, T7). Model names should be confirmed with `GET https://ollama.com/api/tags` then.

## 2026-12-26 — T5: sessions, consents, account (CI green)
- Added: backend/app/schemas.py, app/services/sessions.py, app/services/account.py, app/routes/sessions.py, app/jobs.py (`python -m app.jobs purge`), tests/helpers.py, tests/test_sessions.py, tests/test_account.py. Changed: app/routes/me.py, app/main.py.
- Behaviour: `PUT /api/v1/sessions/{id}` stores per-session aggregates only, needs `cloud_sync_enabled` (else 409 `sync_disabled`), 120 writes/h per user; other users' sessions return 404 on every route; delete works with sync off. Consents are append-only, `GET /api/v1/me/consents` returns the latest per kind. `GET /api/v1/me/export` returns profile, consents, sessions and AI outputs (no hashes). `DELETE /api/v1/me` → 202, sign-in stops at once, rows purged after 7 days by the job.
- Tests: Backend run 51982794071 — 56 passed, 100% line and branch coverage; ruff, mypy --strict, pip-audit clean; Docker smoke test ok.
- Open: schedule the purge job on the server (T7).

## 2026-12-26 — Focus session lengths
- Changed: lib/core/constants/app_constants.dart (`focusDurationPresetsMin = [2, 5, 15, 25, 45]`), focus_setup_screen.dart and settings_screen.dart use it; Custom (1–180 min) kept.
- Added: test/focus_presets_test.dart.
- Tests: Android CI run 51980987463 — 15 Flutter tests passed; APK 124.3 MB on pre-release `apk-main`.

## 2026-12-26 — T4: sign-in (CI green)
- Added: backend/app/security.py (Argon2id, HS256 access JWT, refresh-token hashing), app/ratelimit.py (Postgres fixed window), app/services/auth.py, app/deps.py, app/routes/auth.py, app/routes/me.py, tests/test_auth.py; deps argon2-cffi, pyjwt, email-validator.
- Behaviour: register 201 / 409 email_taken; login 401 invalid_credentials for wrong password and unknown email alike; refresh rotates, reuse of a used token revokes all of that user's tokens; logout 204; `GET /api/v1/me` needs a valid access token. `FF_JWT_SECRET` (32+ chars) required when `FF_ENV=prod`.
- Tests: Backend run 51980944343 — 35 passed, 100% line and branch coverage; ruff, mypy --strict, pip-audit clean; Docker smoke test ok.

## 2026-12-26 — T3: FastAPI backend skeleton (CI green)
- Added: backend/ (FastAPI app factory, settings from `FF_*` env, JSON logs with request id, security headers, JSON error envelope without stack traces, `GET /healthz` with database check), Alembic migration 0001 (all `ff` tables and `v_daily_usage` from docs/DATABASE_SCHEMA.md), Dockerfile (Python 3.12, non-root, `uv.lock`), docker-compose.yml (api + postgres:16), backend/.env.example, .github/workflows/backend.yml.
- Changed: Android workflow skips backend-only and docs-only pushes.
- Tests: Backend run 51971518507 — ruff and ruff format clean; mypy --strict clean (9 files); pytest 13 passed with 100% line and branch coverage against Postgres 16; pip-audit "No known vulnerabilities found"; Docker Compose smoke test `/healthz` → `{"status":"ok","db":"ok"}` with `X-Request-ID`.
- Not done yet: deploy to srv1857116 (T7), auth (T4).

## 2026-12-26 — T1: Android build fixed (CI green)
- Changed: android/settings.gradle.kts (AGP 9.3.1, Kotlin 2.4.20), android/gradle/wrapper/gradle-wrapper.properties (Gradle 9.5.0), android/gradle.properties (Flutter template flags, SDK 3.5.0), android/app/build.gradle.kts (compileSdk 36.1, targetSdk 36, androidx versions from the SDK POM, Kotlin compilerOptions), SmartSpectraBridge.kt (LiveData via asFlow().filterNotNull(), real ValidationCode names + SDK hint, error code names, telemetry off by default), SmartSpectraMetricsMapper.kt (correct `proto.MetricsProto.Metrics` import, hints for all 16 validation codes), .github/workflows/build_android.yml (APK to rolling pre-release; artifact quota on the account is full).
- Added: LICENSE (MIT; Presage SDK excluded).
- Tests: CI run 51967515315 on fix/android-build — proxy tests pass; `flutter analyze` 32 non-fatal infos; `flutter test` 13 passed; `flutter build apk --release` built app-release.apk (159.6 MB); published to pre-release `apk-fix-android-build`.
- Not verified yet: the app on a real phone (T2). Whether the build had a Presage key depends on the `SMARTSPECTRA_API_KEY` Actions secret, which this session cannot read.

## 2026-12-26 — Architecture and plan (docs only)
- Added: docs/PRD.md, docs/DATABASE_SCHEMA.md, docs/API_SPECIFICATION.md, docs/DEVELOPMENT_ROADMAP.md, docs/TESTING.md, docs/DEPLOYMENT.md, CHANGELOG.md.
- Replaced: docs/ARCHITECTURE.md (now covers FastAPI, PostgreSQL, admin, Docker).
- Updated: docs/SMARTSPECTRA_INTEGRATION.md with checks against the published SDK 3.5.0 AAR.
- Verified: SDK class signatures with `javap` on `com.presagetech:smartspectra:3.5.0` from Maven Central; latest CI run 51822065601 fails at Gradle version (8.10.2 < 9.3.1); Dart analyze and unit tests pass in that run.
- No code changed.

## 2026-12-25 — Initial Flutter app (pre-existing)
- Flutter app, Kotlin bridge, Node OpenRouter proxy, unit tests. APK build failing in CI.
