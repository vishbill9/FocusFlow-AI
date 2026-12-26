/// Application-wide constants for FocusFlow AI.
class AppConstants {
  AppConstants._();

  static const String appName = 'FocusFlow AI';
  static const String appTagline = 'Your Body Signals. Your Workspace Adapts.';
  static const String appVersion = '1.0.0';

  // Consent versioning
  static const String consentVersion = '1.0.0';
  static const String consentCamera = 'camera_biometrics';
  static const String consentAiSharing = 'ai_data_sharing';
  static const String consentPrivacyPolicy = 'privacy_policy';

  // Platform channels for native SmartSpectra Android SDK bridge
  static const String smartSpectraMethodChannel =
      'com.focusflow.ai/smartspectra/methods';
  static const String smartSpectraEventChannel =
      'com.focusflow.ai/smartspectra/events';
  static const String smartSpectraPreviewViewType =
      'com.focusflow.ai/smartspectra/preview';

  // FocusFlow backend (FastAPI). Override with --dart-define=API_BASE_URL=...
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://ff-api.srv1857116.hstgr.cloud',
  );

  // Consent kinds and version as the backend records them.
  static const String serverConsentVersion = '1.0.0';

  // Focus defaults
  static const int defaultFocusMinutes = 25;

  /// Session lengths offered as one-tap choices (Vishal, 26 Dec 2026).
  /// "Custom" (1–180 min) stays available beside them.
  static const List<int> focusDurationPresetsMin = [2, 5, 15, 25, 45];
  static const int defaultShortBreakMinutes = 5;
  static const int defaultLongBreakMinutes = 15;
  static const int defaultBreathingSeconds = 120;
  static const int breathingPhaseSeconds = 4; // 4s inhale / 4s exhale

  // Adaptive engine defaults
  static const int minBaselineSamples = 6;
  static const int consecutiveDeviationThreshold = 3;
  static const int readingStaleSeconds = 15;
  static const int recommendationCooldownMinutes = 5;
  static const double pulseElevationRatio = 0.15;
  static const double pulseElevationMinDelta = 10.0;
  static const double breathingElevationRatio = 0.20;
  static const double breathingElevationMinDelta = 4.0;

  // Non-medical disclaimer
  static const String nonMedicalNotice =
      'FocusFlow AI is a productivity and wellbeing tool, not a medical device. '
      'It does not diagnose, treat, cure, or detect any medical or psychological condition.';
}
