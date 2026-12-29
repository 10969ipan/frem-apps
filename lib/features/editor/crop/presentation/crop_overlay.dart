import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/models/edit_config.dart';

/// Standard social-media, print, and manual crop templates.
class CropTemplate {
  const CropTemplate({
    required this.id,
    required this.label,
    required this.subtitle,
    this.aspectRatio,
  });

  final String id;
  final String label;
  final String subtitle;

  /// Desired output `width / height`, or `null` for `free` / `original`.
  final double? aspectRatio;

  static const List<CropTemplate> all = [
    CropTemplate(
      id: 'free',
      label: 'Bebas',
      subtitle: 'Manual',
      aspectRatio: null,
    ),
    CropTemplate(
      id: 'original',
      label: 'Asli',
      subtitle: 'Rasio Foto',
      aspectRatio: null,
    ),
    CropTemplate(
      id: 'ig_feed',
      label: 'IG Feed',
      subtitle: '4:5',
      aspectRatio: 4 / 5,
    ),
    CropTemplate(
      id: 'ig_square',
      label: 'Square',
      subtitle: '1:1 · IG/WA',
      aspectRatio: 1.0,
    ),
    CropTemplate(
      id: 'story_tiktok',
      label: 'Story / TikTok',
      subtitle: '9:16 · Reels',
      aspectRatio: 9 / 16,
    ),
    CropTemplate(
      id: 'youtube',
      label: 'YouTube',
      subtitle: '16:9 · Thumb',
      aspectRatio: 16 / 9,
    ),
    CropTemplate(
      id: 'fb_cover',
      label: 'FB Cover',
      subtitle: '2.63:1 · FB',
      aspectRatio: 820 / 312,
    ),
    CropTemplate(
      id: 'x_header',
      label: 'X Banner',
      subtitle: '3:1 · Header',
      aspectRatio: 3.0,
    ),
    CropTemplate(
      id: 'linkedin',
      label: 'LinkedIn',
      subtitle: '1.91:1 · Post',
      aspectRatio: 1.91,
    ),
    CropTemplate(
      id: 'pasfoto_34',
      label: 'Pasfoto',
      subtitle: '3:4 · 3×4',
      aspectRatio: 3 / 4,
    ),
    CropTemplate(
      id: 'photo_23',
      label: 'Cetak 4R',
      subtitle: '2:3 · 4×6',
      aspectRatio: 2 / 3,
    ),
    CropTemplate(
      id: 'classic_43',
      label: '4:3',
      subtitle: 'Layar',
      aspectRatio: 4 / 3,
    ),
    CropTemplate(
      id: 'classic_32',
      label: '3:2',
      subtitle: 'DSLR',
      aspectRatio: 3 / 2,
    ),
  ];

  static CropTemplate? byId(String id) {
    for (final t in all) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Resolves the target pixel aspect ratio for [presetId], or `null` if free-form.
  static double? lockedAspectFor(String presetId, double imageAspect) {
    if (presetId == 'free') return null;
    if (presetId == 'original') return imageAspect;
    return byId(presetId)?.aspectRatio;
  }

  /// Computes the largest centered normalized crop rect `[0..1]` for [targetAspect]
  /// inside a rotated image whose pixel aspect ratio is [imageAspect].
  static CropAdjustment centeredForAspect(
    CropAdjustment current, {
    required String presetId,
    required double imageAspect,
    required double targetAspect,
  }) {
    final normRatio = targetAspect / math.max(0.05, imageAspect);
    double nw;
    double nh;
    if (normRatio <= 1.0) {
      nh = 1.0;
      nw = normRatio.clamp(0.12, 1.0);
    } else {
      nw = 1.0;
      nh = (1.0 / normRatio).clamp(0.12, 1.0);
    }
    final l = ((1.0 - nw) * 0.5).clamp(0.0, 0.9);
    final t = ((1.0 - nh) * 0.5).clamp(0.0, 0.9);
    return current.copyWith(
      left: l,
      top: t,
      right: (l + nw).clamp(l + 0.1, 1.0),
      bottom: (t + nh).clamp(t + 0.1, 1.0),
      aspectPresetId: presetId,
    );
  }
}

enum _CropDragMode {
  none,
  move,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  left,
  right,
  top,
  bottom,
}

/// Interactive on-canvas crop box with dark scrim, rule-of-thirds grid,
/// 8 corner/edge handles, interior pan, and aspect-ratio lock support.
class CropOverlay extends StatefulWidget {
  const CropOverlay({
    required this.crop,
    required this.imageAspect,
    required this.onChanged,
    this.onDragStart,
    this.onDragEnd,
    super.key,
  });

  final CropAdjustment crop;

  /// Pixel aspect ratio (`width / height`) of the full rotated image.
  final double imageAspect;
  final ValueChanged<CropAdjustment> onChanged;
  final VoidCallback? onDragStart;
  final VoidCallback? onDragEnd;

