# FocusFlow AI — Testing

Status: v0.2 · 26 Dec 2026

| Layer | Tool | Scope | Gate |
|---|---|---|---|
| Flutter | `flutter analyze`, `flutter test` | adaptive engine, baseline, AI payload sanitiser, models, API client | CI on every push |
| Kotlin bridge | Gradle `assembleRelease` | compiles against the real SDK AAR | CI |
| Device | manual checklist (below) | live SDK signals | before T2 ✓ |
| Backend | pytest + httpx, coverage ≥ 80% lines / 60% branches on `app/` | auth, owner scope, sessions, AI helper (fake provider; Ollama Cloud and OpenRouter request shapes over a fake HTTP layer), caps, kill switch, injection cases | CI |
| Backend static | ruff, mypy --strict, pip-audit | | CI |
| Admin | tsc, npm audit, Playwright smoke + axe WCAG 2 A/AA (mocked API), image header check | sign-in errors, non-admin refused, overview → usage → kill switch; 4 pages for accessibility | CI |

## Device checklist (T2)
1. Fresh install; consent screen shows before camera.
2. Live Monitoring: status goes STARTING → RUNNING; validation hints appear when face leaves frame.
3. Pulse and breathing numbers appear (may take ~10–30 s); HRV may stay empty until stable.
4. Turn on airplane mode after RUNNING: note whether metrics continue (tells us if computation is on-device).
5. Leave the screen: SDK stops; return: restarts.
6. Revoke camera permission: timer still works.

## Results log
Recorded per task in CHANGELOG.md with command, result and commit.

Latest (27 Dec 2026): Flutter 23 tests passed, analyze 0 warnings; backend 114 tests, 100% line and branch coverage; admin Playwright 7 passed, axe 0 violations, npm audit 0 vulnerabilities. Live: smoke.sh on the server answered by nemotron-3.5-super. Not yet done: device checklist (T2) on a phone.
