# Presage SmartSpectra Android SDK Integration Guide

This document records the official SDK verification and integration decision for **FocusFlow AI** (Presage SmartSpectra SDK Challenge – Round Two).

## 1. Integration Decision

**Decision:** Direct native Android Kotlin integration via Flutter Platform Channels (`MethodChannel` + `EventChannel`) and a native CameraX `PlatformView` (`PreviewView`).

**Why not the Node.js SDK?**
- The Node.js/Electron SDK targets desktop/server runtimes and cannot run natively inside an Android Flutter app without routing camera video over a network to an external service, which introduces latency, battery drain, and privacy risks for camera footage.
- Presage provides an official native **SmartSpectra Android SDK** (`com.presagetech.smartspectra`) designed specifically for on-device camera processing via CameraX.

## 2. Verified SDK Contract (from `docs.physiology.presagetech.com`)

| Area | Verified Detail |
|---|---|
| Package | `com.presagetech.smartspectra` |
| Gradle dependency | `com.presagetech:smartspectra:<version>` (configured in `android/gradle.properties` as `smartSpectraVersion`, verify latest published version in the Presage Developer Portal at sync time) |
| Minimum Android API | `minSdk 28` (Android 9.0) |
| ABI | `arm64-v8a` physical device required (emulators cannot produce valid rPPG signals) |
| Singleton | `SmartSpectraSdk.shared` (initialized via AndroidX Startup) |
| Auth Option A (API Key) | `sdk.config.apiKey = BuildConfig.SMARTSPECTRA_API_KEY` (loaded from `local.properties`) |
| Auth Option B (OAuth) | Place `presage_services.xml` from Presage Portal in `android/app/src/main/res/xml/` |
| Metrics config | `sdk.config.requestedMetrics = SmartSpectraConfig.breathingMetrics + SmartSpectraConfig.cardioMetrics` |
| Camera selection | `sdk.useCamera(CameraSelection.Front)` |
| Preview | `sdk.config.previewSurfaceProvider = previewView.surfaceProvider` |
| Bitmap frames | `sdk.config.imageOutputEnabled = false` (privacy & performance) |
| Lifecycle | `sdk.start()` (suspend / coroutine) and `sdk.stop()` |
| Streams | `processingStatus`, `validationStatus`, `error`, `metrics` |
| Error model | `SmartSpectraError` (`code`, `message`, `retryable`) / `SmartSpectraException` |

### Verified Metric Payload Rules
- `metrics.cardio`:
  - `pulseRateList`: event-driven list of `MeasurementWithConfidence`. **May be empty/null between updates** — retain last valid reading instead of overwriting with null.
  - `hrvList`: list of `Hrv` (`rmssd`, `meanNn`, `sdnn`, `baevsky`, `timestamp`, `confidence`, `stable`). Surface HRV only when `stable == true` and confidence meets threshold.
- `metrics.breathing`:
  - `rateList`: event-driven list of `MeasurementWithConfidence`. Retain last valid reading between events.
- `validationStatus`:
  - Includes readiness codes such as `kOk`, `kNoFaceFound`, `kMultipleFacesFound`, `kFaceNotCentered`, `kFaceSizeOutOfRange`, `kTooDark`, `kTooBright`.
- `processingStatus`:
  - `Idle`, `Starting`, `Running`, `Stopping`, `Error`.
- Excluded metrics: Do NOT request `APNEA` or `INHALE_EXHALE_RATIO` (not supported on this pipeline; requesting them causes `CONFIGURATION_FAILED`).

## 2a. Check against the published AAR (26 Dec 2026)

Source: `com.presagetech:smartspectra:3.5.0` from Maven Central (latest; versions 3.0.0–3.5.0 published), class signatures read with `javap`. Licence in the POM: "Presage Proprietary License". There is **no official Flutter SDK**; Presage documents Android, iOS, Node.js/Electron, C++ and .NET.

