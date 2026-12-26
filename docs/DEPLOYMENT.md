# FocusFlow AI — Deployment

Status: v0.2 · 26 Dec 2026 · plan, not yet deployed

## Targets
| Part | Where | How |
|---|---|---|
| Android APK | GitHub Actions artifact → GitHub Release on tag | `flutter build apk --release` with `SMARTSPECTRA_API_KEY` from Actions secret and `--dart-define=API_BASE_URL=...` |
| API + Postgres | srv1857116, Docker Compose, behind existing Traefik (TLS) | `/opt/focusflow` ; `docker compose up -d --build` |
| Admin SPA | same host, static container | built in CI or on host |

## Secrets (never in git)
| Name | Where |
|---|---|
| `SMARTSPECTRA_API_KEY` | GitHub Actions secret (demo key, lowest limits) |
| `OPENROUTER_API_KEY` | `/opt/focusflow/.env` on server; OpenRouter credit cap set |
| `JWT_SECRET`, `POSTGRES_PASSWORD` | `/opt/focusflow/.env` |

## Health and uptime
`GET /healthz` monitored by an external uptime check through judging (until 14 Jan 2027).

## After judging
Rotate Presage and OpenRouter keys; lower caps; decide keep or shut down within a week (H-END-1/2).
