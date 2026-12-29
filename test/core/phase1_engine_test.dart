import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/curve_lut.dart';
import 'package:frem/core/engine/histogram_analyzer.dart';
import 'package:frem/core/models/edit_config.dart';

void main() {
  group('ToneCurveLut', () {
    test('identity curve maps 0..1 linearly', () {
      final lut = ToneCurveLut.buildLut256(LightAdjustment.defaultCurve);
      expect(lut[0], 0);
      expect(lut[128], inInclusiveRange(127, 129));
      expect(lut[255], 255);
    });

    test('lifted midtone curve increases mid-gray output smoothly', () {
      const lifted = [
        CurvePoint(0.0, 0.0),
        CurvePoint(0.5, 0.72),
        CurvePoint(1.0, 1.0),
      ];
      final samples = ToneCurveLut.sample16(lifted);
      expect(samples.length, 16);
      expect(samples[8], greaterThan(0.65));
      for (var i = 1; i < samples.length; i++) {
        expect(samples[i], greaterThanOrEqualTo(samples[i - 1]));
      }
    });
  });

  group('HistogramAnalyzer', () {
    test('computes accurate RGB histogram bins and Auto-Light lifts dark frames', () {
      // 16 dark gray pixels (RGB = 40, 40, 40)
      final darkProxy = Uint8List(16 * 4);
      for (var i = 0; i < darkProxy.length; i += 4) {
        darkProxy[i] = 40;
        darkProxy[i + 1] = 40;
        darkProxy[i + 2] = 40;
        darkProxy[i + 3] = 255;
      }

      final hist = HistogramAnalyzer.computeFromRgbaProxy(
        darkProxy,
        const EditConfig(preset: PresetAdjustment(presetId: 'natural')),
      );
      expect(hist.red[40], 16);
      expect(hist.luma[40], 16);

      final autoLight = HistogramAnalyzer.computeAutoLight(
        darkProxy,
        const LightAdjustment(),
      );
      expect(autoLight.exposureEv, greaterThan(0.0));
      expect(autoLight.shadows, greaterThan(0.0));
    });
  });

  group('EditConfig JSON persistence', () {
    test('serializes and restores all Phase 1 adjustments cleanly', () {
      const original = EditConfig(
        light: LightAdjustment(
          exposureEv: 0.45,
          contrast: 18,
          highlights: -25,
          shadows: 30,
        ),
        color: ColorAdjustment(
          temperatureK: 6100,
          vibrance: 22,
          hsl: {
            HslColorBand.blue: HslChannelAdjustment(
              hue: -12,
              saturation: 24,
              luminance: -8,
            ),
          },
        ),
        lens: LensAdjustment(
          horizonDegrees: -2.5,
          lensDistortionEnabled: true,
          chromaticAberrationFix: true,
        ),
        preset: PresetAdjustment(presetId: 'noir', intensity: 0.75),
        backgroundRemoval: BackgroundRemovalAdjustment(
          mode: BackgroundReplacementMode.transparent,
          edgeSmoothness: 0.28,
        ),
      );

      final restored = EditConfig.fromJson(original.toJson());
      expect(restored.light.exposureEv, 0.45);
      expect(restored.light.highlights, -25);
      expect(restored.color.temperatureK, 6100);
      expect(restored.color.channelFor(HslColorBand.blue).saturation, 24);
      expect(restored.lens.horizonDegrees, -2.5);
      expect(restored.lens.lensDistortionEnabled, isTrue);
      expect(restored.preset.presetId, 'noir');
      expect(restored.backgroundRemoval.mode, BackgroundReplacementMode.transparent);
    });
  });
}
