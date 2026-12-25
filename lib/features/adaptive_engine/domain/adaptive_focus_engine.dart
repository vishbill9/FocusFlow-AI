import '../../../core/constants/app_constants.dart';
import '../../biometrics/domain/biometric_models.dart';
import 'adaptive_models.dart';
import 'baseline_calculator.dart';

/// Pure Dart rule-based Adaptive Focus Engine.
///
/// Safety guarantees:
/// - Never treats pulse or breathing alone as proof of stress, fatigue, anxiety, or focus.
/// - Never reacts to a single noisy reading (requires sustained valid deviation).
/// - Respects cooldown window to avoid distracting the user.
/// - Never pauses or stops the focus timer automatically.
class AdaptiveFocusEngine {
  AdaptiveFocusEngine({
    this.minBaselineSamples = AppConstants.minBaselineSamples,
    this.consecutiveThreshold = AppConstants.consecutiveDeviationThreshold,
    this.staleAfter = const Duration(seconds: AppConstants.readingStaleSeconds),
    this.cooldown = const Duration(
      minutes: AppConstants.recommendationCooldownMinutes,
    ),
    this.pulseElevationRatio = AppConstants.pulseElevationRatio,
    this.pulseElevationMinDelta = AppConstants.pulseElevationMinDelta,
    this.breathingElevationRatio = AppConstants.breathingElevationRatio,
    this.breathingElevationMinDelta = AppConstants.breathingElevationMinDelta,
  }) : _baselineCalculator = BaselineCalculator(minSamples: minBaselineSamples);

  final int minBaselineSamples;
  final int consecutiveThreshold;
  final Duration staleAfter;
  final Duration cooldown;
  final double pulseElevationRatio;
  final double pulseElevationMinDelta;
  final double breathingElevationRatio;
  final double breathingElevationMinDelta;

  final BaselineCalculator _baselineCalculator;

