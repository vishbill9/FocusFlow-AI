import 'dart:async';

import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../domain/biometric_models.dart';

/// Platform-channel datasource communicating with the native Kotlin SmartSpectra bridge.
/// Never invents biometric readings — emits only genuine SDK events.
class SmartSpectraPlatformDatasource {
  SmartSpectraPlatformDatasource({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methods = methodChannel ??
            const MethodChannel(AppConstants.smartSpectraMethodChannel),
        _events = eventChannel ??
            const EventChannel(AppConstants.smartSpectraEventChannel);

  final MethodChannel _methods;
  final EventChannel _events;

  Stream<Map<String, dynamic>>? _broadcastStream;

  Stream<Map<String, dynamic>> get events {
    _broadcastStream ??= _events.receiveBroadcastStream().map((raw) {
      if (raw is Map) {
        return raw.map((k, v) => MapEntry(k.toString(), v));
      }
      return <String, dynamic>{};
    }).asBroadcastStream();
    return _broadcastStream!;
  }

  Future<SmartSpectraCapabilities> getCapabilities() async {
    try {
      final result = await _methods.invokeMapMethod<String, dynamic>(
        'getCapabilities',
      );
      if (result == null) return const SmartSpectraCapabilities.unavailable();
      return SmartSpectraCapabilities(
        sdkAvailable: result['sdkAvailable'] == true,
        configured: result['configured'] == true,
        authMode: (result['authMode'] as String?) ?? 'unconfigured',
        supportsPulse: result['supportsPulse'] == true,
        supportsBreathing: result['supportsBreathing'] == true,
        supportsHrv: result['supportsHrv'] == true,
        minSdk: (result['minSdk'] as num?)?.toInt() ?? 28,
      );
    } on MissingPluginException {
      return const SmartSpectraCapabilities.unavailable();
    } on PlatformException {
      return const SmartSpectraCapabilities.unavailable();
    }
  }

  Future<({bool initialized, String mode})> initialize({
    bool useOAuth = false,
  }) async {
    try {
      final result = await _methods.invokeMapMethod<String, dynamic>(
        'initialize',
        {'useOAuth': useOAuth},
      );
      return (
        initialized: result?['initialized'] == true,
        mode: (result?['mode'] as String?) ?? 'unconfigured',
      );
    } on MissingPluginException {
      return (initialized: false, mode: 'unavailable');
    } on PlatformException {
      return (initialized: false, mode: 'error');
    }
  }

  Future<bool> startMonitoring() async {
    try {
      return (await _methods.invokeMethod<bool>('startMonitoring')) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> pauseMonitoring() async {
    try {
      return (await _methods.invokeMethod<bool>('pauseMonitoring')) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> stopMonitoring() async {
    try {
      return (await _methods.invokeMethod<bool>('stopMonitoring')) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
