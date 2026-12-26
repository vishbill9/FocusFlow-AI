# FocusFlow AI — Architecture

Status: v0.2 · 26 Dec 2026 · replaces v0.1 (Flutter + Node proxy only)

## 1. Components

```mermaid
flowchart LR
  subgraph Phone["Android phone (Flutter app)"]
    UI["Flutter UI (Riverpod, GoRouter)"]
    ENG["Adaptive engine (pure Dart)"]
    DB[("SQLite: readings, sessions, consent")]
    BR["Kotlin bridge\nMethodChannel + EventChannel + PlatformView"]
    SDK["Presage SmartSpectra Android SDK 3.5.0\n(native engine, CameraX)"]
    UI --> ENG --> DB
    UI <--> BR <--> SDK
  end
  subgraph VPS["srv1857116 (Docker, Traefik TLS)"]
    API["FastAPI (Python 3.12)\nauth · sessions · AI · admin"]
    PG[("PostgreSQL 16")]
    ADM["Admin SPA (React + TS, Vite)\nstatic, served by Caddy/nginx"]
    API --> PG
  end
  OR["Ollama Cloud (default)\nor OpenRouter"]
  PRE["Presage servers\n(key check, credits, telemetry)"]
  UI -- "HTTPS JSON: login, session aggregates, coach chat" --> API
  ADM -- "HTTPS JSON (admin role)" --> API
  API -- "aggregates + chat text only" --> OR
  SDK -- "API key / telemetry (off by default)" --> PRE
```

## 2. SmartSpectra on Android and Flutter: verified facts
Checked 26 Dec 2026 against Presage's docs, the Presage-Security/SmartSpectra repo, and the published AAR `com.presagetech:smartspectra:3.5.0` from Maven Central (class signatures read with `javap`). Full detail: [SMARTSPECTRA_INTEGRATION.md](SMARTSPECTRA_INTEGRATION.md).

| Question | Answer |
|---|---|
| Official Android SDK? | Yes. `com.presagetech:smartspectra`, latest **3.5.0** (Maven Central, Nov 2026). Licence: "Presage Proprietary License". |
| Official Flutter SDK? | **No.** Presage documents Android, iOS, Node.js/Electron, C++, .NET. |
| Community Flutter plugin? | `smartspectra_flutter` 0.2.1 on pub.dev (MIT, unofficial, verified publisher). Not used: we keep our own thin Kotlin bridge so we control the SDK version and API. |
| Min Android | minSdk 28 (AAR manifest). Camera required. |
| ABIs in AAR | `arm64-v8a`, `x86_64` (native engine ships in the AAR). Real signals need a physical phone camera. |
| Build needs | SDK depends on Kotlin stdlib 2.2.10, androidx.core 1.18.0, CameraX 1.6.0, lifecycle 2.10.0 → Kotlin ≥ 2.2, compileSdk 36. |
| Where vitals are computed | Presage docs do not say. The AAR ships a native engine and asks for INTERNET; treated as on-device with network for key, credits and telemetry. To confirm on device in T2. |
| Raw video sent? | Telemetry doc: telemetry never includes raw video, frames or metric values. We also set `imageOutputEnabled = false`. |

### SDK surface FocusFlow uses (all verified in 3.5.0)
- `SmartSpectraSdk.shared`, `SmartSpectraSdk.initialize(context, config)`
- `config.apiKey`, `config.requestedMetrics`, `config.imageOutputEnabled`, `config.enableTelemetry`, `config.previewSurfaceProvider`
- `SmartSpectraConfig.cardioMetrics`, `.breathingMetrics`, `.faceMetrics`
- `useCamera(CameraSelection.Front)`, suspend `start()`, `stop()`, `reset()`, `checkDeviceReadiness()`
- **LiveData**: `metrics`, `processingStatus`, `validationStatus`, `error`; **SharedFlow**: `metricsFlow`
- `Metrics.cardio.pulseRateList[*].value/confidence/stable/timestamp`, `cardio.hrvList[*].rmssd/sdnn/meanNn/baevsky/confidence/stable`, `breathing.rateList[*]`, `face.blinkingList`, `face.talkingList`
- `ProcessingStatus` {IDLE, STARTING, RUNNING, STOPPING, ERROR}; `ValidationCode` (OK, NO_FACE_FOUND, TOO_DARK, EXCESSIVE_MOTION, FACE_TOO_FAR, …); `SmartSpectraError.code/message/retryable`

## 3. Key design decisions
1. **Own Kotlin bridge, not the community plugin.** One small file set we can read and fix; pinned to the official AAR; no third-party wrapper between judges and the SDK.
2. **Vitals stay on the phone.** The backend only ever stores per-session aggregates, and only if the user opts in. No raw camera data leaves the phone through our code.
3. **AI through the backend only.** The Ollama Cloud key (or optional OpenRouter key) lives on the server. Primary model `nemotron-3.5-super`, fallback `gemma4:31b`. The model gets aggregates and the user's text wrapped as data, never instructions. Caps, kill switch and a template fallback.
4. **Admin sees aggregates, never a person's vitals.** Admin pages show counts, AI usage and config.
5. **One VPS, Docker Compose.** API + Postgres + admin static site behind the existing Traefik on srv1857116, same pattern as earlier apps.

## 4. Request flows
- **Live session:** Flutter → `initialize` → `start` → EventChannel metrics → adaptive engine → SQLite. No network calls from our code.
- **End of session:** Flutter builds aggregates → (opt-in) `POST /api/v1/sessions` → `POST /api/v1/ai/session-summary` → FastAPI checks caps → Ollama Cloud (timeout 20 s, 1 retry, fallback model) → schema-validated JSON → app shows "AI-made" card.
- **Admin:** browser → `/api/v1/admin/*` (role=admin) → aggregate SQL views.

## 5. Security baseline
Argon2id passwords; JWT access (15 min) + rotating refresh (7 days, hashed in DB); owner-scoped queries (404 for others); Pydantic strict models; parameterised SQL (SQLAlchemy Core); per-user and per-IP rate limits; CORS limited to the admin origin; security headers; no stack traces in prod; secrets only in server env / GitHub secrets.

## 6. Known trade-offs and waivers
- **Presage key in the APK.** The Android SDK takes the key on the device, so the judge APK contains a key. Use a separate low-limit demo key and rotate it after judging (H-SEC-10, H-END-1). H-SEC-2 waived for this one SDK key only.
- **Proprietary runtime dependency.** The Presage SDK is proprietary; our code is MIT. Named in the README as a sponsor SDK exception to H-SC-4.
- **Sponsor SDK release age.** SDK 3.5.0 is recent; H-SC-2 waived for it.