  @override
  State<CropOverlay> createState() => _CropOverlayState();
}

class _CropOverlayState extends State<CropOverlay> {
  static const double _minSize = 0.14;
  static const double _handleHitRadius = 26.0;

  _CropDragMode _mode = _CropDragMode.none;
  Offset _startLocal = Offset.zero;
  CropAdjustment _startCrop = const CropAdjustment();

  _CropDragMode _hitTest(Offset pos, Size size) {
    final l = widget.crop.left * size.width;
    final t = widget.crop.top * size.height;
    final r = widget.crop.right * size.width;
    final b = widget.crop.bottom * size.height;

    if ((pos - Offset(l, t)).distance <= _handleHitRadius) {
      return _CropDragMode.topLeft;
    }
    if ((pos - Offset(r, t)).distance <= _handleHitRadius) {
      return _CropDragMode.topRight;
    }
    if ((pos - Offset(l, b)).distance <= _handleHitRadius) {
      return _CropDragMode.bottomLeft;
    }
    if ((pos - Offset(r, b)).distance <= _handleHitRadius) {
      return _CropDragMode.bottomRight;
    }

    if ((pos.dx - l).abs() <= 20 && pos.dy >= t && pos.dy <= b) {
      return _CropDragMode.left;
    }
    if ((pos.dx - r).abs() <= 20 && pos.dy >= t && pos.dy <= b) {
      return _CropDragMode.right;
    }
    if ((pos.dy - t).abs() <= 20 && pos.dx >= l && pos.dx <= r) {
      return _CropDragMode.top;
    }
    if ((pos.dy - b).abs() <= 20 && pos.dx >= l && pos.dx <= r) {
      return _CropDragMode.bottom;
    }

    if (pos.dx >= l && pos.dx <= r && pos.dy >= t && pos.dy <= b) {
      return _CropDragMode.move;
    }
    return _CropDragMode.none;
  }

  void _onPanStart(DragStartDetails details, Size size) {
    final hit = _hitTest(details.localPosition, size);
    if (hit == _CropDragMode.none) return;
    _mode = hit;
    _startLocal = details.localPosition;
    _startCrop = widget.crop;
    widget.onDragStart?.call();
  }

  void _onPanUpdate(DragUpdateDetails details, Size size) {
    if (_mode == _CropDragMode.none || size.width <= 1 || size.height <= 1) {
      return;
    }
    final dx = (details.localPosition.dx - _startLocal.dx) / size.width;
    final dy = (details.localPosition.dy - _startLocal.dy) / size.height;

    final lockedAspect = CropTemplate.lockedAspectFor(
      _startCrop.aspectPresetId,
      widget.imageAspect,
    );
    final normRatio =
        lockedAspect != null ? (lockedAspect / widget.imageAspect) : null;

    var l = _startCrop.left;
    var t = _startCrop.top;
    var r = _startCrop.right;
    var b = _startCrop.bottom;

    if (_mode == _CropDragMode.move) {
      final w = r - l;
      final h = b - t;
      l = (l + dx).clamp(0.0, 1.0 - w);
      t = (t + dy).clamp(0.0, 1.0 - h);
      r = l + w;
      b = t + h;
    } else if (normRatio == null) {
      // Free manual crop
      switch (_mode) {
        case _CropDragMode.topLeft:
          l = (l + dx).clamp(0.0, r - _minSize);
          t = (t + dy).clamp(0.0, b - _minSize);
        case _CropDragMode.topRight:
          r = (r + dx).clamp(l + _minSize, 1.0);
          t = (t + dy).clamp(0.0, b - _minSize);
        case _CropDragMode.bottomLeft:
          l = (l + dx).clamp(0.0, r - _minSize);
          b = (b + dy).clamp(t + _minSize, 1.0);
        case _CropDragMode.bottomRight:
          r = (r + dx).clamp(l + _minSize, 1.0);
          b = (b + dy).clamp(t + _minSize, 1.0);
        case _CropDragMode.left:
          l = (l + dx).clamp(0.0, r - _minSize);
        case _CropDragMode.right:
          r = (r + dx).clamp(l + _minSize, 1.0);
        case _CropDragMode.top:
          t = (t + dy).clamp(0.0, b - _minSize);
        case _CropDragMode.bottom:
          b = (b + dy).clamp(t + _minSize, 1.0);
        case _CropDragMode.move:
        case _CropDragMode.none:
          break;
      }
    } else {
      // Aspect-locked resize (keeps exact template ratio)
      final minW = math.max(_minSize, _minSize * normRatio);
      final minH = minW / normRatio;

      switch (_mode) {
        case _CropDragMode.bottomRight:
        case _CropDragMode.right:
          var nw = (r - l + dx).clamp(minW, 1.0 - l);
          var nh = nw / normRatio;
          if (t + nh > 1.0) {
            nh = 1.0 - t;
            nw = nh * normRatio;
          }
          if (nw >= minW && nh >= minH) {
            r = l + nw;
            b = t + nh;
          }
        case _CropDragMode.bottomLeft:
        case _CropDragMode.left:
          var nw = (r - l - dx).clamp(minW, r);
          var nh = nw / normRatio;
          if (t + nh > 1.0) {
            nh = 1.0 - t;
            nw = nh * normRatio;
          }
          if (nw >= minW && nh >= minH) {
            l = r - nw;
            b = t + nh;
          }
        case _CropDragMode.topRight:
        case _CropDragMode.top:
          var nh = (b - t - dy).clamp(minH, b);
          var nw = nh * normRatio;
          if (l + nw > 1.0) {
            nw = 1.0 - l;
            nh = nw / normRatio;
          }
          if (nw >= minW && nh >= minH) {
            r = l + nw;
            t = b - nh;
          }
        case _CropDragMode.topLeft:
          var nw = (r - l - dx).clamp(minW, r);
          var nh = nw / normRatio;
          if (b - nh < 0.0) {
            nh = b;
            nw = nh * normRatio;
          }
          if (nw >= minW && nh >= minH) {
            l = r - nw;
            t = b - nh;
          }
        case _CropDragMode.bottom:
          var nh = (b - t + dy).clamp(minH, 1.0 - t);
          var nw = nh * normRatio;
          if (l + nw > 1.0) {
            nw = 1.0 - l;
            nh = nw / normRatio;
          }
          if (nw >= minW && nh >= minH) {
            r = l + nw;
            b = t + nh;
          }
        case _CropDragMode.move:
        case _CropDragMode.none:
          break;
      }
    }

    widget.onChanged(
      widget.crop.copyWith(left: l, top: t, right: r, bottom: b),
    );
  }

