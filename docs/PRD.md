# FocusFlow AI — Product Requirements (PRD)

Status: v0.2 · 26 Dec 2026 · Owner: Vishal Kapoor

## 1. One line
An Android focus timer that watches live camera signals (pulse, breathing, blinks) through the Presage SmartSpectra SDK and suggests a break or a breathing exercise when the person's own baseline shifts.

## 2. Event constraints (Presage SmartSpectra SDK Challenge: Round Two, DEV)
| Item | Value | Source |
|---|---|---|
| Deadline | 27 Dec 2026, 11:59 PM PST = **28 Dec 2026, 1:29 PM IST** | dev.to/page/presage-2026-12-09-contest-rules |
| Entry | One per person; no teams; new project (not a November entry) | same |
| Submission | DEV post tagged #presagechallenge: overview, demo video with live signals, public repo with setup, how the SDK is used, **Consent and Data Handling** section, category notes | dev.to/challenges/presage-2026-12-09 |
| Category | Best Accessibility or Wellbeing Use (plus overall) | same |
| Judging | Use of the technology; usability and UX; originality | same |
| Banned | Diagnosis or treatment claims, medical decision-making, covert or non-consensual monitoring (disqualifies) | rules |
| Login | If the app needs login, test credentials must be given | challenge page |
| Winners | 14 Jan 2027 | challenge page |

## 3. Users
- **Knowledge worker / student** (primary): runs 25–50 minute focus blocks at a desk with the phone propped up.
- **Admin** (Vishal): watches aggregate usage, AI cost, model config and the AI kill switch. Never sees a person's vitals.
- **Judge**: installs the APK, signs in with a synthetic account, runs one session.

## 4. Scope
### Must (submission)
1. Consent screen before the camera opens; consent can be withdrawn; local data can be deleted.
2. Live Monitoring: SDK preview, pulse rate, breathing rate, HRV (when the SDK reports it), validation hints (face position, light, motion).
3. Focus session: timer that runs with or without the camera.
4. Adaptive engine: personal baseline → sustained shift → optional cue (break / 4-4 breathing). Never auto-stops the timer.
5. AI coach (Ollama Cloud via backend, Nemotron 3.5 Super): session summary and chat, from aggregates only; labelled AI-made; regenerate; manual fallback.
6. Account sign-in (email + password) with a synthetic judge account.
7. Backend: FastAPI + PostgreSQL in Docker, `/healthz`, rate limits, AI caps and kill switch.
8. Admin dashboard (React + TS): sign-in, aggregate stats, AI usage, kill switch, model config.
9. Demo video, README for judges, Consent and Data Handling text.

### Should (if time)
Blink-rate focus signal (SDK `BLINKING`), expressions, nightly demo-data reset, Sentry, axe checks.

### Out
iOS, web client, medical language, blood pressure (the SDK's `ARTERIAL_PRESSURE_TRACE` is a waveform, not a blood-pressure reading, and is not used), raw video upload, Presage LLM Insights.

## 5. Data rules
- Camera frames are processed by the SDK on the phone and never sent to our backend. `imageOutputEnabled = false`.
- Per-reading vitals stay on the phone (SQLite). Cloud sync is **opt-in** and sends **per-session aggregates only** (count, mean/min/max pulse and breathing, cue count, focus minutes).
- The AI model receives only those aggregates plus the user's chat text, marked as data.
- SDK telemetry (`enableTelemetry`) defaults on in the SDK; FocusFlow sets it **off** unless the user turns it on.
- Demo, repo, screenshots and video use synthetic accounts and data, except Vishal's own live session in the video, which he records with consent.

## 6. Success
A judge can install the APK, sign in, see live pulse/breathing within ~30 s on a supported phone, finish a short session, and read an AI summary, with no medical claim anywhere.
