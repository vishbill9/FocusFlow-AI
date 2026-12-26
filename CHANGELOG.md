# Changelog

## 2026-12-26 — Architecture and plan (docs only)
- Added: docs/PRD.md, docs/DATABASE_SCHEMA.md, docs/API_SPECIFICATION.md, docs/DEVELOPMENT_ROADMAP.md, docs/TESTING.md, docs/DEPLOYMENT.md, CHANGELOG.md.
- Replaced: docs/ARCHITECTURE.md (now covers FastAPI, PostgreSQL, admin, Docker).
- Updated: docs/SMARTSPECTRA_INTEGRATION.md with checks against the published SDK 3.5.0 AAR.
- Verified: SDK class signatures with `javap` on `com.presagetech:smartspectra:3.5.0` from Maven Central; latest CI run 51822065601 fails at Gradle version (8.10.2 < 9.3.1); Dart analyze and unit tests pass in that run.
- No code changed.

## 2026-12-25 — Initial Flutter app (pre-existing)
- Flutter app, Kotlin bridge, Node OpenRouter proxy, unit tests. APK build failing in CI.
