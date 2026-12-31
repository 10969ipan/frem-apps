import 'dart:math' as math;
import 'dart:typed_data';

import '../models/edit_config.dart';
import 'curve_lut.dart';
import 'frem_engine_bridge.dart';
import 'native_ffi_engine.dart';

/// Fast entry-level RGB histogram and photographic Auto-Light calculator.
///
/// Operates on a tiny downsampled RGBA proxy (`<= 96x96`, < 10K pixels)
/// so live histogram updates finish in `< 1.5 ms` without blocking 60 fps UI.
abstract final class HistogramAnalyzer {
  static HistogramData computeFromRgbaProxy(
    Uint8List rgbaBytes,
    EditConfig config, {
    int stride = 1,
  }) {
    assert(stride > 0);
    final rBins = List<int>.filled(256, 0);
    final gBins = List<int>.filled(256, 0);
    final bBins = List<int>.filled(256, 0);
    final lBins = List<int>.filled(256, 0);

    final showOriginal = config.showOriginal;
    final expMul = math.pow(2.0, config.light.exposureEv).toDouble();
    final tempNorm = ((config.color.temperatureK - 5400) / 3600.0).clamp(-1.0, 1.0);
    final contrastFactor = 1.0 + (config.light.contrast / 100.0) * 0.65;
    final shadows = config.light.shadows / 100.0;
    final highlights = config.light.highlights / 100.0;
    final sat = config.color.saturation / 100.0;
    final vib = config.color.vibrance / 100.0;

    final masterLut = ToneCurveLut.buildLut256(config.light.curvePoints);
    final redBias = ToneCurveLut.sampleChannelBias4(config.light.redCurvePoints);
    final greenBias = ToneCurveLut.sampleChannelBias4(config.light.greenCurvePoints);
    final blueBias = ToneCurveLut.sampleChannelBias4(config.light.blueCurvePoints);
    final presetIdx = config.preset.resolvedShaderIndex;
    final presetInt = config.preset.intensity.clamp(0.0, 1.0);

    for (var i = 0; i + 3 < rgbaBytes.length; i += 4 * stride) {
      var r = rgbaBytes[i] / 255.0;
      var g = rgbaBytes[i + 1] / 255.0;
      var b = rgbaBytes[i + 2] / 255.0;

      if (!showOriginal) {
        r *= expMul * (1.0 + tempNorm * 0.18);
        g *= expMul;
        b *= expMul * (1.0 - tempNorm * 0.18);

        final cLum = (0.2126 * r + 0.7152 * g + 0.0722 * b).clamp(0.0, 1.0);
        final shW = (1.0 - cLum) * (1.0 - cLum);
        final hiW = cLum * cLum;
        r += r * (shadows * 0.55 * shW) + (1.0 - r) * (highlights * 0.40 * hiW);
        g += g * (shadows * 0.55 * shW) + (1.0 - g) * (highlights * 0.40 * hiW);
        b += b * (shadows * 0.55 * shW) + (1.0 - b) * (highlights * 0.40 * hiW);

        r = ((r - 0.5) * contrastFactor + 0.5).clamp(0.0, 1.0);
        g = ((g - 0.5) * contrastFactor + 0.5).clamp(0.0, 1.0);
        b = ((b - 0.5) * contrastFactor + 0.5).clamp(0.0, 1.0);

        // Curves
        r = (masterLut[(r * 255).round()] / 255.0 + _sampleBias(r, redBias))
            .clamp(0.0, 1.0);
        g = (masterLut[(g * 255).round()] / 255.0 + _sampleBias(g, greenBias))
            .clamp(0.0, 1.0);
        b = (masterLut[(b * 255).round()] / 255.0 + _sampleBias(b, blueBias))
            .clamp(0.0, 1.0);

        // Saturation / Vibrance
        final lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        final maxC = math.max(r, math.max(g, b));
        final minC = math.min(r, math.min(g, b));
        final factor = math.max(0.0, 1.0 + sat + vib * (1.0 - (maxC - minC)));
        r = (lum + (r - lum) * factor).clamp(0.0, 1.0);
        g = (lum + (g - lum) * factor).clamp(0.0, 1.0);
        b = (lum + (b - lum) * factor).clamp(0.0, 1.0);

        // Preset look
        if (presetIdx > 0 && presetInt > 0.0) {
          final p = _applyPreset(r, g, b, presetIdx);
          r = r + (p.$1 - r) * presetInt;
          g = g + (p.$2 - g) * presetInt;
          b = b + (p.$3 - b) * presetInt;
        }
      }

      final ri = (r.clamp(0.0, 1.0) * 255).round();
      final gi = (g.clamp(0.0, 1.0) * 255).round();
      final bi = (b.clamp(0.0, 1.0) * 255).round();
      final li = ((0.2126 * ri + 0.7152 * gi + 0.0722 * bi).round()).clamp(0, 255);

      rBins[ri]++;
      gBins[gi]++;
      bBins[bi]++;
      lBins[li]++;
    }

    return HistogramData(red: rBins, green: gBins, blue: bBins, luma: lBins);
  }

