import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/frem_engine_bridge.dart';

/// Floating Live RGB Histogram & EXIF telemetry HUD (`workspace_editor_utama`).
class LiveHistogramOverlay extends StatelessWidget {
  const LiveHistogramOverlay({
    required this.histogram,
    required this.iso,
    required this.aperture,
    super.key,
  });

  final HistogramData histogram;
  final int iso;
  final String aperture;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark
        ? const Color(0xFF0C0E16).withValues(alpha: 0.84)
        : const Color(0xFFFAFAFA).withValues(alpha: 0.88);
    final borderColor = Theme.of(context).colorScheme.outlineVariant;
    final textColor = isDark ? const Color(0xFFFAFAFA) : const Color(0xFF0A0A0A);

    return Container(
      width: 126,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(FremRadius.md),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 36,
            width: double.infinity,
            child: CustomPaint(
              painter: _HistogramPainter(
                histogram: histogram,
                isDark: isDark,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'ISO $iso',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FremTypography.mono(fontSize: 9.5, color: textColor),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                aperture,
                maxLines: 1,
                style: FremTypography.mono(fontSize: 9.5, color: textColor),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistogramPainter extends CustomPainter {
  _HistogramPainter({required this.histogram, required this.isDark});

  final HistogramData histogram;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    // Downsample 256 bins into 32 smooth buckets for crisp studio silhouette
    const buckets = 32;
    final rB = _bucketize(histogram.red, buckets);
    final gB = _bucketize(histogram.green, buckets);
    final bB = _bucketize(histogram.blue, buckets);
    final lB = _bucketize(histogram.luma, buckets);

    double maxVal = 1.0;
    for (var i = 1; i < buckets - 1; i++) {
      maxVal = math.max(maxVal, math.max(lB[i], math.max(rB[i], math.max(gB[i], bB[i]))));
    }

    _drawChannel(
      canvas,
      size,
      bB,
      maxVal,
      const Color(0xFF60A5FA).withValues(alpha: 0.35),
      const Color(0xFF60A5FA).withValues(alpha: 0.85),
    );
    _drawChannel(
      canvas,
      size,
      lB,
      maxVal,
      (isDark ? Colors.white : const Color(0xFF27272A)).withValues(alpha: 0.18),
      (isDark ? Colors.white : const Color(0xFF27272A)).withValues(alpha: 0.72),
    );
  }

  List<double> _bucketize(List<int> bins, int buckets) {
    final result = List<double>.filled(buckets, 0);
    final step = bins.length ~/ buckets;
    for (var b = 0; b < buckets; b++) {
      var sum = 0.0;
      for (var k = 0; k < step; k++) {
        sum += bins[b * step + k];
      }
      result[b] = sum / step;
    }
    return result;
  }

  void _drawChannel(
    Canvas canvas,
    Size size,
    List<double> values,
    double maxVal,
    Color fill,
    Color stroke,
  ) {
    final path = Path()..moveTo(0, size.height);
    final strokePath = Path();

    for (var i = 0; i < values.length; i++) {
      final x = size.width * (i / (values.length - 1));
      final norm = (values[i] / maxVal).clamp(0.0, 1.0);
      final y = size.height * (1.0 - norm * 0.92);
      if (i == 0) {
        strokePath.moveTo(x, y);
        path.lineTo(x, y);
      } else {
        final prevX = size.width * ((i - 1) / (values.length - 1));
        final midX = (prevX + x) * 0.5;
        final prevY = size.height * (1.0 - (values[i - 1] / maxVal).clamp(0.0, 1.0) * 0.92);
        strokePath.quadraticBezierTo(prevX, prevY, midX, (prevY + y) * 0.5);
        path.quadraticBezierTo(prevX, prevY, midX, (prevY + y) * 0.5);
      }
    }
    final lastY = size.height * (1.0 - (values.last / maxVal).clamp(0.0, 1.0) * 0.92);
    strokePath.lineTo(size.width, lastY);
    path
      ..lineTo(size.width, lastY)
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      strokePath,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _HistogramPainter oldDelegate) =>
      oldDelegate.histogram != histogram || oldDelegate.isDark != isDark;
}
