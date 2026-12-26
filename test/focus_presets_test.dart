import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow_ai/core/constants/app_constants.dart';

void main() {
  test('focus session presets are 2, 5, 15, 25 and 45 minutes', () {
    expect(AppConstants.focusDurationPresetsMin, [2, 5, 15, 25, 45]);
  });

  test('default focus length is one of the presets', () {
    expect(
      AppConstants.focusDurationPresetsMin,
      contains(AppConstants.defaultFocusMinutes),
    );
  });
}
