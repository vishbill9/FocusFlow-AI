# FocusFlow AI — Architecture Overview

FocusFlow AI follows **Feature-Based Clean Architecture** with **Riverpod** state management, **GoRouter** navigation, **SQLite** persistence (`sqflite`), and isolated service boundaries for biometric capture, adaptive logic, and AI coaching.

## Layers

```mermaid
flowchart TD
    UI["Presentation Layer (12 Screens + Reusable Widgets)"]
    State["Riverpod Controllers & Providers"]
    Domain["Domain Layer (Entities, AdaptiveFocusEngine, BaselineCalculator)"]
    Data["Data Layer (Repositories, SQLite DAO, SmartSpectra Channel, AI Proxy Client)"]
    Native["Android Kotlin Bridge (SmartSpectraSdk.shared + CameraX PreviewView)"]
    Proxy["Node.js Backend Proxy (OpenRouter API Key Isolation)"]

    UI --> State
    State --> Domain
    State --> Data
    Data --> Native
    Data --> Proxy
```

## Core Separation Rules

1. **Biometric Isolation:** UI widgets never import platform channels or reference SmartSpectra types. All streams enter through `BiometricRepository` (backed either by `SmartSpectraPlatformDatasource` in production mode or the explicitly flagged `DemoBiometricDatasource` in optional demo mode).
2. **Independent Timer:** `FocusSessionController` uses a monotonic timer independent of SDK state. Users can run full focus sessions offline or with camera access revoked.
3. **Adaptive Engine Purity:** `AdaptiveFocusEngine` and `BaselineCalculator` are pure Dart classes with zero Flutter/UI dependencies, making them straightforward to unit-test.
4. **AI Credential Safety:** The mobile app sends structured, anonymized session summaries only to the backend proxy (`backend_proxy/`). OpenRouter API keys never exist in Dart source code or APK resources.
5. **Minimal Data Retention:** SQLite persists only structured metadata (`UserProfile`, `FocusSession`, `BiometricReading`, `AIInsight`, `ConsentRecord`, `ChatMessage`). Video frames and facial imagery are never persisted.

## Data Entities (SQLite)

- `user_profiles`: `id`, `display_name`, `email`, `created_at`, `preferences_json`
- `focus_sessions`: `id`, `session_name`, `start_time`, `end_time`, `target_duration_min`, `actual_duration_sec`, `short_break_min`, `long_break_min`, `completed`, `breaks_taken`, `biometric_adaptation_enabled`, `ai_recommendations_enabled`, `used_demo_mode`
- `biometric_readings`: `id`, `session_id`, `timestamp`, `pulse`, `breathing_rate`, `hrv_rmssd`, `hrv_sdnn`, `signal_quality`, `confidence`, `is_stable`, `is_demo`
- `ai_insights`: `id`, `session_id`, `summary`, `recommendations_json`, `patterns_json`, `created_at`
- `consent_records`: `id`, `consent_type`, `consent_version`, `granted`, `timestamp`
- `coach_messages`: `id`, `role`, `content`, `session_id`, `created_at`

## Adaptive Focus Engine Rules

1. Reject readings whose `signalQuality` is not `good` or `fair`, or whose timestamp is older than `staleThreshold` (default 15s).
2. Require a minimum sample count (`minBaselineSamples = 6` valid readings across at least 20s) before computing personal baseline median values.
3. Require **sustained deviation** across `consecutiveDeviationCount = 3` valid readings (never react to a single spike):
   - Pulse ≥ baseline + 15% (and ≥ +10 BPM delta) **and/or** breathing rate ≥ baseline + 20% (and ≥ +4 breaths/min) -> suggest a short break or guided breathing exercise.
4. Enforce recommendation cooldown (default 5 minutes) to avoid notification fatigue.
5. Never interrupt, pause, or stop the timer automatically.
6. Never emit diagnostic or medical language.