  /// Zero-ML photographic Auto-Light estimation via luminance percentiles.
  static LightAdjustment computeAutoLight(
    Uint8List rgbaBytes,
    LightAdjustment current,
  ) {
    if (rgbaBytes.isEmpty) {
      return current.copyWith(
        exposureEv: 0.25,
        contrast: 12,
        highlights: -18,
        shadows: 24,
      );
    }

    final lumaBins = List<int>.filled(256, 0);
    var totalPixels = 0;
    var sumLuma = 0.0;

    for (var i = 0; i + 3 < rgbaBytes.length; i += 4) {
      final l = (0.2126 * rgbaBytes[i] +
              0.7152 * rgbaBytes[i + 1] +
              0.0722 * rgbaBytes[i + 2])
          .round()
          .clamp(0, 255);
      lumaBins[l]++;
      sumLuma += l / 255.0;
      totalPixels++;
    }

    if (totalPixels == 0) return current;

    final meanLuma = sumLuma / totalPixels;
    final p05 = _percentile(lumaBins, totalPixels, 0.05) / 255.0;
    final p95 = _percentile(lumaBins, totalPixels, 0.95) / 255.0;

    // Target mid-key luminance ~0.48
    final targetEv = ((0.48 - meanLuma) * 2.2).clamp(-1.2, 1.2);
    final dynamicRange = (p95 - p05).clamp(0.1, 1.0);
    final targetContrast = ((0.78 - dynamicRange) * 45.0).clamp(-20.0, 35.0);
    final targetHighlights = p95 > 0.86 ? -((p95 - 0.80) * 160.0).clamp(10.0, 45.0) : -8.0;
    final targetShadows = p05 < 0.16 ? ((0.22 - p05) * 180.0).clamp(12.0, 45.0) : 14.0;

    return current.copyWith(
      exposureEv: double.parse(targetEv.toStringAsFixed(2)),
      contrast: targetContrast.roundToDouble(),
      highlights: targetHighlights.roundToDouble(),
      shadows: targetShadows.roundToDouble(),
    );
  }

