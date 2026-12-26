import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/focusflow_widgets.dart';
import '../../ai_coach/presentation/ai_coach_controller.dart';
import '../../analytics/data/analytics_repository.dart';
import '../../auth/account_section.dart';
import '../../auth/auth_controller.dart';
import '../../biometrics/presentation/biometric_controller.dart';
import '../../focus/presentation/focus_controller.dart';
import 'settings_controller.dart';

/// SCREEN 12 – Profile and Settings
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final settingsCtrl = ref.read(settingsProvider.notifier);
    final bio = ref.watch(biometricControllerProvider);
    final bioCtrl = ref.read(biometricControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            // Profile section
            GlassCard(
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: AppColors.textPrimary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          settings.displayName,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (settings.email.isNotEmpty)
                          Text(
                            settings.email,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _showEditProfileDialog(
                      context,
                      settings.displayName,
                      settings.email,
                      (name, email) => settingsCtrl.updateProfile(
                        displayName: name,
                        email: email,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const _SectionHeader('Preferences'),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.timer_outlined),
                    title: const Text('Default Focus Duration'),
                    trailing: Text('${settings.defaultFocusMinutes} min'),
                    onTap: () => _pickMinutes(
                      context,
                      'Default Focus Duration',
                      AppConstants.focusDurationPresetsMin,
                      (val) => settingsCtrl.updateDefaults(focusMinutes: val),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.coffee_outlined),
                    title: const Text('Default Short Break'),
                    trailing: Text('${settings.defaultShortBreakMinutes} min'),
                    onTap: () => _pickMinutes(
                      context,
                      'Short Break Duration',
                      const [3, 5, 10, 15],
                      (val) =>
                          settingsCtrl.updateDefaults(shortBreakMinutes: val),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.notifications_outlined),
                    title: const Text('Notifications'),
                    value: settings.notificationsEnabled,
                    onChanged: (v) =>
                        settingsCtrl.updateDefaults(notificationsEnabled: v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const _SectionHeader('Account'),
            const AccountSection(),
            const SizedBox(height: 18),
            const _SectionHeader('Privacy & Data Controls'),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      bio.cameraPermissionGranted
                          ? Icons.videocam_rounded
                          : Icons.videocam_off_rounded,
                      color: bio.cameraPermissionGranted
                          ? AppColors.success
                          : AppColors.warning,
                    ),
                    title: const Text('Camera Permission'),
                    subtitle: Text(
                      bio.cameraPermissionGranted
                          ? 'Granted — tap to manage in system settings'
                          : 'Not granted',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onTap: openAppSettings,
                  ),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.auto_awesome_outlined),
                    title: const Text('AI Data-Sharing Consent'),
                    subtitle: const Text(
                      'Share session totals (never video) with the AI coach',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: settings.aiDataSharingEnabled,
                    onChanged: (v) {
                      settingsCtrl.setAiDataSharing(v);
                      ref.read(authProvider.notifier).syncAiConsent(v);
                    },
                  ),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(
                      Icons.science_outlined,
                      color: AppColors.warning,
                    ),
                    title: const Text('Demo Preview Mode'),
                    subtitle: const Text(
                      'Off by default. Uses simulated data solely for UI previews.',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: bio.demoModeActive,
                    onChanged: (v) => bioCtrl.setDemoMode(v),
                  ),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history_toggle_off_rounded),
                    title: const Text('Data Retention'),
                    trailing: Text('${settings.dataRetentionDays} days'),
                    onTap: () => _pickMinutes(
                      context,
                      'Data Retention (days)',
                      const [7, 30, 90, 365],
                      (val) =>
                          settingsCtrl.updateDefaults(dataRetentionDays: val),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.danger,
                    ),
                    title: const Text(
                      'Delete Session History',
                      style: TextStyle(color: AppColors.danger),
                    ),
                    onTap: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: AppColors.backgroundSecondary,
                          title: const Text('Delete All History?'),
                          content: const Text(
                            'This permanently removes stored focus sessions, biometric readings, AI insights, and chat logs on this device.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.danger,
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await settingsCtrl.deleteAllUserHistory();
                        ref.read(aiCoachProvider.notifier).clearHistory();
                        ref.invalidate(focusHistoryProvider);
                        ref.invalidate(analyticsSummaryProvider);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Session history deleted.'),
                            ),
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const _SectionHeader('About'),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'FocusFlow AI v${AppConstants.appVersion}',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Built for the Presage SmartSpectra SDK Challenge – Round Two. '
                    'Contactless physiological monitoring powered by Presage Technologies SmartSpectra SDK.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  SizedBox(height: 12),
                  NonMedicalDisclaimer(text: AppConstants.nonMedicalNotice),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _pickMinutes(
    BuildContext context,
    String title,
    List<int> options,
    ValueChanged<int> onPick,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.backgroundSecondary,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
            ),
            for (final opt in options)
              ListTile(
                title: Text('$opt'),
                onTap: () {
                  onPick(opt);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showEditProfileDialog(
    BuildContext context,
    String currentName,
    String currentEmail,
    void Function(String name, String email) onSave,
  ) {
    final nameCtrl = TextEditingController(text: currentName);
    final emailCtrl = TextEditingController(text: currentEmail);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.backgroundSecondary,
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Display Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: 'Email (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              onSave(nameCtrl.text, emailCtrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: AppColors.textMuted,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}
