import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow_ai/features/biometrics/domain/biometric_models.dart';

void main() {
  test('deriveSignalQuality marks non-kOk validation as poor', () {
    final q = deriveSignalQuality(
      confidence: 0.95,
      isStable: true,
      validationCode: 'kTooDark',
    );
    expect(q, SignalQuality.poor);
  });

  test('deriveSignalQuality marks high confidence stable kOk as good', () {
    final q = deriveSignalQuality(
      confidence: 0.85,
      isStable: true,
      validationCode: 'kOk',
    );
    expect(q, SignalQuality.good);
  });

  test('userFacingStateLabel never claims valid signal when permission denied', () {
    const snap = BiometricSnapshot(
      cameraPermissionGranted: false,
      status: SdkProcessingStatus.running,
    );
    expect(snap.userFacingStateLabel, 'Permission Needed');
  });
}
