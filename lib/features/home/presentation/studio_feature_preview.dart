import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/widgets/frame_sticker_overlay.dart';

enum StudioFeatureSampleKind {
  collage,
  autoLight,
  colorGrade,
  retouch,
  presets,
  objectRemoval,
  frameSticker,
}

/// Realistic Photography Studio Feature Card featuring Frem's distinct
/// angled-diagonal Before / After showcase (`Asli` vs `Hasil`), built with
/// lightweight local photographic assets (`assets/samples/*.jpg`).
class StudioFeatureSampleCard extends StatelessWidget {
  const StudioFeatureSampleCard({
    required this.kind,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.beforeLabel,
    required this.afterLabel,
    required this.onTap,
    this.wide = false,
    super.key,
  });

  final StudioFeatureSampleKind kind;
  final IconData icon;
  final String title;
  final String subtitle;
  final String beforeLabel;
  final String afterLabel;
  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(FremRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FremRadius.lg),
            border: Border.all(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top realistic photographic Before/After showcase with angled Frem slash
              Expanded(
                flex: wide ? 68 : 65,
                child: RepaintBoundary(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildRealisticLayer(isAfter: false),
                      ClipPath(
                        clipper: const _DiagonalAfterClipper(
                          topFraction: 0.56,
                          bottomFraction: 0.44,
                        ),
                        child: _buildRealisticLayer(isAfter: true),
                      ),
                      const CustomPaint(
                        painter: _DiagonalDividerPainter(
                          topFraction: 0.56,
                          bottomFraction: 0.44,
                        ),
                      ),
                      Positioned(
                        top: 7,
                        left: 7,
                        child: _MicroTag(
                          text: beforeLabel,
                          highlighted: false,
                        ),
                      ),
                      Positioned(
                        top: 7,
                        right: 7,
                        child: _MicroTag(
                          text: afterLabel,
                          highlighted: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Bottom clean adaptive studio footer
              Expanded(
                flex: wide ? 32 : 35,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(FremRadius.base),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Icon(icon, size: 15, color: scheme.primary),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontSize: 12.5),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontSize: 10.5),
                            ),
                          ],
                        ),
                      ),
                      if (wide)
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _samplePhoto(
    String path, {
    ColorFilter? filter,
    Alignment alignment = Alignment.center,
  }) {
    final img = Image.asset(
      path,
      fit: BoxFit.cover,
      alignment: alignment,
      cacheWidth: 380,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => Container(color: const Color(0xFF1A1D24)),
    );
    if (filter == null) return img;
    return ColorFiltered(colorFilter: filter, child: img);
  }

