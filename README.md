# FocusFlow AI

> **Your body signals. Your workspace adapts.**

An Android focus timer that reads your pulse and breathing through the front camera with the **Presage SmartSpectra SDK**, notices sustained signs of strain during a session, and offers a short break or a breathing exercise. An optional AI coach summarises each session in plain words. Built for the **Presage SmartSpectra SDK Challenge, Round Two**.

> **Not a medical app.** FocusFlow AI gives general wellbeing and productivity tips. It does not diagnose, treat, or detect any medical or mental-health condition. Camera readings are wellness estimates, not medical measurements.

---

## For judges: try it in five minutes

| What | Where |
|---|---|
| Android app (APK, arm64) | [Latest build on the `apk-main` pre-release](https://github.com/vishbill9/FocusFlow-AI/releases/tag/apk-main) |
| Test account | `judge@example.com`; the password is in the DEV post's test credentials. It holds made-up data only and can't be deleted. |
| Live API health | <https://ff-api.srv1857116.hstgr.cloud/healthz> |
| Admin dashboard | <https://ff-admin.srv1857116.hstgr.cloud> (admin login only; shown in the demo video) |

1. Use a physical arm64 Android phone with Android 9 (API 28) or newer. Emulators can't produce camera vital signs. Uninstall any older FocusFlow build first, because CI builds are signed with a fresh debug key.
2. Install the APK, accept the camera consent and grant camera permission.
3. **Monitor** tab: face the camera in steady light. The status moves to *Valid Signal* and pulse and breathing appear; HRV appears once the SDK marks it stable.
4. **Focus** tab: start a 2-minute session with *Enable Biometric Adaptation* on.
5. **Settings > Account**: sign in with the test account. If you skipped the AI option during onboarding, turn on *AI Data-Sharing Consent* under Privacy & Data Controls.
6. Finish the session and open the summary. It is labelled *AI-made (model name)* and has *Regenerate*. Try the **AI Coach** tab too.

Everything except the AI coach works offline and without an account.

---

## How FocusFlow uses SmartSpectra

- **Native Android bridge:** there is no official Flutter SDK, so the app calls the official Android SDK (`com.presagetech:smartspectra:3.5.0`) from Kotlin through Flutter platform channels, and shows the SDK's CameraX preview in a native view.
- **Signals used:** pulse rate and breathing rate (`SmartSpectraConfig.cardioMetrics + breathingMetrics`), and HRV (RMSSD) only when the SDK marks it `stable`. Each reading carries the SDK's confidence; low-confidence or stale readings are ignored.
- **Guidance:** all 16 `ValidationCode` values (for example `FACE_TOO_FAR`, `TOO_DARK`) become plain hints on screen.
- **Privacy settings:** `imageOutputEnabled = false` (the app never receives camera frames) and `enableTelemetry = false` (the SDK's default is on).
- **Adaptive engine:** a personal baseline (median of your own valid readings), a sustained-deviation window that ignores single spikes, and a cooldown between cues. Every cue is optional.

Details, checked against the published AAR with `javap`: [docs/SMARTSPECTRA_INTEGRATION.md](docs/SMARTSPECTRA_INTEGRATION.md).

---

## Gen AI in this project

| Feature | Line shown beside it in the app | Model chain | What is sent | Safeguards |
|---|---|---|---|---|
| Session summary | "AI-made (model) from your session totals, never video. Wellness guidance only, not medical advice." | `nemotron-3.5-super` on Ollama Cloud, then `gemma4:31b`, then a rule-based summary made on the phone | Session totals: length, breaks, cue counts, average/min/max pulse and breathing, average HRV. Never video, frames or single readings. | Needs the *AI coach* consent; JSON-schema output, then length and safety checks (no medical terms, links or markup, leaked-prompt check); 20 s time limit, 1 retry, then the next model |
| Coach chat | "The coach is an AI model on the FocusFlow server. It sees your message and your last session's totals, never video." Each reply: "AI-made. Wellness guidance only, not medical advice." | Same chain; plain fallback text when no model answers | Your message (up to 800 characters) and your latest session's totals | Same checks; your text is passed as data inside `<data>` tags, never as instructions |

- Every AI answer is marked *AI-made* with its model name, and summaries can be regenerated. Answers made on the phone say so.
- **Limits:** 20 AI calls per account per day (100 for the shared judge account), 60 per network address per day and 3,000 per month in total. All can be changed at runtime in the admin dashboard.
- **Kill switch:** the admin dashboard turns AI off for everyone at once; the app then shows summaries made on the phone.
- **Prompt-injection tests** (`backend/tests/test_ai.py`): user text never reaches the system message, user text can't close the data block, a leaked system prompt is blocked, medical claims are blocked, links and markup are blocked, extra request fields are rejected.
- The AI key lives only on the server. The APK contains no AI key.

---

## Consent and data handling

| Topic | What happens |
|---|---|
| **Camera consent** | Asked during onboarding, before the camera starts, with a plain description of what is measured. Android's camera permission is asked separately and can be revoked in Settings. |
| **Camera processing** | The SmartSpectra SDK reads the camera inside the app. FocusFlow never saves, receives (`imageOutputEnabled = false`) or uploads camera frames or video. The SDK needs internet and a Presage API key to run. Presage's public docs don't say whether any computation happens on Presage's servers, so we don't claim fully on-device processing. |
| **SDK telemetry** | Turned off in code (`enableTelemetry = false`). |
| **Stored on the phone** | Session details, usable readings, consent choices and AI summaries, in a local SQLite database. *Settings > Delete All History* removes them. |
| **Stored on the server** | Only with an account. Session totals are uploaded only if you turn on *Back up session totals*. The server also keeps your consent choices, the AI summaries you asked for, and AI usage rows (model, tokens, time; no text). Coach chat messages and replies are not stored. Passwords are hashed with Argon2id. |
| **Shared with** | Ollama Cloud receives each AI request (session totals or your chat message) when you use the AI coach with consent on. Presage receives what its SDK needs to run. Nothing is sold or shared with anyone else. |
| **Retention and deletion** | *Settings > Account > Delete my account* stops sign-in at once and removes the account, sessions, consents and AI summaries from the server within 7 days. AI usage rows (model, tokens, time) stay, with the link to your account removed. `GET /api/v1/me/export` returns everything the server holds about you. |
| **Demo data** | The judge account and Demo Mode use made-up data only, labelled as demo, and kept out of the admin dashboard's counts. |

---

## Architecture

```
Flutter app (Android) ── Kotlin bridge ── SmartSpectra SDK 3.5.0 (camera, in the app)
      │  session totals, chat text (HTTPS, JWT)
      ▼
FastAPI backend ── PostgreSQL          Admin site (React + TS, nginx)
      │                                      │ HTTPS, admin role only
      └── Ollama Cloud (Nemotron 3.5 Super → Gemma 4 31B)
```

More: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [docs/API_SPECIFICATION.md](docs/API_SPECIFICATION.md), [docs/DATABASE_SCHEMA.md](docs/DATABASE_SCHEMA.md).

| Folder | What's in it |
|---|---|
| `lib/`, `android/`, `test/` | Flutter app (Riverpod, GoRouter, sqflite), Kotlin SmartSpectra bridge, Dart tests |
| `backend/` | FastAPI + PostgreSQL: accounts, consents, session sync, AI coach, admin API; pytest suite |
| `admin/` | React + TypeScript admin dashboard; Playwright smoke and axe accessibility tests |
| `deploy/` | Server setup (Docker Compose behind Traefik), smoke test, judge account script |
| `scripts/check.sh` | Runs every local check |
| `docs/` | PRD, architecture, schema, API, roadmap, testing, deployment |

---

## Build and run

Requirements: Flutter (stable), JDK 17, Android SDK (compileSdk 36.1, minSdk 28), a physical arm64 phone, and a Presage API key from [physiology.presagetech.com](https://physiology.presagetech.com). Docker for the backend.

```bash
# Presage key (git-ignored file; CI uses the SMARTSPECTRA_API_KEY Actions secret)
echo "SMARTSPECTRA_API_KEY=your_key" >> android/local.properties

# App
flutter pub get && flutter test
flutter build apk --release --target-platform android-arm64   # uses the hosted API
# or point it at your own backend: --dart-define=API_BASE_URL=https://your-api.example

# Backend and database
cp backend/.env.example backend/.env    # set FF_JWT_SECRET; FF_OLLAMA_API_KEY is optional
docker compose up --build               # API on http://localhost:8000
```

Server deployment: [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md).

## Checks

`sh scripts/check.sh` runs every check whose tools are installed: backend lint, types and tests; admin types and build; Flutter analyze and tests. CI runs them on every push: [Android](.github/workflows/build_android.yml), [Backend](.github/workflows/backend.yml), [Admin](.github/workflows/admin.yml). Current results are in [CHANGELOG.md](CHANGELOG.md) and [docs/TESTING.md](docs/TESTING.md).

## Known limits and waivers

- **Presage key in the APK:** the SDK needs its API key on the device, so it is compiled into the app from a CI secret (never committed). It is a challenge key and will be rotated after judging.
- **Proprietary SDK:** this repository is MIT-licensed. The Presage SDK, fetched from Maven Central at build time, is under the Presage Proprietary License and is not included.
- **No official Flutter SDK:** hence the Kotlin bridge. The community `smartspectra_flutter` plugin is not used.
- **Debug-signed APK:** CI builds are for testing, not for the Play Store.
- **Insights are per phone:** history charts read the phone's own database; backed-up totals are not downloaded to a new phone yet.
- **Signals need good conditions:** steady light, face centred, little movement. The app says what to fix instead of guessing.

## Licence

MIT, see [LICENSE](LICENSE). The Presage SmartSpectra SDK is licensed separately by Presage Technologies.