  /// Zero-ML Auto-Horizon tilt estimator via Sobel dominant edge orientations.
  ///
  /// Returns a corrective rotation in degrees (`-12.0..+12.0`), or `0.0` if
  /// the image is already level or has no strong horizontal/vertical lines.
  static double computeAutoHorizonDegrees(Uint8List rgba96x96) {
    const size = 96;
    if (rgba96x96.length < size * size * 4) return 0.0;

    // Prefer Phase 2 native C++17 implementation on Android/iOS when available
    final nativeDeg = NativeFfiEngine.instance.estimateHorizonDeg(
      rgba96x96,
      size,
      size,
    );
    if (nativeDeg != null) return nativeDeg;

    final luma = Float32List(size * size);
    for (var i = 0; i < size * size; i++) {
      final o = i * 4;
      luma[i] = 0.2126 * rgba96x96[o] +
          0.7152 * rgba96x96[o + 1] +
          0.0722 * rgba96x96[o + 2];
    }

    // Accumulate weighted edge deviations within +-12 degrees of horizontal/vertical
    var weightedSum = 0.0;
    var totalWeight = 0.0;

    for (var y = 1; y < size - 1; y++) {
      for (var x = 1; x < size - 1; x++) {
        final gx = -luma[(y - 1) * size + (x - 1)] +
            luma[(y - 1) * size + (x + 1)] -
            2 * luma[y * size + (x - 1)] +
            2 * luma[y * size + (x + 1)] -
            luma[(y + 1) * size + (x - 1)] +
            luma[(y + 1) * size + (x + 1)];
        final gy = -luma[(y - 1) * size + (x - 1)] -
            2 * luma[(y - 1) * size + x] -
            luma[(y - 1) * size + (x + 1)] +
            luma[(y + 1) * size + (x - 1)] +
            2 * luma[(y + 1) * size + x] +
            luma[(y + 1) * size + (x + 1)];

        final mag = math.sqrt(gx * gx + gy * gy);
        if (mag < 65.0) continue;

        // Edge tangent angle relative to horizontal
        var deg = math.atan2(gy, gx) * 180.0 / math.pi - 90.0;
        while (deg <= -45.0) {
          deg += 90.0;
        }
        while (deg > 45.0) {
          deg -= 90.0;
        }

        if (deg.abs() <= 12.0) {
          weightedSum += deg * mag;
          totalWeight += mag;
        }
      }
    }

    if (totalWeight < 1200.0) return 0.0;
    final correction = -(weightedSum / totalWeight).clamp(-12.0, 12.0);
    if (correction.abs() < 0.35) return 0.0;
    return double.parse(correction.toStringAsFixed(1));
  }

  static int _percentile(List<int> bins, int total, double pct) {
    final threshold = (total * pct).round();
    var acc = 0;
    for (var i = 0; i < 256; i++) {
      acc += bins[i];
      if (acc >= threshold) return i;
    }
    return 255;
  }

  static double _sampleBias(double x, List<double> b) {
    final t = x.clamp(0.0, 1.0) * 3.0;
    if (t < 1.0) return b[0] + (b[1] - b[0]) * t;
    if (t < 2.0) return b[1] + (b[2] - b[1]) * (t - 1.0);
    return b[2] + (b[3] - b[2]) * (t - 2.0);
  }

  static (double, double, double) _applyPreset(
    double r,
    double g,
    double b,
    int idx,
  ) {
    switch (idx) {
      case 1: // Filmic
        final nr = ((r * 1.06 + 0.015) - 0.5) * 1.12 + 0.5;
        final ng = ((g * 1.01) - 0.5) * 1.12 + 0.5;
        final nb = ((b * 0.91 + 0.025) - 0.5) * 1.12 + 0.5;
        return (nr.clamp(0.0, 1.0), ng.clamp(0.0, 1.0), nb.clamp(0.0, 1.0));
      case 2: // Noir
        final m = (((0.32 * r + 0.56 * g + 0.12 * b) - 0.48) * 1.38 + 0.48)
            .clamp(0.0, 1.0);
        return (m, m, m);
      case 3: // Nordic
        final nr = (r * 0.94 + 0.02).clamp(0.0, 1.0);
        final ng = (g * 0.98 + 0.02).clamp(0.0, 1.0);
        final nb = (b * 1.06 + 0.03).clamp(0.0, 1.0);
        return (nr, ng, nb);
      case 4: // Cobalt
        final nr = ((r * 0.96) - 0.5) * 1.16 + 0.5;
        final ng = ((g * 0.99) - 0.5) * 1.16 + 0.5;
        final nb = ((b * 1.10 + 0.015) - 0.5) * 1.16 + 0.5;
        return (nr.clamp(0.0, 1.0), ng.clamp(0.0, 1.0), nb.clamp(0.0, 1.0));
      default:
        return (r, g, b);
    }
  }
}
