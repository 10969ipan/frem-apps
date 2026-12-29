import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/curve_lut.dart';
import 'package:frem/core/engine/histogram_analyzer.dart';
import 'package:frem/core/engine/subject_mask_engine.dart';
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

  group('SubjectMaskEngine', () {
    test('separates dark center subject from uniform bright studio background', () {
      const size = SubjectMaskEngine.maskSize;
      final rgba = Uint8List(size * size * 4);
      final x0 = (size * 0.30).round();
      final x1 = (size * 0.70).round();
      final y0 = (size * 0.22).round();
      final y1 = (size * 0.82).round();
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          final isSubject = x >= x0 && x <= x1 && y >= y0 && y <= y1;
          final v = isSubject ? 25 : 235;
          final o = (y * size + x) * 4;
          rgba[o] = v;
          rgba[o + 1] = v;
          rgba[o + 2] = v;
          rgba[o + 3] = 255;
        }
      }

      final matte = SubjectMaskEngine.computeBaseMatte(rgba);
      // Corner should be background (~0), center should be foreground (~255)
      expect(matte[4 * size + 4], lessThan(30));
      expect(matte[(size ~/ 2) * size + (size ~/ 2)], greaterThan(220));

      // Manual restore brush stroke on corner restores foreground
      final restored = SubjectMaskEngine.applyBrushStrokes(
        matte,
        const [MaskBrushStroke(x: 0.05, y: 0.05, radius: 0.08, restore: true)],
      );
      final cx = (0.05 * size).round();
      expect(restored[cx * size + cx], greaterThan(180));
    });
  });
}
