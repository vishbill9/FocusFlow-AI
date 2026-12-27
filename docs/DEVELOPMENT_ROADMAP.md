# FocusFlow AI — Development Roadmap

Status: v0.2 · 26 Dec 2026, 20:30 IST · Deadline **28 Dec, 1:29 PM IST** · Target submit **28 Dec, 10:00 AM IST** (3.5 h buffer)

Rule: one task at a time; a task is ✓ only when its check passed and the evidence is in CHANGELOG.md. 🔒 = needs Vishal.

## Current state (verified 26 Dec)
- Flutter app: 12 screens, adaptive engine, SQLite, consent screen, demo mode (off by default). `flutter analyze` and 5 unit-test files pass in CI.
- Android APK: builds in CI since 26 Dec (T1, run 51967515315). Not yet run on a phone.
- Backend: FastAPI skeleton with /healthz, full Postgres schema and Docker Compose; CI green (T3). Node proxy still serves AI until T6.
- Missing: FastAPI, Postgres, auth, admin dashboard, Docker deploy, LICENSE, Playwright, Consent text for DEV.

## Phase A — Device signal first (tonight, 26 Dec)
| # | Task | Done when | Owner |
|---|---|---|---|
| T1 ✓ | Fix Android build: Gradle wrapper 9.x + matching AGP, Kotlin 2.2.x, compileSdk 36, SDK 3.5.0, bridge uses `LiveData.asFlow()`/`observeForever`, telemetry off by default, LICENSE (MIT), `.env.example` | CI green; `app-release.apk` artifact built | Claude |
| T2 | Install APK on a real phone, grant camera, see live pulse + breathing | Screen recording / screenshot with live numbers and SDK status RUNNING | 🔒 Vishal (Android 9+ phone; Presage key added as GitHub secret `SMARTSPECTRA_API_KEY`) |

**Gate:** if T2 fails, stop other work and fix the bridge. Nothing else matters without live signals.

## Phase B — Backend foundation (night 26 Dec → morning 27 Dec), parallel to T2
| # | Task | Done when |
|---|---|---|
| T3 ✓ | `backend/` FastAPI skeleton: config, structured JSON logs + request id, `/healthz`, Postgres via SQLAlchemy + Alembic, Docker Compose (api, db), pytest + ruff + mypy strict | `docker compose up` → `/healthz` ok; pytest green in CI |
| T4 ✓ | Auth: register/login/refresh/logout, Argon2id, JWT, rate limits table | tests: happy path, wrong password, expired/revoked refresh, rate limit 429 |
| T5 ✓ | Sessions + consents + /me (owner scoped, sync opt-in) | tests incl. other-user 404 and sync-disabled 409 |
| T6 ✓ | AI routes (Ollama Cloud, Nemotron 3.5 Super; OpenRouter switchable): provider helper (timeout, 1 retry + jitter, fallback model, schema validation), caps, kill switch, template fallback, `ai_requests` logging without text | tests with mocked OpenRouter: success, timeout→fallback, bad JSON→template, kill switch 503, 5 prompt-injection cases |
| T7 | Deploy to srv1857116 behind Traefik (`ff-api.<host>`), uptime check on `/healthz` | public `/healthz` 200 over HTTPS |

## Phase C — Integration (27 Dec, daytime)
| # | Task | Done when |
|---|---|---|
| T8 ✓ | Flutter: sign-in/register screens, token storage (flutter_secure_storage), API client, opt-in sync toggle, AI calls switched to FastAPI | widget/unit tests; on device: sign in → session → summary card |
| T9 ✓ | Seed synthetic judge account + 7 days of synthetic sessions (`is_synthetic`), `deploy/judge.sh` | judge login works on live API |

## Phase D — Admin dashboard (27 Dec, evening)
| # | Task | Done when |
|---|---|---|
| T10 ✓ | `admin/` React + TS + Vite: login, Overview chart, AI usage table, Config page with kill switch | Vitest + Playwright smoke (login → overview → toggle kill switch) in CI; axe 0 violations |
| T11 | Deploy admin static site (`ff-admin.<host>`), CORS to that origin only | Playwright smoke passes against live URL |

**Cut line:** if T8 is not done by 27 Dec 6 PM IST, T10–T11 shrink to a single Overview page.

## Phase E — Submission (night 27 Dec → morning 28 Dec)
| # | Task | Done when | Owner |
|---|---|---|---|
| T12 ✓ | README for judges, ARCHITECTURE diagram, Gen AI table, AI-use disclosure, waivers, credits | checklist in rulebook ticked | Claude |
| T13 | Demo video (≤ ~3 min): consent → live signals → cue → breathing → AI summary → admin | video uploaded unlisted; no keys/emails on screen | 🔒 Vishal records on his phone |
| T14 | DEV post draft incl. **Consent and Data Handling** and category note | draft text ready | Claude drafts, 🔒 Vishal publishes |
| T15 | Repo public, tag `submission-v1`, release APK attached | tag on remote; private-window check of links | 🔒 Vishal flips repo public in GitHub Settings |

## Dependencies and open items
| Item | Needed for | Status |
|---|---|---|
| Android 9+ phone (arm64) | T2, T13 | 🔒 confirm |
| Presage API key as GitHub Actions secret (not in chat) | T1 build with key, T2 | 🔒 |
| Ollama Cloud key in server `.env` as `FF_OLLAMA_API_KEY`; confirm model names with `GET https://ollama.com/api/tags` | T7 | 🔒 |
| Hostnames on srv1857116 | T7, T11 | propose `ff-api.srv1857116.hstgr.cloud`, `ff-admin.srv1857116.hstgr.cloud` |
| Whether vitals are computed on-device | Consent text | check in T2 with airplane mode after start |
