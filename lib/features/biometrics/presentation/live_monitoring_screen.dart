import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/focusflow_widgets.dart';
import '../../biometrics/domain/biometric_models.dart';
import '../../biometrics/presentation/biometric_controller.dart';

/// SCREEN 05 – Live Monitoring
class LiveMonitoringScreen extends ConsumerWidget {
  const LiveMonitoringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bio = ref.watch(biometricControllerProvider);
    final controller = ref.read(biometricControllerProvider.notifier);
    final reading = bio.latestReading;
    final isRunning = bio.status == SdkProcessingStatus.running ||
        bio.status == SdkProcessingStatus.starting;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Monitoring'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: StatusPill(
              label: bio.userFacingStateLabel,
              color: bio.demoModeActive
                  ? AppColors.warning
                  : isRunning
                      ? AppColors.success
                      : AppColors.textSecondary,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (bio.demoModeActive)
              DemoModeBanner(onDisable: () => controller.setDemoMode(false)),
            // Status row
            Row(
              children: [
                Expanded(
                  child: StatusPill(
                    label: bio.capabilities.sdkAvailable
                        ? (bio.capabilities.configured
                            ? 'SDK Ready (${bio.capabilities.authMode})'
                            : 'SDK Credentials Needed')
                        : 'SDK Unavailable',
                    icon: Icons.sensors_rounded,
                    color: bio.capabilities.configured
                        ? AppColors.accentSecondary
                        : AppColors.warning,
                  ),
                ),
                const SizedBox(width: 8),
                StatusPill(
                  label: bio.cameraPermissionGranted
                      ? 'Camera Granted'
                      : 'Camera Denied',
                  icon: bio.cameraPermissionGranted
                      ? Icons.videocam_rounded
                      : Icons.videocam_off_rounded,
                  color: bio.cameraPermissionGranted
                      ? AppColors.success
                      : AppColors.danger,
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Camera preview with positioning guide
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Container(
                height: 300,
                decoration: BoxDecoration(
                  color: AppColors.backgroundSecondary,
                  border: Border.all(color: AppColors.borderSubtle),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (!kIsWeb &&
                        Platform.isAndroid &&
                        bio.cameraPermissionGranted &&
                        bio.capabilities.sdkAvailable &&
                        !bio.demoModeActive)
                      const AndroidView(
                        viewType: AppConstants.smartSpectraPreviewViewType,
                        creationParamsCodec: StandardMessageCodec(),
                      )
                    else
                      _PreviewPlaceholder(bio: bio),
                    // Positioning oval overlay
                    Center(
                      child: Container(
                        width: 170,
                        height: 220,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(110),
                          border: Border.all(
                            color: (bio.signalQuality.isUsable
                                    ? AppColors.success
                                    : AppColors.accentSecondary)
                                .withValues(alpha: 0.75),
                            width: 2.2,
                          ),
                        ),
                      ),
                    ),
                    // Guidance footer
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          bio.validationMessage ??
                              'Face even lighting, center your face in the oval, and keep upper chest visible.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (bio.errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.danger,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        bio.errorMessage!,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            // Metrics grid
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'Pulse Rate',
                    value: Formatters.formatMetric(reading?.pulse),
                    unit: 'BPM',
                    icon: Icons.favorite_rounded,
                    accentColor: AppColors.danger,
                    subtitle: reading?.pulse != null
                        ? (reading!.isDemo ? 'Simulated' : 'SmartSpectra')
                        : 'Awaiting reading',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MetricTile(
                    label: 'Breathing Rate',
                    value: Formatters.formatMetric(
                      reading?.breathingRate,
                      decimals: 1,
                    ),
                    unit: 'br/min',
                    icon: Icons.air_rounded,
                    accentColor: AppColors.accentSecondary,
                    subtitle: reading?.breathingRate != null
                        ? (reading!.isDemo ? 'Simulated' : 'SmartSpectra')
                        : 'Awaiting reading',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'HRV (RMSSD)',
                    value: Formatters.formatMetric(reading?.hrvRmssd),
                    unit: 'ms',
                    icon: Icons.graphic_eq_rounded,
                    accentColor: AppColors.accentPrimary,
                    subtitle: reading?.hrvRmssd != null
                        ? 'Stable window'
                        : 'Shown when SDK stable',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MetricTile(
                    label: 'Signal Quality',
                    value: bio.signalQuality.label,
                    unit: '',
                    icon: Icons.signal_cellular_alt_rounded,
                    accentColor: bio.signalQuality.isUsable
                        ? AppColors.success
                        : AppColors.warning,
                    subtitle: reading?.confidence != null
                        ? 'Confidence ${(reading!.confidence! * 100).round()}%'
                        : 'No confidence yet',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            // Controls
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: GradientButton(
                    label: isRunning ? 'Monitoring Active' : 'Start Monitoring',
                    icon: isRunning
                        ? Icons.sensors_rounded
                        : Icons.play_arrow_rounded,
                    onPressed: isRunning
                        ? null
                        : () async {
                            if (!bio.cameraPermissionGranted &&
                                !bio.demoModeActive) {
                              final granted =
                                  await controller.requestCameraPermission();
                              if (!granted) return;
                            }
                            await controller.startMonitoring();
                          },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        isRunning ? () => controller.pauseMonitoring() : null,
                    icon: const Icon(Icons.pause_rounded, size: 18),
                    label: const Text('Pause'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => controller.stopMonitoring(),
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('Stop Monitoring'),
                  ),
                ),
                if (!bio.cameraPermissionGranted) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => controller.requestCameraPermission(),
                      icon: const Icon(Icons.lock_open_rounded, size: 18),
                      label: const Text('Allow Camera'),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            const NonMedicalDisclaimer(),
          ],
        ),
      ),
    );
  }
}

class _PreviewPlaceholder extends StatelessWidget {
  const _PreviewPlaceholder({required this.bio});

  final BiometricSnapshot bio;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final String heading;
    final String detail;

    if (bio.demoModeActive) {
      icon = Icons.science_outlined;
      heading = 'Demo Preview Mode';
      detail = 'Camera bypassed. Showing simulated signals for UI evaluation.';
    } else if (!bio.cameraPermissionGranted) {
      icon = Icons.videocam_off_outlined;
      heading = 'Camera Permission Required';
      detail = 'Grant camera access to activate on-device SmartSpectra sensing.';
    } else {
      icon = Icons.camera_front_outlined;
      heading = 'Camera Unavailable on This Host';
      detail = 'Run on a physical arm64 Android device (API 28+) with Presage credentials configured.';
    }

    return Container(
      color: AppColors.backgroundSecondary,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 42, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            heading,
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