  AdaptiveRecommendation evaluate({
    required List<BiometricReading> recentReadings,
    required bool biometricAdaptationEnabled,
    required bool isSessionActive,
    DateTime? now,
    DateTime? lastActionableRecommendationAt,
    PersonalBaseline? existingBaseline,
  }) {
    final referenceTime = now ?? DateTime.now();

    if (!biometricAdaptationEnabled) {
      return AdaptiveRecommendation(
        type: AdaptiveActionType.insufficientData,
        title: 'Timer Mode Active',
        message: 'Focus timer is running independently without biometric adaptation.',
        reason: 'Biometric adaptation toggle is off.',
        generatedAt: referenceTime,
      );
    }

    if (recentReadings.isEmpty) {
      return AdaptiveRecommendation(
        type: AdaptiveActionType.insufficientData,
        title: 'Gathering Readings',
        message: 'Position your face in good lighting to enable optional adaptive cues.',
        reason: 'No biometric readings available yet.',
        generatedAt: referenceTime,
      );
    }

    final latest = recentReadings.last;
    final age = referenceTime.difference(latest.timestamp);
    if (age > staleAfter) {
      return AdaptiveRecommendation(
        type: AdaptiveActionType.adjustCamera,
        title: 'Check Camera Positioning',
        message:
            'No recent measurement was received. Confirm your face is centered and well lit, or keep focusing with the timer.',
        reason: 'Latest reading is older than ${staleAfter.inSeconds}s.',
        generatedAt: referenceTime,
        isDemoBased: latest.isDemo,
      );
    }

    if (!latest.signalQuality.isUsable) {
      return AdaptiveRecommendation(
        type: AdaptiveActionType.adjustCamera,
        title: 'Signal Quality Needs Adjustment',
        message:
            'Current camera signal quality is low. Try brighter, even lighting and hold steady for cleaner readings.',
        reason: 'Latest signal quality is ${latest.signalQuality.label}.',
        generatedAt: referenceTime,
        isDemoBased: latest.isDemo,
      );
    }

    // Use earlier valid readings for baseline so sustained elevation doesn't poison its own baseline.
    final baselineSource = existingBaseline ??
        _baselineCalculator.compute(
          recentReadings.length > consecutiveThreshold
              ? recentReadings.sublist(0, recentReadings.length - consecutiveThreshold)
              : recentReadings,
        );

    if (baselineSource == null || !baselineSource.isReady) {
      final usableCount =
          recentReadings.where((r) => r.signalQuality.isUsable).length;
      return AdaptiveRecommendation(
        type: AdaptiveActionType.insufficientData,
        title: 'Calibrating Personal Baseline',
        message:
            'Collected $usableCount of $minBaselineSamples usable readings. Keep going normally.',
        reason: 'Baseline requires at least $minBaselineSamples valid readings.',
        generatedAt: referenceTime,
        isDemoBased: latest.isDemo,
      );
    }

    // Check cooldown so we don't spam suggestions.
    if (lastActionableRecommendationAt != null &&
        referenceTime.difference(lastActionableRecommendationAt) < cooldown) {
      return AdaptiveRecommendation(
        type: AdaptiveActionType.continueSession,
        title: 'Continue Focusing',
        message: 'You are in control of your pace. Pause whenever a break feels helpful.',
        reason: 'Recommendation cooldown window is active.',
        generatedAt: referenceTime,
        isDemoBased: latest.isDemo,
      );
    }

    final window = recentReadings
        .where((r) => r.signalQuality.isUsable)
        .toList();
    if (window.length < consecutiveThreshold) {
      return AdaptiveRecommendation(
        type: AdaptiveActionType.continueSession,
        title: 'Continue Focusing',
        message: 'Readings look steady. Keep working at a comfortable pace.',
        reason: 'Not enough consecutive usable readings to detect sustained change.',
        generatedAt: referenceTime,
        isDemoBased: latest.isDemo,
      );
    }

    final tail = window.sublist(window.length - consecutiveThreshold);

    final sustainedPulseRise = baselineSource.medianPulse != null &&
        tail.every((r) {
          if (r.pulse == null) return false;
          final delta = r.pulse! - baselineSource.medianPulse!;
          final ratio = delta / baselineSource.medianPulse!;
          return delta >= pulseElevationMinDelta && ratio >= pulseElevationRatio;
        });

    final sustainedBreathingRise = baselineSource.medianBreathingRate != null &&
        tail.every((r) {
          if (r.breathingRate == null) return false;
          final delta = r.breathingRate! - baselineSource.medianBreathingRate!;
          final ratio = delta / baselineSource.medianBreathingRate!;
          return delta >= breathingElevationMinDelta &&
              ratio >= breathingElevationRatio;
        });

    if (isSessionActive && sustainedPulseRise && sustainedBreathingRise) {
      return AdaptiveRecommendation(
        type: AdaptiveActionType.offerBreathing,
        title: 'Try a Guided Breathing Pause',
        message:
            'Both pulse and breathing readings stayed above your personal baseline across several samples. A brief 2-minute breathing reset is optional — you can also keep working.',
        reason:
            'Sustained elevation across $consecutiveThreshold valid readings (pulse & breathing). Not a medical assessment.',
        generatedAt: referenceTime,
        isDemoBased: latest.isDemo,
      );
    }

    if (isSessionActive && (sustainedPulseRise || sustainedBreathingRise)) {
      final signalName =
          sustainedPulseRise ? 'pulse rate' : 'breathing rate';
      return AdaptiveRecommendation(
        type: AdaptiveActionType.suggestBreak,
        title: 'Consider a Short Break',
        message:
            'Your $signalName stayed modestly above your session baseline across several valid readings. Stretching or taking water for a few minutes may feel refreshing.',
        reason:
            'Sustained $signalName shift across $consecutiveThreshold valid readings relative to baseline.',
        generatedAt: referenceTime,
        isDemoBased: latest.isDemo,
      );
    }

    return AdaptiveRecommendation(
      type: AdaptiveActionType.continueSession,
      title: 'Continue Focusing',
      message: 'Recent readings are within your usual range for this session.',
      reason: 'No sustained deviation detected relative to personal baseline.',
      generatedAt: referenceTime,
      isDemoBased: latest.isDemo,
    );
  }
}