  void _onPanEnd(DragEndDetails _) {
    if (_mode != _CropDragMode.none) {
      _mode = _CropDragMode.none;
      widget.onDragEnd?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) => _onPanStart(d, size),
          onPanUpdate: (d) => _onPanUpdate(d, size),
          onPanEnd: _onPanEnd,
          child: CustomPaint(
            painter: _CropOverlayPainter(crop: widget.crop),
            size: Size.infinite,
          ),
        );
      },
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  _CropOverlayPainter({required this.crop});

  final CropAdjustment crop;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      crop.left * size.width,
      crop.top * size.height,
      crop.right * size.width,
      crop.bottom * size.height,
    );

    // 1. Darkened outer scrim using even-odd path
    final scrimPath = Path()
      ..addRect(Offset.zero & size)
      ..addRect(rect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      scrimPath,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );

    // 2. Rule-of-thirds grid inside crop area
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.34)
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 2; i++) {
      final gx = rect.left + rect.width * i / 3;
      final gy = rect.top + rect.height * i / 3;
      canvas.drawLine(Offset(gx, rect.top), Offset(gx, rect.bottom), gridPaint);
      canvas.drawLine(Offset(rect.left, gy), Offset(rect.right, gy), gridPaint);
    }

    // 3. Crisp outer frame border
    canvas.drawRect(
      rect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // 4. Bold L-shaped corner handles & midpoint edge bars
    final handlePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    final len = math.min(18.0, math.min(rect.width, rect.height) * 0.25);

    // Top-left
    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(len, 0), handlePaint);
    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(0, len), handlePaint);
    // Top-right
    canvas.drawLine(rect.topRight, rect.topRight + Offset(-len, 0), handlePaint);
    canvas.drawLine(rect.topRight, rect.topRight + Offset(0, len), handlePaint);
    // Bottom-left
    canvas.drawLine(
        rect.bottomLeft, rect.bottomLeft + Offset(len, 0), handlePaint);
    canvas.drawLine(
        rect.bottomLeft, rect.bottomLeft + Offset(0, -len), handlePaint);
    // Bottom-right
    canvas.drawLine(
        rect.bottomRight, rect.bottomRight + Offset(-len, 0), handlePaint);
    canvas.drawLine(
        rect.bottomRight, rect.bottomRight + Offset(0, -len), handlePaint);

    // Edge center bars
    final midLen = math.min(14.0, math.min(rect.width, rect.height) * 0.2);
    final edgePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(rect.center.dx - midLen / 2, rect.top),
      Offset(rect.center.dx + midLen / 2, rect.top),
      edgePaint,
    );
    canvas.drawLine(
      Offset(rect.center.dx - midLen / 2, rect.bottom),
      Offset(rect.center.dx + midLen / 2, rect.bottom),
      edgePaint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.center.dy - midLen / 2),
      Offset(rect.left, rect.center.dy + midLen / 2),
      edgePaint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.center.dy - midLen / 2),
      Offset(rect.right, rect.center.dy + midLen / 2),
      edgePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.crop != crop;
}
