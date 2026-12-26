# Competition Demonstration Guide

## Presage SmartSpectra SDK Challenge – Round Two

### 1. Pre-Demo Checklist
- Physical `arm64-v8a` Android device (API 28+).
- Well-lit, front-facing light source (avoid strong backlighting).
- Presage API key configured in `android/local.properties` (`SMARTSPECTRA_API_KEY=...`) **or** OAuth `presage_services.xml` in `android/app/src/main/res/xml/`.
- FocusFlow API reachable (hosted at https://ff-api.srv1857116.hstgr.cloud, or your own with `API_BASE_URL`), and a synthetic judge account signed in under Settings > Account.
- Build with:
  ```bash
  flutter build apk --release --target-platform android-arm64
  ```

### 2. Recommended 3-Minute Demo Flow
1. **Splash & Onboarding:** Launch the app, highlight product tagline (*Your Body Signals. Your Workspace Adapts.*) and transparent limitation disclosures.
2. **Permissions & Consent:** Show explicit camera consent, privacy summary, and optional AI data-sharing toggle.
3. **Live Monitoring (Real SDK):** Grant camera permission, position face inside oval guide, verify `Running` status and `kOk` validation, and wait for valid pulse & breathing readings (and HRV once stable).
4. **Start Adaptive Focus Session:** Configure a 25-min session (or short custom duration for demo) with *Biometric Adaptation* enabled.
5. **Active Session Adaptation:** Keep camera monitoring active during focus; show live biometric strip and the non-intrusive Adaptive Recommendation Card responding only to sustained valid readings.
6. **Guided Breathing:** Launch the optional 4s inhale / 4s exhale exercise from the recommendation card or session controls.
7. **Session Completion & AI Summary:** Complete the session, tap **View AI Summary**, and highlight cautious, non-medical insights made by the FocusFlow AI coach (labelled AI-made) from session totals only, with zero raw video transmitted.
8. **Analytics & Privacy:** Show persisted charts with honest missing-data handling, then demonstrate revoking camera permission or deleting history in Settings.
