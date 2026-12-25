import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../data/demo_biometric_datasource.dart';
import '../data/smartspectra_platform_datasource.dart';
import '../domain/biometric_models.dart';

final smartSpectraDatasourceProvider = Provider<SmartSpectraPlatformDatasource>(
  (ref) => SmartSpectraPlatformDatasource(),
);

final biometricControllerProvider =
    StateNotifierProvider<BiometricController, BiometricSnapshot>(
  (ref) => BiometricController(ref.read(smartSpectraDatasourceProvider)),
);

/// Manages live biometric streaming, permission checks, persistence, and
/// explicit opt-in Demo Mode isolation.
class BiometricController extends StateNotifier<BiometricSnapshot> {
  BiometricController(this._datasource) : super(const BiometricSnapshot()) {
    _bootstrap();
  }

  final SmartSpectraPlatformDatasource _datasource;
  final DemoBiometricDatasource _demoDatasource = DemoBiometricDatasource();
  final _uuid = const Uuid();

  StreamSubscription<Map<String, dynamic>>? _sdkSubscription;
  StreamSubscription<BiometricReading>? _demoSubscription;
  String? _activeSessionId;

  // Retain last valid event-driven metrics (SmartSpectra pulse/breathing lists can emit null between cycles).
  double? _lastPulse;
  double? _lastBreathing;
  double? _lastHrvRmssd;
  double? _lastHrvSdnn;
  String? _latestValidationCode;

  Future<void> _bootstrap() async {
    final perm = await Permission.camera.status;
    final caps = await _datasource.getCapabilities();
    if (!mounted) return;
    state = state.copyWith(
      cameraPermissionGranted: perm.isGranted,
      capabilities: caps,
      status: caps.sdkAvailable
          ? SdkProcessingStatus.idle
          : SdkProcessingStatus.unavailable,
    );
    _attachSdkListener();
  }

  void setActiveSessionId(String? sessionId) {
    _activeSessionId = sessionId;
  }

  Future<void> refreshPermissionStatus() async {
    final perm = await Permission.camera.status;
    if (!mounted) return;
    state = state.copyWith(cameraPermissionGranted: perm.isGranted);
  }

  Future<bool> requestCameraPermission() async {
    final status = await Permission.camera.request();
    final granted = status.isGranted;
    if (!mounted) return granted;
    state = state.copyWith(
      cameraPermissionGranted: granted,
      clearError: granted,
      errorMessage: granted
          ? null
          : 'Camera permission is required for live SmartSpectra monitoring.',
    );
    return granted;
  }

  Future<void> startMonitoring({bool enableDemo = false}) async {
    if (enableDemo || state.demoModeActive) {
      await _startDemo();
      return;
    }

    await refreshPermissionStatus();
    if (!state.cameraPermissionGranted) {
      state = state.copyWith(
        status: SdkProcessingStatus.error,
        errorCode: 'CAMERA_PERMISSION_DENIED',
        errorMessage:
            'Camera permission denied. Grant permission in Settings or continue without biometric monitoring.',
      );
      return;
    }

    if (!state.capabilities.sdkAvailable) {
      state = state.copyWith(
        status: SdkProcessingStatus.unavailable,
        errorCode: 'SDK_UNAVAILABLE',
        errorMessage:
            'Native SmartSpectra Android SDK is unavailable on this platform or build.',
      );
      return;
    }

    state = state.copyWith(
      status: SdkProcessingStatus.starting,
      clearError: true,
    );

    final init = await _datasource.initialize();
    if (!init.initialized) {
      state = state.copyWith(
        status: SdkProcessingStatus.error,
        errorCode: 'UNCONFIGURED_CREDENTIALS',
        errorMessage:
            'Presage API key or OAuth config not set. See docs/SMARTSPECTRA_INTEGRATION.md.',
      );
      return;
    }

    final started = await _datasource.startMonitoring();
    if (!started && mounted) {
      state = state.copyWith(
        status: SdkProcessingStatus.error,
        errorCode: 'START_FAILED',
        errorMessage: 'Failed to start SmartSpectra camera pipeline.',
      );
    }
  }

  Future<void> pauseMonitoring() async {
    if (state.demoModeActive) {
      await _demoSubscription?.cancel();
      _demoSubscription = null;
      _demoDatasource.stop();
      state = state.copyWith(status: SdkProcessingStatus.idle);
      return;
    }
    await _datasource.pauseMonitoring();
    state = state.copyWith(status: SdkProcessingStatus.idle);
  }

  Future<void> stopMonitoring() async {
    await _demoSubscription?.cancel();
    _demoSubscription = null;
    _demoDatasource.stop();
    await _datasource.stopMonitoring();
    state = state.copyWith(status: SdkProcessingStatus.idle);
  }

  Future<void> setDemoMode(bool enabled) async {
    if (enabled == state.demoModeActive) return;
    await stopMonitoring();
    _lastPulse = null;
    _lastBreathing = null;
    _lastHrvRmssd = null;
    _lastHrvSdnn = null;
    state = state.copyWith(
      demoModeActive: enabled,
      recentReadings: const [],
      clearError: true,
      status: SdkProcessingStatus.idle,
    );
    if (enabled) {
      await _startDemo();
    }
  }