  Widget _buildRealisticLayer({required bool isAfter}) {
    switch (kind) {
      case StudioFeatureSampleKind.collage:
        if (!isAfter) {
          return _samplePhoto(
            'assets/samples/sample_collage.jpg',
            filter: _mutedDesatFilter,
          );
        }
        return Container(
          color: const Color(0xFF0E1015),
          padding: const EdgeInsets.all(3),
          child: Column(
            children: [
              Expanded(
                flex: 52,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox.expand(
                    child: _samplePhoto('assets/samples/sample_collage.jpg'),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Expanded(
                flex: 48,
                child: Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox.expand(
                          child: _samplePhoto('assets/samples/sample_color.jpg'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox.expand(
                          child: _samplePhoto('assets/samples/sample_frame.jpg'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

      case StudioFeatureSampleKind.autoLight:
        return _samplePhoto(
          'assets/samples/sample_light.jpg',
          filter: isAfter ? _brightBalancedFilter : _underexposedDarkFilter,
        );

      case StudioFeatureSampleKind.colorGrade:
        return _samplePhoto(
          'assets/samples/sample_color.jpg',
          filter: isAfter ? _vividColorGradeFilter : _flatGrayMutedFilter,
        );

      case StudioFeatureSampleKind.retouch:
        return _samplePhoto(
          'assets/samples/sample_retouch.jpg',
          alignment: const Alignment(0, -0.35),
          filter: isAfter ? _radiantPortraitFilter : _dullCoolPortraitFilter,
        );

      case StudioFeatureSampleKind.presets:
        return _samplePhoto(
          'assets/samples/sample_preset.jpg',
          filter: isAfter ? _cinematicPresetFilter : _rawNeutralMutedFilter,
        );

      case StudioFeatureSampleKind.objectRemoval:
        return Stack(
          fit: StackFit.expand,
          children: [
            _samplePhoto('assets/samples/sample_object.jpg'),
            CustomPaint(
              painter: _ObjectRemovalSampleOverlayPainter(isAfter: isAfter),
            ),
          ],
        );

      case StudioFeatureSampleKind.frameSticker:
        if (!isAfter) {
          return _samplePhoto('assets/samples/sample_frame.jpg');
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            _samplePhoto(
              'assets/samples/sample_frame.jpg',
              filter: _brightBalancedFilter,
            ),
            const IgnorePointer(
              child: CustomPaint(
                painter: FrameStickerPainter(
                  adjustment: FrameStickerAdjustment(
                    frameStyle: StudioFrameStyle.pastelCute,
                    frameThickness: 0.08,
                    stickers: [
                      StickerItem(
                        id: 's1',
                        stickerKey: 'sparkle',
                        x: 0.78,
                        y: 0.28,
                        scale: 0.85,
                      ),
                      StickerItem(
                        id: 's2',
                        stickerKey: 'heart',
                        x: 0.67,
                        y: 0.72,
                        scale: 0.72,
                        rotation: -0.18,
                      ),
                      StickerItem(
                        id: 's3',
                        stickerKey: 'strawberry',
                        x: 0.85,
                        y: 0.68,
                        scale: 0.78,
                        rotation: 0.14,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
    }
  }

  static const ColorFilter _underexposedDarkFilter = ColorFilter.matrix(<double>[
    0.42, 0, 0, 0, -24,
    0, 0.42, 0, 0, -22,
    0, 0, 0.48, 0, -18,
    0, 0, 0, 1, 0,
  ]);

  static const ColorFilter _brightBalancedFilter = ColorFilter.matrix(<double>[
    1.12, 0.03, 0, 0, 10,
    0, 1.10, 0, 0, 8,
    0, 0, 1.06, 0, 4,
    0, 0, 0, 1, 0,
  ]);

  static const ColorFilter _flatGrayMutedFilter = ColorFilter.matrix(<double>[
    0.42, 0.45, 0.13, 0, 8,
    0.34, 0.52, 0.14, 0, 8,
    0.32, 0.48, 0.22, 0, 10,
    0, 0, 0, 1, 0,
  ]);

  static const ColorFilter _vividColorGradeFilter = ColorFilter.matrix(<double>[
    1.28, -0.08, -0.06, 0, 4,
    -0.06, 1.24, -0.04, 0, 4,
    -0.06, -0.04, 1.30, 0, 6,
    0, 0, 0, 1, 0,
  ]);

  static const ColorFilter _dullCoolPortraitFilter = ColorFilter.matrix(<double>[
    0.72, 0.08, 0.04, 0, -16,
    0.04, 0.76, 0.06, 0, -14,
    0.04, 0.08, 0.82, 0, -6,
    0, 0, 0, 1, 0,
  ]);

  static const ColorFilter _radiantPortraitFilter = ColorFilter.matrix(<double>[
    1.12, 0.04, 0, 0, 14,
    0.01, 1.08, 0, 0, 10,
    0, 0.01, 1.04, 0, 8,
    0, 0, 0, 1, 0,
  ]);

  static const ColorFilter _rawNeutralMutedFilter = ColorFilter.matrix(<double>[
    0.55, 0.35, 0.10, 0, 4,
    0.25, 0.60, 0.15, 0, 4,
    0.22, 0.38, 0.40, 0, 6,
    0, 0, 0, 1, 0,
  ]);

  static const ColorFilter _cinematicPresetFilter = ColorFilter.matrix(<double>[
    1.18, 0, -0.04, 0, 6,
    -0.02, 1.06, 0.04, 0, 2,
    -0.04, 0.06, 1.24, 0, 10,
    0, 0, 0, 1, 0,
  ]);

  static const ColorFilter _mutedDesatFilter = ColorFilter.matrix(<double>[
    0.76, 0.18, 0.06, 0, -4,
    0.14, 0.78, 0.08, 0, -4,
    0.12, 0.16, 0.72, 0, -2,
    0, 0, 0, 1, 0,
  ]);
}

/// Realistic shaded stray object + translucent removal brush highlight on Before
/// side vs spotless clean beach photo with crisp clean sparkles on After side.
class _ObjectRemovalSampleOverlayPainter extends CustomPainter {
  const _ObjectRemovalSampleOverlayPainter({required this.isAfter});

  final bool isAfter;

  @override
  void paint(Canvas canvas, Size size) {
    if (!isAfter) {
      final bx = size.width * 0.28;
      final by = size.height * 0.84;

      // Ground contact shadow on wet beach sand
      canvas.drawOval(
        Rect.fromCenter(center: Offset(bx + 4, by + 2), width: 26, height: 6),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
      // Stray orange traffic cone on beach foreground
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(bx, by), width: 22, height: 4.5),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFFB83219),
      );
      final cone = Path()
        ..moveTo(bx - 8.5, by - 1)
        ..lineTo(bx - 2.2, by - 25)
        ..lineTo(bx + 2.2, by - 25)
        ..lineTo(bx + 8.5, by - 1)
        ..close();
      canvas.drawPath(
        cone,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: const [Color(0xFFFF6B3D), Color(0xFFD13A1F)],
          ).createShader(Rect.fromLTWH(bx - 9, by - 26, 18, 26)),
      );
      final stripe = Path()
        ..moveTo(bx - 5.2, by - 12)
        ..lineTo(bx - 3.6, by - 18)
        ..lineTo(bx + 3.6, by - 18)
        ..lineTo(bx + 5.2, by - 12)
        ..close();
      canvas.drawPath(stripe, Paint()..color = Colors.white.withValues(alpha: 0.92));

      // Smart eraser pink selection brush overlay
      canvas.drawCircle(
        Offset(bx, by - 11),
        17,
        Paint()..color = const Color(0xFFFF3B6B).withValues(alpha: 0.28),
      );
      canvas.drawCircle(
        Offset(bx, by - 11),
        17,
        Paint()
          ..color = const Color(0xFFFF5C87)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    } else {
      _drawSparkle(
        canvas,
        Offset(size.width * 0.72, size.height * 0.74),
        6.5,
        Colors.white,
      );
      _drawSparkle(
        canvas,
        Offset(size.width * 0.82, size.height * 0.65),
        4.0,
        const Color(0xFFFFF4D6),
      );
    }
  }

  void _drawSparkle(Canvas canvas, Offset c, double r, Color color) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final rad = i.isEven ? r : r * 0.28;
      final pt = Offset(c.dx + math.cos(a) * rad, c.dy + math.sin(a) * rad);
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    p.close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ObjectRemovalSampleOverlayPainter oldDelegate) =>
      oldDelegate.isAfter != isAfter;
}

class _MicroTag extends StatelessWidget {
  const _MicroTag({required this.text, required this.highlighted});

  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: highlighted
            ? Colors.white.withValues(alpha: 0.90)
            : const Color(0xFF0A0C12).withValues(alpha: 0.64),
        borderRadius: BorderRadius.circular(FremRadius.full),
        border: Border.all(
          color: highlighted
              ? Colors.white
              : Colors.white.withValues(alpha: 0.20),
          width: 0.7,
        ),
      ),
      child: Text(
        text,
        style: FremTypography.mono(
          fontSize: 8.5,
          color: highlighted ? const Color(0xFF0C0E16) : Colors.white70,
        ),
      ),
    );
  }
}

class _DiagonalAfterClipper extends CustomClipper<Path> {
  const _DiagonalAfterClipper({
    required this.topFraction,
    required this.bottomFraction,
  });

  final double topFraction;
  final double bottomFraction;

  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(size.width * topFraction, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * bottomFraction, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant _DiagonalAfterClipper oldClipper) =>
      oldClipper.topFraction != topFraction ||
      oldClipper.bottomFraction != bottomFraction;
}

class _DiagonalDividerPainter extends CustomPainter {
  const _DiagonalDividerPainter({
    required this.topFraction,
    required this.bottomFraction,
  });

  final double topFraction;
  final double bottomFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final pTop = Offset(size.width * topFraction, 0);
    final pBot = Offset(size.width * bottomFraction, size.height);

    canvas.drawLine(
      pTop,
      pBot,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..strokeWidth = 3.2,
    );
    canvas.drawLine(
      pTop,
      pBot,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..strokeWidth = 1.25,
    );

    final mid = Offset.lerp(pTop, pBot, 0.52)!;
    canvas.drawCircle(
      mid,
      7.5,
      Paint()..color = const Color(0xFF0D1017).withValues(alpha: 0.84),
    );
    canvas.drawCircle(
      mid,
      7.5,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    final chevPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final leftArrow = Path()
      ..moveTo(mid.dx - 1.5, mid.dy - 2.4)
      ..lineTo(mid.dx - 3.7, mid.dy)
      ..lineTo(mid.dx - 1.5, mid.dy + 2.4);
    final rightArrow = Path()
      ..moveTo(mid.dx + 1.5, mid.dy - 2.4)
      ..lineTo(mid.dx + 3.7, mid.dy)
      ..lineTo(mid.dx + 1.5, mid.dy + 2.4);
    canvas.drawPath(leftArrow, chevPaint);
    canvas.drawPath(rightArrow, chevPaint);
  }

  @override
  bool shouldRepaint(covariant _DiagonalDividerPainter oldDelegate) => false;
}
