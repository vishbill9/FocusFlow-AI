# FocusFlow AI

> **Your Body Signals. Your Workspace Adapts.**

Android-first Flutter productivity and wellbeing companion built for the **Presage SmartSpectra SDK Challenge – Round Two**.

> **Important:** FocusFlow AI is **not** a medical application. It does not diagnose, treat, or claim to detect medical or psychological conditions.

---

## Features Implemented

- **All 12 PRD Screens:** Splash, Onboarding (3 slides), Permissions & Consent, Home Dashboard, Live Monitoring, Focus Session Setup, Active Focus Session, Guided Breathing (4s/4s), Session Completion, AI Coach, Insights (Analytics), and Profile & Settings.
- **5-Tab Bottom Navigation:** Home, Monitor, Focus, AI Coach, Insights (Settings accessible from Home avatar).
- **Genuine SmartSpectra Android SDK Bridge (Kotlin):** `MethodChannel`, `EventChannel`, and native CameraX `PreviewView` `PlatformView` wired to `SmartSpectraSdk.shared` (`minSdk 28`, `arm64-v8a`, `imageOutputEnabled = false`).
- **Rule-Based Adaptive Focus Engine:** Personal median baseline, quality gating, staleness checks, sustained deviation window (ignores single spikes), cooldown protection, and non-intrusive optional cues.
- **Independent Offline Focus Timer:** Works fully without SDK access or network connectivity.
- **Strict Honesty & Demo Isolation:** Production mode never displays fabricated readings. Optional Demo Mode is OFF by default, explicitly labeled, and isolated in `DemoBiometricDatasource`.
- **Secure AI Architecture:** Node.js OpenRouter proxy (`backend_proxy/`) keeps API keys off the mobile APK and strictly rejects image/video fields.
- **Local SQLite Persistence (`sqflite`):** Stores minimal session metadata, usable readings, consent records, and AI summaries with full deletion controls.

---

## Project Structure

- `lib/` — Flutter Clean Architecture (Riverpod, GoRouter, Material 3, `fl_chart`, `sqflite`).
- `android/` — Native Kotlin SmartSpectra bridge & CameraX preview factory.
- `backend_proxy/` — Node.js OpenRouter backend proxy + tests.
- `test/` — Dart unit tests for adaptive engine, baseline calculator, AI payload sanitizer, biometric states, and session model.
- `docs/` — Technical docs:
  - [`docs/SMARTSPECTRA_INTEGRATION.md`](docs/SMARTSPECTRA_INTEGRATION.md)
  - [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)
  - [`docs/COMPETITION_DEMO.md`](docs/COMPETITION_DEMO.md)

---

## Prerequisites

1. **Flutter SDK** (`>=3.4.0`) + Dart
2. **JDK 17** and **Android SDK** (`compileSdk 35`, `minSdk 28`)
3. **Physical `arm64-v8a` Android device** (emulators do not produce valid rPPG signals)
4. **Presage SmartSpectra credentials** from [physiology.presagetech.com](https://physiology.presagetech.com)
5. **Node.js 18+** (for the OpenRouter backend proxy)

---

## Setup & Configuration

### 1. Configure Presage SmartSpectra SDK Credentials

Add your key to `android/local.properties` (git-ignored):

```properties
SMARTSPECTRA_API_KEY=your_presage_api_key_here
```

Or place your OAuth `presage_services.xml` in `android/app/src/main/res/xml/`.

Confirm the latest published `com.presagetech:smartspectra` version in `android/gradle.properties` (`smartSpectraVersion=3.4.0`) and review `VERIFY_ON_SYNC` notes in `SmartSpectraMetricsMapper.kt` and `SmartSpectraBridge.kt`.

### 2. Start the OpenRouter Backend Proxy

```bash
cd backend_proxy
cp .env.example .env
# Edit .env and set OPENROUTER_API_KEY=...
npm test
npm start
```

### 3. Run Flutter Dependencies, Analysis, Tests, and Build APK

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define=AI_PROXY_URL=https://your-proxy.example.com
```

For quick UI evaluation without a physical SmartSpectra device, open **Settings -> Demo Preview Mode** (clearly badged; never active in production by default).