  Future<void> _startDemo() async {
    await _demoSubscription?.cancel();
    state = state.copyWith(
      demoModeActive: true,
      status: SdkProcessingStatus.running,
      validationCode: 'kOk',
      validationMessage: 'Simulated preview stream active (Demo Mode).',
      clearError: true,
    );
    _demoSubscription = _demoDatasource
        .start(sessionId: _activeSessionId)
        .listen(_recordReading);
  }

  void _attachSdkListener() {
    _sdkSubscription?.cancel();
    _sdkSubscription = _datasource.events.listen(
      _handleSdkEvent,
      onError: (Object err) {
        if (!mounted) return;
        state = state.copyWith(
          status: SdkProcessingStatus.error,
          errorMessage: err.toString(),
        );
      },
    );
  }

  void _handleSdkEvent(Map<String, dynamic> event) {
    if (!mounted || state.demoModeActive) return;
    final type = event['type'] as String?;

    switch (type) {
      case 'processingStatus':
        final raw = (event['status'] as String?) ?? 'idle';
        state = state.copyWith(status: _parseStatus(raw));
        break;
      case 'validationStatus':
        final code = event['code'] as String?;
        final message = event['message'] as String?;
        _latestValidationCode = code;
        state = state.copyWith(
          validationCode: code,
          validationMessage: message,
        );
        break;
      case 'error':
        state = state.copyWith(
          status: SdkProcessingStatus.error,
          errorCode: event['code'] as String?,
          errorMessage: event['message'] as String?,
        );
        break;
      case 'metrics':
        final newPulse = (event['pulse'] as num?)?.toDouble();
        final newBreathing = (event['breathingRate'] as num?)?.toDouble();
        final newHrvRmssd = (event['hrvRmssd'] as num?)?.toDouble();
        final newHrvSdnn = (event['hrvSdnn'] as num?)?.toDouble();
        final hrvStable = event['hrvStable'] == true;
        final pulseStable = event['pulseStable'] == true;
        final breathingStable = event['breathingStable'] == true;
        final confidence = (event['pulseConfidence'] as num?)?.toDouble() ??
            (event['breathingConfidence'] as num?)?.toDouble();

        // Retain last valid event-driven value per official SmartSpectra guidance.
        if (newPulse != null && newPulse > 0) _lastPulse = newPulse;
        if (newBreathing != null && newBreathing > 0) {
          _lastBreathing = newBreathing;
        }
        if (hrvStable && newHrvRmssd != null && newHrvRmssd > 0) {
          _lastHrvRmssd = newHrvRmssd;
          _lastHrvSdnn = newHrvSdnn;
        }

        final tsMs = (event['timestamp'] as num?)?.toInt();
        final timestamp = tsMs != null
            ? DateTime.fromMillisecondsSinceEpoch(tsMs)
            : DateTime.now();

        final stable = pulseStable || breathingStable || hrvStable;
        final quality = deriveSignalQuality(
          confidence: confidence,
          isStable: stable,
          validationCode: _latestValidationCode,
        );

        final reading = BiometricReading(
          id: _uuid.v4(),
          sessionId: _activeSessionId,
          timestamp: timestamp,
          pulse: _lastPulse,
          breathingRate: _lastBreathing,
          hrvRmssd: _lastHrvRmssd,
          hrvSdnn: _lastHrvSdnn,
          signalQuality: quality,
          confidence: confidence,
          isStable: stable,
          isDemo: false,
        );

        _recordReading(reading);
        break;
    }
  }

  void _recordReading(BiometricReading reading) {
    if (!mounted) return;
    final updated = [...state.recentReadings, reading];
    final trimmed = updated.length > 180
        ? updated.sublist(updated.length - 180)
        : updated;
    state = state.copyWith(
      latestReading: reading,
      lastUpdated: reading.timestamp,
      recentReadings: trimmed,
      clearError: true,
    );

    // Persist reading asynchronously (no raw video/images ever stored).
    unawaited(_persistReading(reading));
  }

  Future<void> _persistReading(BiometricReading reading) async {
    if (!reading.hasAnyMetric) return;
    try {
      final db = await AppDatabase.instance.database;
      await db.insert('biometric_readings', reading.toMap());
    } catch (_) {
      // Ignore SQLite errors on non-mobile test hosts gracefully.
    }
  }

  SdkProcessingStatus _parseStatus(String raw) {
    switch (raw.toLowerCase()) {
      case 'starting':
        return SdkProcessingStatus.starting;
      case 'running':
        return SdkProcessingStatus.running;
      case 'stopping':
        return SdkProcessingStatus.stopping;
      case 'error':
        return SdkProcessingStatus.error;
      default:
        return SdkProcessingStatus.idle;
    }
  }

  @override
  void dispose() {
    _sdkSubscription?.cancel();
    _demoSubscription?.cancel();
    _demoDatasource.stop();
    super.dispose();
  }
}
