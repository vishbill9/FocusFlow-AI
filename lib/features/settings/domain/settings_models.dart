import '../../../core/constants/app_constants.dart';

class UserSettings {
  const UserSettings({
    this.displayName = 'FocusFlow User',
    this.email = '',
    this.onboardingCompleted = false,
    this.consentCompleted = false,
    this.biometricConsentGranted = false,
    this.aiDataSharingEnabled = false,
    this.notificationsEnabled = true,
    this.defaultFocusMinutes = AppConstants.defaultFocusMinutes,
    this.defaultShortBreakMinutes = AppConstants.defaultShortBreakMinutes,
    this.defaultLongBreakMinutes = AppConstants.defaultLongBreakMinutes,
    this.dataRetentionDays = 30,
  });

  final String displayName;
  final String email;
  final bool onboardingCompleted;
  final bool consentCompleted;
  final bool biometricConsentGranted;
  final bool aiDataSharingEnabled;
  final bool notificationsEnabled;
  final int defaultFocusMinutes;
  final int defaultShortBreakMinutes;
  final int defaultLongBreakMinutes;
  final int dataRetentionDays;

  UserSettings copyWith({
    String? displayName,
    String? email,
    bool? onboardingCompleted,
    bool? consentCompleted,
    bool? biometricConsentGranted,
    bool? aiDataSharingEnabled,
    bool? notificationsEnabled,
    int? defaultFocusMinutes,
    int? defaultShortBreakMinutes,
    int? defaultLongBreakMinutes,
    int? dataRetentionDays,
  }) {
    return UserSettings(
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      consentCompleted: consentCompleted ?? this.consentCompleted,
      biometricConsentGranted:
          biometricConsentGranted ?? this.biometricConsentGranted,
      aiDataSharingEnabled: aiDataSharingEnabled ?? this.aiDataSharingEnabled,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      defaultFocusMinutes: defaultFocusMinutes ?? this.defaultFocusMinutes,
      defaultShortBreakMinutes:
          defaultShortBreakMinutes ?? this.defaultShortBreakMinutes,
      defaultLongBreakMinutes:
          defaultLongBreakMinutes ?? this.defaultLongBreakMinutes,
      dataRetentionDays: dataRetentionDays ?? this.dataRetentionDays,
    );
  }
}
