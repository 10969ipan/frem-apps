import 'dart:typed_data';

import '../models/edit_config.dart';

/// Monotone Cubic Hermite (Fritsch-Carlson) spline evaluator for smooth,
/// overshoot-free photographic tone curves.
abstract final class ToneCurveLut {
  /// Evaluates the spline at [x] in `0.0..1.0`.
  static double evaluate(List<CurvePoint> rawPoints, double x) {
    if (rawPoints.isEmpty) return x.clamp(0.0, 1.0);
    final pts = List<CurvePoint>.from(rawPoints)
      ..sort((a, b) => a.x.compareTo(b.x));

    if (x <= pts.first.x) return pts.first.y.clamp(0.0, 1.0);
    if (x >= pts.last.x) return pts.last.y.clamp(0.0, 1.0);
    if (pts.length == 2) {
      final t = (x - pts[0].x) / (pts[1].x - pts[0].x).clamp(1e-6, 1.0);
      return (pts[0].y + t * (pts[1].y - pts[0].y)).clamp(0.0, 1.0);
    }

    final n = pts.length;
    final dx = List<double>.filled(n - 1, 0);
    final dy = List<double>.filled(n - 1, 0);
    final m = List<double>.filled(n - 1, 0);

    for (var i = 0; i < n - 1; i++) {
      dx[i] = (pts[i + 1].x - pts[i].x).clamp(1e-5, 1.0);
      dy[i] = pts[i + 1].y - pts[i].y;
      m[i] = dy[i] / dx[i];
    }

    final c1 = List<double>.filled(n, 0);
    c1[0] = m[0];
    c1[n - 1] = m[n - 2];
    for (var i = 1; i < n - 1; i++) {
      if (m[i - 1] * m[i] <= 0) {
        c1[i] = 0;
      } else {
        final w1 = 2 * dx[i] + dx[i - 1];
        final w2 = dx[i] + 2 * dx[i - 1];
        c1[i] = (w1 + w2) / (w1 / m[i - 1] + w2 / m[i]);
      }
    }

    // Locate segment
    var seg = 0;
    for (var i = 0; i < n - 1; i++) {
      if (x >= pts[i].x && x <= pts[i + 1].x) {
        seg = i;
        break;
      }
    }

    final h = dx[seg];
    final t = ((x - pts[seg].x) / h).clamp(0.0, 1.0);
    final t2 = t * t;
    final t3 = t2 * t;

    final h00 = 2 * t3 - 3 * t2 + 1;
    final h10 = t3 - 2 * t2 + t;
    final h01 = -2 * t3 + 3 * t2;
    final h11 = t3 - t2;

    final y = h00 * pts[seg].y +
        h10 * h * c1[seg] +
        h01 * pts[seg + 1].y +
        h11 * h * c1[seg + 1];
    return y.clamp(0.0, 1.0);
  }

  /// Generates 16 evenly spaced LUT samples (`0.0` .. `1.0`) for the GPU shader.
  static List<double> sample16(List<CurvePoint> points) {
    return List<double>.generate(
      16,
      (i) => evaluate(points, i / 15.0),
      growable: false,
    );
  }

  /// Generates 4 offset samples (`y - x`) at `0.15, 0.40, 0.65, 0.90` for R/G/B channel curves.
  static List<double> sampleChannelBias4(List<CurvePoint> points) {
    const anchors = [0.15, 0.40, 0.65, 0.90];
    return anchors
        .map((x) => (evaluate(points, x) - x).clamp(-0.5, 0.5))
        .toList(growable: false);
  }

  /// Generates a full 256-entry LUT (`0..255`) for CPU histogram & export workers.
  static Uint8List buildLut256(List<CurvePoint> points) {
    final lut = Uint8List(256);
    for (var i = 0; i < 256; i++) {
      lut[i] = (evaluate(points, i / 255.0) * 255.0).round().clamp(0, 255);
    }
    return lut;
  }
}
