import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/focusflow_widgets.dart';
import '../../biometrics/presentation/biometric_controller.dart';
import '../../settings/presentation/settings_controller.dart';

/// SCREEN 03 – Permissions and Consent
class PermissionsConsentScreen extends ConsumerStatefulWidget {
  const PermissionsConsentScreen({super.key});

  @override
  ConsumerState<PermissionsConsentScreen> createState() =>
      _PermissionsConsentScreenState();
}

class _PermissionsConsentScreenState
    extends ConsumerState<PermissionsConsentScreen> {
  bool _privacyAccepted = false;
  bool _aiSharingAccepted = false;
  bool _isSubmitting = false;

  Future<void> _setupCameraAndContinue() async {
    if (!_privacyAccepted) return;
    setState(() => _isSubmitting = true);
    final granted =
        await ref.read(biometricControllerProvider.notifier).requestCameraPermission();
    await ref.read(settingsProvider.notifier).saveConsent(
          biometricGranted: granted,
          aiSharingGranted: _aiSharingAccepted,
        );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    context.go('/home');
  }

  Future<void> _continueWithoutBiometrics() async {
    await ref.read(settingsProvider.notifier).saveConsent(
          biometricGranted: false,
          aiSharingGranted: _aiSharingAccepted,
        );
    if (!mounted) return;
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & Permissions')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'You stay in full control of your camera and data.',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'FocusFlow AI never activates the camera without explicit permission and never sends video or facial images to external services.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  _DisclosureRow(
                    icon: Icons.videocam_outlined,
                    color: AppColors.accentSecondary,
                    title: 'Camera Access (Optional)',
                    detail:
                        'Used solely by Presage SmartSpectra SDK on-device to estimate pulse, breathing rate, and HRV (when supported). Raw video is never saved.',
                  ),
                  SizedBox(height: 16),
                  _DisclosureRow(
                    icon: Icons.storage_outlined,
                    color: AppColors.accentPrimary,
                    title: 'Local SQLite Storage',
                    detail:
                        'Stores session durations, breaks, signal quality, and optional structured readings on your device. You can delete all history in Settings.',
                  ),
                  SizedBox(height: 16),
                  _DisclosureRow(
                    icon: Icons.cloud_outlined,
                    color: AppColors.warning,
                    title: 'FocusFlow AI coach (optional)',
                    detail:
                        'Only if you opt in below and sign in, session totals (duration, breaks, signal quality, average pulse and breathing) go to the FocusFlow server, which asks an AI model for tips. Never video.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const NonMedicalDisclaimer(text: AppConstants.nonMedicalNotice),
            const SizedBox(height: 18),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Column(
                children: [
                  CheckboxListTile(
                    value: _privacyAccepted,
                    onChanged: (v) =>
                        setState(() => _privacyAccepted = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.accentPrimary,
                    title: const Text(
                      'I have read and accept the Privacy Policy & data disclosures.',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  CheckboxListTile(
                    value: _aiSharingAccepted,
                    onChanged: (v) =>
                        setState(() => _aiSharingAccepted = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.accentSecondary,
                    title: const Text(
                      'Optional: Send session totals (never video) to the FocusFlow AI coach.',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            GradientButton(
              label: 'Start Camera Setup',
              icon: Icons.camera_alt_outlined,
              isLoading: _isSubmitting,
              onPressed: _privacyAccepted ? _setupCameraAndContinue : null,
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _continueWithoutBiometrics,
              child: const Text('Continue Without Biometric Monitoring'),
            ),
            const SizedBox(height: 8),
            const Text(
              'You can grant or revoke camera and AI permissions anytime in Settings.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _DisclosureRow extends StatelessWidget {
  const _DisclosureRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(detail, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
