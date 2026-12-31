import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/grading_tint.dart';
import 'package:frem/core/models/edit_config.dart';

void main() {
  test('grading keeps fractional hues and wraps the wheel', () {
    for (final hue in [-329.94, 30.06, 390.06]) {
      final tint = gradingTint(hue, 125, active: true);
      expect(tint.rgb.$1, 1);
      expect(tint.rgb.$2, closeTo(.501, 1e-10));
      expect(tint.rgb.$3, 0);
      expect(tint.saturation, 1);
    }
  });

  test('all three tints respect the same activation threshold', () {
    const low = ColorGradingAdjustment(
      shadowSat: .5,
      midtoneSat: .4,
      highlightSat: .3,
    );
    expect(low.isActive, isFalse);
    for (final sat in [low.shadowSat, low.midtoneSat, low.highlightSat]) {
      expect(gradingTint(0, sat, active: low.isActive).saturation, 0);
    }
    final active = low.copyWith(highlightSat: .51);
    expect(
      gradingTint(240, active.shadowSat, active: active.isActive).saturation,
      .005,
    );
  });
}
