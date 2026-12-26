# Changelog

## 2026-12-26 — T1: Android build fixed (CI green)
- Changed: android/settings.gradle.kts (AGP 9.3.1, Kotlin 2.4.20), android/gradle/wrapper/gradle-wrapper.properties (Gradle 9.5.0), android/gradle.properties (Flutter template flags, SDK 3.5.0), android/app/build.gradle.kts (compileSdk 36.1, targetSdk 36, androidx versions from the SDK POM, Kotlin compilerOptions), SmartSpectraBridge.kt (LiveData via asFlow().filterNotNull(), real ValidationCode names + SDK hint, error code names, telemetry off by default), SmartSpectraMetricsMapper.kt (correct `proto.MetricsProto.Metrics` import, hints for all 16 validation codes), .github/workflows/build_android.yml (APK to rolling pre-release; artifact quota on the account is full).
- Added: LICENSE (MIT; Presage SDK excluded).
- Tests: CI run 51967515315 on fix/android-build — proxy tests pass; `flutter analyze` 32 non-fatal infos; `flutter test` 13 passed; `flutter build apk --release` built app-release.apk (159.6 MB); published to pre-release `apk-fix-android-build`.
- Not verified yet: the app on a real phone (T2). Whether the build had a Presage key depends on the `SMARTSPECTRA_API_KEY` Actions secret, which this session cannot read.

## 2026-12-26 — Architecture and plan (docs only)
- Added: docs/PRD.md, docs/DATABASE_SCHEMA.md, docs/API_SPECIFICATION.md, docs/DEVELOPMENT_ROADMAP.md, docs/TESTING.md, docs/DEPLOYMENT.md, CHANGELOG.md.
- Replaced: docs/ARCHITECTURE.md (now covers FastAPI, PostgreSQL, admin, Docker).
- Updated: docs/SMARTSPECTRA_INTEGRATION.md with checks against the published SDK 3.5.0 AAR.
- Verified: SDK class signatures with `javap` on `com.presagetech:smartspectra:3.5.0` from Maven Central; latest CI run 51822065601 fails at Gradle version (8.10.2 < 9.3.1); Dart analyze and unit tests pass in that run.
- No code changed.

## 2026-12-25 — Initial Flutter app (pre-existing)
- Flutter app, Kotlin bridge, Node OpenRouter proxy, unit tests. APK build failing in CI.
