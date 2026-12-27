# FocusFlow AI — Deployment

Status: v0.4 · 26 Dec 2026 · VPS deploy files ready (deploy/); not yet run on srv1857116

**VPS steps:** see [deploy/README.md](../deploy/README.md). Host: `ff-api.<suffix>` behind the existing Traefik; containers `db`, `api`, `jobs` (daily purge).

## Run the backend locally
```bash
cp backend/.env.example .env      # then set POSTGRES_PASSWORD and the same value inside FF_DATABASE_URL
docker compose up -d --build --wait
curl -s http://127.0.0.1:8000/healthz
```
Migrations run on container start (`alembic upgrade head`).

## Backend checks
```bash
cd backend && uv sync --frozen
uv run ruff check . && uv run ruff format --check . && uv run mypy && uv run pytest
```
Tests need a Postgres reachable at `FF_DATABASE_URL` (default `focusflow_test` on localhost).

## Targets
| Part | Where | How |
|---|---|---|
| Android APK | GitHub Actions artifact → GitHub Release on tag | `flutter build apk --release` with `SMARTSPECTRA_API_KEY` from Actions secret and `--dart-define=API_BASE_URL=...` |
| API + Postgres | srv1857116, Docker Compose, behind existing Traefik (TLS) | `/opt/focusflow`; `sh app/deploy/setup.sh` |
| Admin SPA | same host, static container | built in CI or on host |

## Secrets (never in git)
| Name | Where |
|---|---|
| `SMARTSPECTRA_API_KEY` | GitHub Actions secret (demo key, lowest limits) |
| `FF_OLLAMA_API_KEY` | `/opt/focusflow/.env` on server (from ollama.com/settings/keys) |
| `FF_OPENROUTER_API_KEY` | optional, only if the provider is switched to OpenRouter |
| `JWT_SECRET`, `POSTGRES_PASSWORD` | `/opt/focusflow/.env` |

## Judge account

On the server, from `/opt/focusflow`: `sh app/deploy/judge.sh` creates `judge@example.com` with 7 made-up sessions and prints its password once (`--new-password` sets a new one). The account is marked synthetic, can't be deleted through the API, and has 5× the daily AI allowance. Put the email and password in the DEV post's test credentials only.

## Admin dashboard

`setup.sh` also builds the admin site (`admin/`, React + TypeScript, served by nginx with a strict CSP) at `https://ff-admin.<server suffix>`. Create your admin login once, from `/opt/focusflow`:

`docker compose exec -T api python -m app.seed admin you@example.com`

It prints a password once (`--new-password` sets a new one). The dashboard shows counts only (no names, emails, readings or AI text) and has the AI kill switch, model names and AI limits.

## Health and uptime
`GET /healthz` monitored by an external uptime check through judging (until 14 Jan 2027).

## After judging
Rotate the Presage and Ollama keys; lower caps; decide keep or shut down within a week (H-END-1/2).