| Item | Real SDK 3.5.0 | Our code (25 Dec) | Action (T1) |
|---|---|---|---|
| Version | 3.5.0 latest | pinned 3.4.0 | move to 3.5.0 |
| Kotlin stdlib | 2.2.10 | Kotlin plugin 2.0.21 | Kotlin ≥ 2.2 |
| androidx.core / CameraX | 1.18.0 / 1.6.0 | compileSdk 35, camera-view 1.4.1 | compileSdk 36, camera-view 1.6.0 |
| `metrics`, `processingStatus`, `validationStatus`, `error` | **LiveData** (`metricsFlow` is a SharedFlow) | `.collectLatest` on them (does not compile) | `asFlow()` (lifecycle-livedata-ktx) or `observeForever` |
| `ValidationStatus` | `code: ValidationCode`, `hint: String` | sends `validation.toString()` | send `code.name` and `hint` |
| `ValidationCode` names | `OK, NO_FACE_FOUND, MULTIPLE_FACES_FOUND, FACE_NOT_CENTERED, FACE_SIZE_OUT_OF_RANGE, TOO_DARK, TOO_BRIGHT, CHEST_NOT_VISIBLE, CAMERA_TUNING, FRAME_RATE_TOO_LOW, EXCESSIVE_MOTION, FACE_TOO_CLOSE, FACE_TOO_FAR, FACE_TOO_HIGH, FACE_TOO_LOW, FACE_NOT_FORWARD` | maps some `kXxx` names | map the real names |
| `CameraSelection.Front` | object (also `Back`, `Default`, `ById`) | used | OK |
| `config.apiKey`, `requestedMetrics`, `imageOutputEnabled`, `previewSurfaceProvider` | present | used | OK |
| `config.enableTelemetry` | present, SDK default on | not set | set false unless user opts in |
| `Metrics.cardio.pulseRateList`, `.hrvList` (`rmssd, meanNn, sdnn, baevsky, confidence, stable`), `breathing.rateList`; `MeasurementWithConfidence.value/confidence/stable/timestamp` | present | used | OK; clear `VERIFY_ON_SYNC` notes |
| Also available | `face.blinkingList`, `face.talkingList`, `face.expressionList`, `checkDeviceReadiness()`, `reset()`, `requestInsight()` | not used | blinks = Should |
| `cardio.arterialPressureTraceList` | waveform only | not used | never present as blood pressure |
| ABIs | `arm64-v8a`, `x86_64` native engine | `abiFilters arm64-v8a` | keep |

Where vitals are computed is not stated in Presage's docs. The AAR ships a native engine and requests `INTERNET`; confirm on device (TESTING.md step 4).

## 3. Verification Notice Before Building on a Physical Device

While the Kotlin bridge uses only documented SmartSpectra API names above, verify the exact Maven artifact version, repository URL (if any private/custom Maven repo is provided by your Presage developer account), and minor property/enum casing against your downloaded `com.presagetech:smartspectra` AAR Javadoc/sources during Gradle sync:

1. Check `SmartSpectraMetricsMapper.kt` comments marked `VERIFY_ON_SYNC`.
2. Verify `SmartSpectraSdk.shared.processingStatus`, `validationStatus`, `metrics`, and `error` type (`LiveData` vs `StateFlow`) in your installed SDK version — the bridge documents how to observe either cleanly.
3. Confirm whether `MeasurementWithConfidence` exposes `.value`, `.confidence`, `.timestamp`, and `.stable` under those exact getter names in your protobuf version.

## 4. Flutter Channel Contract

### MethodChannel: `com.focusflow.ai/smartspectra/methods`
| Method | Arguments | Return |
|---|---|---|
| `initialize` | `{ "useOAuth": bool }` | `{ "initialized": bool, "mode": "api_key" \| "oauth" \| "unconfigured" }` |
| `startMonitoring` | `{ "enableHrv": bool }` | `bool` |
| `pauseMonitoring` | none | `bool` |
| `stopMonitoring` | none | `bool` |
| `getCapabilities` | none | `{ "sdkAvailable": bool, "configured": bool, "supportsPulse": bool, "supportsBreathing": bool, "supportsHrv": bool, "minSdk": 28 }` |
| `dispose` | none | `void` |

### EventChannel: `com.focusflow.ai/smartspectra/events`
Emits JSON-compatible maps with `"type"`:
- `"processingStatus"`: `{ "type": "processingStatus", "status": "idle"|"starting"|"running"|"stopping"|"error", "timestamp": int }`
- `"validationStatus"`: `{ "type": "validationStatus", "code": String, "message": String, "timestamp": int }`
- `"metrics"`: `{ "type": "metrics", "pulse": double?, "pulseConfidence": double?, "pulseStable": bool?, "breathingRate": double?, "breathingConfidence": double?, "breathingStable": bool?, "hrvRmssd": double?, "hrvSdnn": double?, "hrvConfidence": double?, "hrvStable": bool?, "timestamp": int }`
- `"error"`: `{ "type": "error", "code": String, "message": String, "retryable": bool, "timestamp": int }`

### PlatformView: `com.focusflow.ai/smartspectra/preview`
Embeds a native AndroidX CameraX `PreviewView` and binds `surfaceProvider` to `SmartSpectraSdk.shared.config.previewSurfaceProvider`.

## 5. Security & Credentials

1. Add your Presage API key to `android/local.properties`:
   ```properties
   SMARTSPECTRA_API_KEY=your_key_here
   ```
   `android/local.properties` is in `.gitignore` and must never be committed.
2. Or use OAuth by placing `presage_services.xml` in `android/app/src/main/res/xml/` (also add to `.gitignore` if containing environment-specific credentials).
3. Raw camera frames are never saved to disk and never transmitted to Ollama, OpenRouter or any other AI provider.
