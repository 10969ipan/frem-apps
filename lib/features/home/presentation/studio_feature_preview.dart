import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';

enum StudioFeatureSampleKind {
  collage,
  autoLight,
  colorGrade,
  retouch,
  presets,
  backgroundRemoval,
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
                          Symbols.chevron_right_rounded,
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
                          child: _samplePhoto('assets/samples/sample_light.jpg'),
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
          'assets/samples/sample_auto_light.jpg',
          alignment: const Alignment(0, -0.26),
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
          alignment: const Alignment(0, -0.35),
          filter: isAfter ? _cinematicPresetFilter : _rawNeutralMutedFilter,
        );

      case StudioFeatureSampleKind.backgroundRemoval:
        if (!isAfter) {
          return _samplePhoto(
            'assets/samples/sample_background.jpg',
            alignment: const Alignment(0, -0.35),
          );
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _CheckerboardSamplePainter()),
            ClipPath(
              clipper: const _CatCutoutPreviewClipper(),
              child: _samplePhoto(
                'assets/samples/sample_background.jpg',
                alignment: const Alignment(0, -0.35),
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

/// Crisp dark studio checkerboard representing seamless transparent cutout.
class _CheckerboardSamplePainter extends CustomPainter {
  const _CheckerboardSamplePainter();

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 9.0;
    final dark = Paint()..color = const Color(0xFF181A20);
    final light = Paint()..color = const Color(0xFF282C36);
    canvas.drawRect(Offset.zero & size, dark);
    for (var y = 0.0; y < size.height; y += cell) {
      final row = (y / cell).floor();
      for (var x = 0.0; x < size.width; x += cell) {
        final col = (x / cell).floor();
        if ((row + col).isEven) {
          canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), light);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CheckerboardSamplePainter oldDelegate) => false;
}

class _CatCutoutPreviewClipper extends CustomClipper<Path> {
  const _CatCutoutPreviewClipper();

  @override
  Path getClip(Size size) {
    // Map the sunglasses cat outline through the same cover fit as the photo.
    final scale = (size.width / 736).clamp(size.height / 1308, double.infinity);
    final offset = const Alignment(0, -0.35).alongOffset(
      Offset(size.width - 736 * scale, size.height - 1308 * scale),
    );
    final outline = Path()
      ..moveTo(0, 1308)
      ..lineTo(0, 900)
      ..lineTo(102, 803)
      ..cubicTo(79, 748, 125, 723, 93, 621)
      ..quadraticBezierTo(63, 484, 89, 393)
      ..cubicTo(34, 39, 89, 138, 225, 244)
      ..quadraticBezierTo(366, 260, 485, 244)
      ..cubicTo(601, 179, 684, 14, 625, 393)
      ..lineTo(637, 418)
      ..lineTo(637, 452)
      ..cubicTo(673, 495, 627, 605, 619, 693)
      ..quadraticBezierTo(642, 769, 626, 805)
      ..lineTo(736, 906)
      ..lineTo(736, 1308)
      ..close();
    return outline.transform(Matrix4.diagonal3Values(scale, scale, 1).storage)
        .shift(offset);
  }

  @override
  bool shouldReclip(covariant _CatCutoutPreviewClipper oldClipper) => false;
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
