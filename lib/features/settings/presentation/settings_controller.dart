import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../domain/settings_models.dart';

final settingsProvider =
    StateNotifierProvider<SettingsController, UserSettings>(
  (ref) => SettingsController(),
);

class SettingsController extends StateNotifier<UserSettings> {
  SettingsController() : super(const UserSettings()) {
    _load();
  }

  final _uuid = const Uuid();

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    state = UserSettings(
      displayName: prefs.getString('display_name') ?? 'FocusFlow User',
      email: prefs.getString('email') ?? '',
      onboardingCompleted: prefs.getBool('onboarding_completed') ?? false,
      consentCompleted: prefs.getBool('consent_completed') ?? false,
      biometricConsentGranted:
          prefs.getBool('biometric_consent_granted') ?? false,
      aiDataSharingEnabled: prefs.getBool('ai_data_sharing_enabled') ?? false,
      notificationsEnabled: prefs.getBool('notifications_enabled') ?? true,
      defaultFocusMinutes:
          prefs.getInt('default_focus_minutes') ?? AppConstants.defaultFocusMinutes,
      defaultShortBreakMinutes: prefs.getInt('default_short_break_minutes') ??
          AppConstants.defaultShortBreakMinutes,
      defaultLongBreakMinutes: prefs.getInt('default_long_break_minutes') ??
          AppConstants.defaultLongBreakMinutes,
      dataRetentionDays: prefs.getInt('data_retention_days') ?? 30,
    );
  }

  Future<void> _persist(UserSettings updated) async {
    state = updated;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('display_name', updated.displayName);
    await prefs.setString('email', updated.email);
    await prefs.setBool('onboarding_completed', updated.onboardingCompleted);
    await prefs.setBool('consent_completed', updated.consentCompleted);
    await prefs.setBool(
      'biometric_consent_granted',
      updated.biometricConsentGranted,
    );
    await prefs.setBool('ai_data_sharing_enabled', updated.aiDataSharingEnabled);
    await prefs.setBool('notifications_enabled', updated.notificationsEnabled);
    await prefs.setInt('default_focus_minutes', updated.defaultFocusMinutes);
    await prefs.setInt(
      'default_short_break_minutes',
      updated.defaultShortBreakMinutes,
    );
    await prefs.setInt(
      'default_long_break_minutes',
      updated.defaultLongBreakMinutes,
    );
    await prefs.setInt('data_retention_days', updated.dataRetentionDays);
  }

  Future<void> completeOnboarding() =>
      _persist(state.copyWith(onboardingCompleted: true));

  Future<void> saveConsent({
    required bool biometricGranted,
    required bool aiSharingGranted,
  }) async {
    await _persist(
      state.copyWith(
        consentCompleted: true,
        biometricConsentGranted: biometricGranted,
        aiDataSharingEnabled: aiSharingGranted,
      ),
    );
    await _recordConsent(AppConstants.consentCamera, biometricGranted);
    await _recordConsent(AppConstants.consentAiSharing, aiSharingGranted);
    await _recordConsent(AppConstants.consentPrivacyPolicy, true);
  }

  Future<void> setAiDataSharing(bool enabled) async {
    await _persist(state.copyWith(aiDataSharingEnabled: enabled));
    await _recordConsent(AppConstants.consentAiSharing, enabled);
  }

  Future<void> setBiometricConsent(bool enabled) async {
    await _persist(state.copyWith(biometricConsentGranted: enabled));
    await _recordConsent(AppConstants.consentCamera, enabled);
  }

  Future<void> updateProfile({required String displayName, String? email}) =>
      _persist(
        state.copyWith(
          displayName: displayName.trim().isEmpty
              ? 'FocusFlow User'
              : displayName.trim(),
          email: email?.trim() ?? state.email,
        ),
      );

  Future<void> updateDefaults({
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    bool? notificationsEnabled,
    int? dataRetentionDays,
  }) =>
      _persist(
        state.copyWith(
          defaultFocusMinutes: focusMinutes,
          defaultShortBreakMinutes: shortBreakMinutes,
          defaultLongBreakMinutes: longBreakMinutes,
          notificationsEnabled: notificationsEnabled,
          dataRetentionDays: dataRetentionDays,
        ),
      );

  Future<void> deleteAllUserHistory() async {
    await AppDatabase.instance.deleteAllHistory();
  }

  Future<void> _recordConsent(String type, bool granted) async {
    try {
      final db = await AppDatabase.instance.database;
      await db.insert('consent_records', {
        'id': _uuid.v4(),
        'consent_type': type,
        'consent_version': AppConstants.consentVersion,
        'granted': granted ? 1 : 0,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (_) {
      // Ignore on unsupported hosts.
    }
  }
}
