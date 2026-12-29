import 'package:flutter/material.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../core/engine/curve_lut.dart';
import '../../../../core/models/edit_config.dart';

/// Interactive RGB Tone Curve editor powered by [ToneCurveLut] monotone spline.
class ToneCurveEditor extends StatefulWidget {
  const ToneCurveEditor({
    required this.channel,
    required this.points,
    required this.onChannelChanged,
    required this.onPointsChanged,
    required this.onDragStart,
    super.key,
  });

  final ToneCurveChannel channel;
  final List<CurvePoint> points;
  final ValueChanged<ToneCurveChannel> onChannelChanged;
  final ValueChanged<List<CurvePoint>> onPointsChanged;
  final VoidCallback onDragStart;

  @override
  State<ToneCurveEditor> createState() => _ToneCurveEditorState();
}

class _ToneCurveEditorState extends State<ToneCurveEditor> {
  int? _activeIndex;

  Color _channelColor(BuildContext context) {
    return switch (widget.channel) {
      ToneCurveChannel.rgb => Theme.of(context).colorScheme.primary,
      ToneCurveChannel.red => const Color(0xFFF87171),
      ToneCurveChannel.green => const Color(0xFF4ADE80),
      ToneCurveChannel.blue => const Color(0xFF60A5FA),
    };
  }

  void _handlePanStart(DragStartDetails details, Size size) {
    widget.onDragStart();
    final nx = (details.localPosition.dx / size.width).clamp(0.0, 1.0);
    final ny = (1.0 - details.localPosition.dy / size.height).clamp(0.0, 1.0);

    var closestIdx = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < widget.points.length; i++) {
      final dx = widget.points[i].x - nx;
      final dy = widget.points[i].y - ny;
      final d = dx * dx + dy * dy;
      if (d < bestDist) {
        bestDist = d;
        closestIdx = i;
      }
    }
    setState(() => _activeIndex = closestIdx);
    _updatePoint(closestIdx, nx, ny);
  }

  void _handlePanUpdate(DragUpdateDetails details, Size size) {
    final idx = _activeIndex;
    if (idx == null) return;
    final nx = (details.localPosition.dx / size.width).clamp(0.0, 1.0);
    final ny = (1.0 - details.localPosition.dy / size.height).clamp(0.0, 1.0);
    _updatePoint(idx, nx, ny);
  }

  void _updatePoint(int idx, double nx, double ny) {
    final next = List<CurvePoint>.from(widget.points);
    // Keep endpoints pinned horizontally, interior points constrained between neighbors
    final minX = idx == 0 ? 0.0 : next[idx - 1].x + 0.05;
    final maxX = idx == next.length - 1 ? 1.0 : next[idx + 1].x - 0.05;
    final clampedX = idx == 0
        ? 0.0
        : (idx == next.length - 1 ? 1.0 : nx.clamp(minX, maxX));
    next[idx] = CurvePoint(clampedX, ny.clamp(0.0, 1.0));
    widget.onPointsChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final curveColor = _channelColor(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final ch in ToneCurveChannel.values) ...[
              if (ch != ToneCurveChannel.rgb) const SizedBox(width: 6),
              _ChannelPill(
                label: switch (ch) {
                  ToneCurveChannel.rgb => 'RGB',
                  ToneCurveChannel.red => 'R',
                  ToneCurveChannel.green => 'G',
                  ToneCurveChannel.blue => 'B',
                },
                selected: widget.channel == ch,
                dotColor: switch (ch) {
                  ToneCurveChannel.rgb => scheme.onSurface,
                  ToneCurveChannel.red => const Color(0xFFF87171),
                  ToneCurveChannel.green => const Color(0xFF4ADE80),
                  ToneCurveChannel.blue => const Color(0xFF60A5FA),
                },
                onTap: () => widget.onChannelChanged(ch),
              ),
            ],
          ],
        ),
        const SizedBox(height: FremSpacing.gutterXs),
        LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, 128);
            return GestureDetector(
              onPanStart: (d) => _handlePanStart(d, size),
              onPanUpdate: (d) => _handlePanUpdate(d, size),
              onPanEnd: (_) => setState(() => _activeIndex = null),
              child: Container(
                height: size.height,
                width: size.width,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.md),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: CustomPaint(
                  painter: _ToneCurvePainter(
                    points: widget.points,
                    curveColor: curveColor,
                    gridColor: scheme.outlineVariant,
                    activeIndex: _activeIndex,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ChannelPill extends StatelessWidget {
  const _ChannelPill({
    required this.label,
    required this.selected,
    required this.dotColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color dotColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? scheme.surfaceContainerHighest : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.full),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

class _ToneCurvePainter extends CustomPainter {
  _ToneCurvePainter({
    required this.points,
    required this.curveColor,
    required this.gridColor,
    required this.activeIndex,
  });

  final List<CurvePoint> points;
  final Color curveColor;
  final Color gridColor;
  final int? activeIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;

    // 4x4 grid
    for (var i = 1; i < 4; i++) {
      final x = size.width * i / 4;
      final y = size.height * i / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Diagonal baseline
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, 0),
      Paint()
        ..color = gridColor.withValues(alpha: 0.9)
        ..strokeWidth = 1.0,
    );

    // Monotone cubic spline curve
    final path = Path();
    const steps = 48;
    for (var i = 0; i <= steps; i++) {
      final nx = i / steps;
      final ny = ToneCurveLut.evaluate(points, nx);
      final pt = Offset(nx * size.width, (1.0 - ny) * size.height);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = curveColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Control nodes
    for (var i = 0; i < points.length; i++) {
      final p = Offset(
        points[i].x * size.width,
        (1.0 - points[i].y) * size.height,
      );
      final isActive = activeIndex == i;
      canvas.drawCircle(
        p,
        isActive ? 7 : 5,
        Paint()..color = curveColor,
      );
      canvas.drawCircle(
        p,
        isActive ? 3.5 : 2.5,
        Paint()..color = const Color(0xFF0A0A0A),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ToneCurvePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.curveColor != curveColor ||
      oldDelegate.activeIndex != activeIndex;
}
