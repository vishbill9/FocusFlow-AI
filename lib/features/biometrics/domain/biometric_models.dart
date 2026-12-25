/// Domain models for physiological measurements and SmartSpectra SDK state.
enum SdkProcessingStatus {
  idle,
  starting,
  running,
  stopping,
  error,
  unavailable,
}

enum SignalQuality {
  good,
  fair,
  poor,
  none,
}

extension SignalQualityX on SignalQuality {
  String get label {
    switch (this) {
      case SignalQuality.good:
        return 'Good';
      case SignalQuality.fair:
        return 'Fair';
      case SignalQuality.poor:
        return 'Poor';
      case SignalQuality.none:
        return 'No Signal';
    }
  }

  bool get isUsable => this == SignalQuality.good || this == SignalQuality.fair;
}

class SmartSpectraCapabilities {
  const SmartSpectraCapabilities({
    required this.sdkAvailable,
    required this.configured,
    required this.authMode,
    required this.supportsPulse,
    required this.supportsBreathing,
    required this.supportsHrv,
    required this.minSdk,
  });

  final bool sdkAvailable;
  final bool configured;
  final String authMode;
  final bool supportsPulse;
  final bool supportsBreathing;
  final bool supportsHrv;
  final int minSdk;

  const SmartSpectraCapabilities.unavailable()
      : sdkAvailable = false,
        configured = false,
        authMode = 'unavailable',
        supportsPulse = false,
        supportsBreathing = false,
        supportsHrv = false,
        minSdk = 28;
}

class BiometricReading {
  const BiometricReading({
    required this.id,
    this.sessionId,
    required this.timestamp,
    this.pulse,
    this.breathingRate,
    this.hrvRmssd,
    this.hrvSdnn,
    required this.signalQuality,
    this.confidence,
    this.isStable = false,
    this.isDemo = false,
  });

  final String id;
  final String? sessionId;
  final DateTime timestamp;
  final double? pulse;
  final double? breathingRate;
  final double? hrvRmssd;
  final double? hrvSdnn;
  final SignalQuality signalQuality;
  final double? confidence;
  final bool isStable;
  final bool isDemo;

  bool get hasAnyMetric =>
      pulse != null || breathingRate != null || hrvRmssd != null;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'session_id': sessionId,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'pulse': pulse,
      'breathing_rate': breathingRate,
      'hrv_rmssd': hrvRmssd,
      'hrv_sdnn': hrvSdnn,
      'signal_quality': signalQuality.name,
      'confidence': confidence,
      'is_stable': isStable ? 1 : 0,
      'is_demo': isDemo ? 1 : 0,
    };
  }

  factory BiometricReading.fromMap(Map<String, Object?> map) {
    final qualityRaw = (map['signal_quality'] as String?) ?? 'none';
    final quality = SignalQuality.values.firstWhere(
      (q) => q.name == qualityRaw,
      orElse: () => SignalQuality.none,
    );
    return BiometricReading(
      id: map['id'] as String,
      sessionId: map['session_id'] as String?,
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      pulse: (map['pulse'] as num?)?.toDouble(),
      breathingRate: (map['breathing_rate'] as num?)?.toDouble(),
      hrvRmssd: (map['hrv_rmssd'] as num?)?.toDouble(),
      hrvSdnn: (map['hrv_sdnn'] as num?)?.toDouble(),
      signalQuality: quality,
      confidence: (map['confidence'] as num?)?.toDouble(),
      isStable: (map['is_stable'] as int? ?? 0) == 1,
      isDemo: (map['is_demo'] as int? ?? 0) == 1,
    );
  }
}

class BiometricSnapshot {
  const BiometricSnapshot({
    this.status = SdkProcessingStatus.idle,
    this.validationCode,
    this.validationMessage,
    this.latestReading,
    this.lastUpdated,
    this.errorCode,
    this.errorMessage,
    this.cameraPermissionGranted = false,
    this.demoModeActive = false,
    this.capabilities = const SmartSpectraCapabilities.unavailable(),
    this.recentReadings = const [],
  });

  final SdkProcessingStatus status;
  final String? validationCode;
  final String? validationMessage;
  final BiometricReading? latestReading;
  final DateTime? lastUpdated;
  final String? errorCode;
  final String? errorMessage;
  final bool cameraPermissionGranted;
  final bool demoModeActive;
  final SmartSpectraCapabilities capabilities;
  final List<BiometricReading> recentReadings;

  SignalQuality get signalQuality =>
      latestReading?.signalQuality ?? SignalQuality.none;

  String get userFacingStateLabel {
    if (demoModeActive) return 'Demo Preview';
    if (!cameraPermissionGranted) return 'Permission Needed';
    if (status == SdkProcessingStatus.unavailable) return 'SDK Unavailable';
    if (errorMessage != null && status == SdkProcessingStatus.error) {
      return 'Monitoring Error';
    }
    if (status == SdkProcessingStatus.starting) return 'SDK Initializing';
    if (status == SdkProcessingStatus.running) {
      final code = validationCode ?? '';
      if (code.contains('TooDark') || code.contains('TooBright')) {
        return 'Adjust Lighting';
      }
      if (code.contains('NoFace') || code.contains('NotCentered')) {
        return 'Subject Not Detected';
      }
      if (latestReading?.hasAnyMetric == true &&
          (latestReading?.signalQuality.isUsable ?? false)) {
        return 'Valid Signal';
      }
      return 'Processing...';
    }
    return 'Idle';
  }

  BiometricSnapshot copyWith({
    SdkProcessingStatus? status,
    String? validationCode,
    String? validationMessage,
    BiometricReading? latestReading,
    DateTime? lastUpdated,
    String? errorCode,
    String? errorMessage,
    bool clearError = false,
    bool? cameraPermissionGranted,
    bool? demoModeActive,
    SmartSpectraCapabilities? capabilities,
    List<BiometricReading>? recentReadings,
  }) {
    return BiometricSnapshot(
      status: status ?? this.status,
      validationCode: validationCode ?? this.validationCode,
      validationMessage: validationMessage ?? this.validationMessage,
      latestReading: latestReading ?? this.latestReading,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      cameraPermissionGranted:
          cameraPermissionGranted ?? this.cameraPermissionGranted,
      demoModeActive: demoModeActive ?? this.demoModeActive,
      capabilities: capabilities ?? this.capabilities,
      recentReadings: recentReadings ?? this.recentReadings,
    );
  }
}

/// Computes qualitative signal quality from SDK confidence and validation code.
SignalQuality deriveSignalQuality({
  required double? confidence,
  required bool isStable,
  required String? validationCode,
}) {
  if (validationCode != null &&
      validationCode.isNotEmpty &&
      validationCode != 'kOk' &&
      validationCode != 'OK') {
    return SignalQuality.poor;
  }
  if (confidence == null) {
    return isStable ? SignalQuality.fair : SignalQuality.none;
  }
  if (confidence >= 0.75 && isStable) return SignalQuality.good;
  if (confidence >= 0.45) return SignalQuality.fair;
  return SignalQuality.poor;
}
