import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';

enum StudioFeatureSampleKind {
  collage,
  autoLight,
  colorGrade,
  retouch,
  presets,
  objectRemoval,
}

/// Bespoke Frem Studio Feature Card featuring a sleek angled-diagonal
/// Before / After visual sample (`Asli` vs `Hasil`) with zero external image
/// overhead — crisp at any DPI and 60 fps on entry-level smartphones.
class StudioFeatureSampleCard extends StatelessWidget {
  const StudioFeatureSampleCard({
    required this.kind,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.beforeLabel,
    required this.afterLabel,
    required this.onTap,
    super.key,
  });

  final StudioFeatureSampleKind kind;
  final IconData icon;
  final String title;
  final String subtitle;
  final String beforeLabel;
  final String afterLabel;
  final VoidCallback onTap;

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
              // Top visual Before/After split showcase (distinct angled Frem slash)
              Expanded(
                flex: 65,
                child: RepaintBoundary(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Full-bleed BEFORE scene underneath
                      CustomPaint(
                        painter: _StudioSampleScenePainter(
                          kind: kind,
                          isAfter: false,
                        ),
                      ),
                      // Diagonal-clipped AFTER scene on the right
                      ClipPath(
                        clipper: const _DiagonalAfterClipper(
                          topFraction: 0.56,
                          bottomFraction: 0.44,
                        ),
                        child: CustomPaint(
                          painter: _StudioSampleScenePainter(
                            kind: kind,
                            isAfter: true,
                          ),
                        ),
                      ),
                      // Sleek editorial hairline diagonal divider + tiny center pill
                      const CustomPaint(
                        painter: _DiagonalDividerPainter(
                          topFraction: 0.56,
                          bottomFraction: 0.44,
                        ),
                      ),
                      // Subtle top-left BEFORE micro tag
                      Positioned(
                        top: 7,
                        left: 7,
                        child: _MicroTag(
                          text: beforeLabel,
                          highlighted: false,
                        ),
                      ),
                      // Subtle top-right AFTER micro tag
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
              // Bottom clean monochrome caption footer
              Expanded(
                flex: 35,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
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
            ? Colors.white.withValues(alpha: 0.88)
            : const Color(0xFF0A0C12).withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(FremRadius.full),
        border: Border.all(
          color: highlighted
              ? Colors.white
              : Colors.white.withValues(alpha: 0.18),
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

    // Soft subtle shadow under the editorial slash
    canvas.drawLine(
      pTop,
      pBot,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..strokeWidth = 3.2,
    );
    // Crisp thin translucent studio hairline
    canvas.drawLine(
      pTop,
      pBot,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.90)
        ..strokeWidth = 1.25,
    );

    // Compact signature Frem diamond-ring indicator at midpoint
    final mid = Offset.lerp(pTop, pBot, 0.52)!;
    canvas.drawCircle(
      mid,
      7.5,
      Paint()..color = const Color(0xFF0D1017).withValues(alpha: 0.82),
    );
    canvas.drawCircle(
      mid,
      7.5,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    // Tiny opposing chevrons inside the ring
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

class _StudioSampleScenePainter extends CustomPainter {
  const _StudioSampleScenePainter({
    required this.kind,
    required this.isAfter,
  });

  final StudioFeatureSampleKind kind;
  final bool isAfter;

  @override
  void paint(Canvas canvas, Size size) {
    switch (kind) {
      case StudioFeatureSampleKind.collage:
        _paintCollageSample(canvas, size, isAfter);
      case StudioFeatureSampleKind.autoLight:
        _paintAutoLightSample(canvas, size, isAfter);
      case StudioFeatureSampleKind.colorGrade:
        _paintColorGradeSample(canvas, size, isAfter);
      case StudioFeatureSampleKind.retouch:
        _paintRetouchSample(canvas, size, isAfter);
      case StudioFeatureSampleKind.presets:
        _paintPresetsSample(canvas, size, isAfter);
      case StudioFeatureSampleKind.objectRemoval:
        _paintObjectRemovalSample(canvas, size, isAfter);
    }
  }

  /// 1. KOLASE — Before: 1 solo photo frame | After: 3-tile clean editorial collage
  void _paintCollageSample(Canvas canvas, Size size, bool after) {
    final rect = Offset.zero & size;
    if (!after) {
      // Single solo photo filling the canvas
      _paintMiniMountainSunset(canvas, rect, vivid: false);
      return;
    }

    // Crisp multi-frame editorial studio collage background
    canvas.drawRect(rect, Paint()..color = const Color(0xFF141720));
    const pad = 4.5;
    final topH = size.height * 0.50;
    final botY = topH + pad;
    final botH = size.height - botY - pad;
    final splitX = size.width * 0.52;

    // Top wide photo tile (mountain golden hour)
    final tile1 = RRect.fromRectAndRadius(
      Rect.fromLTWH(pad, pad, size.width - pad * 2, topH - pad),
      const Radius.circular(6),
    );
    canvas.save();
    canvas.clipRRect(tile1);
    _paintMiniMountainSunset(canvas, tile1.outerRect, vivid: true);
    canvas.restore();

    // Bottom-left photo tile (warm studio arch)
    final tile2 = RRect.fromRectAndRadius(
      Rect.fromLTWH(pad, botY, splitX - pad * 1.5, botH),
      const Radius.circular(6),
    );
    canvas.save();
    canvas.clipRRect(tile2);
    _paintMiniArch(canvas, tile2.outerRect);
    canvas.restore();

    // Bottom-right photo tile (coastal dusk)
    final tile3 = RRect.fromRectAndRadius(
      Rect.fromLTWH(splitX + pad * 0.5, botY, size.width - splitX - pad * 1.5, botH),
      const Radius.circular(6),
    );
    canvas.save();
    canvas.clipRRect(tile3);
    _paintMiniCoast(canvas, tile3.outerRect);
    canvas.restore();
  }

  void _paintMiniMountainSunset(Canvas canvas, Rect r, {required bool vivid}) {
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: vivid
              ? const [Color(0xFF28466E), Color(0xFFD8845A), Color(0xFFF6C687)]
              : const [Color(0xFF424A56), Color(0xFF6B737E), Color(0xFF8C929B)],
        ).createShader(r),
    );
    // Sun orb
    final sunCenter = Offset(r.left + r.width * 0.68, r.top + r.height * 0.36);
    canvas.drawCircle(
      sunCenter,
      r.shortestSide * 0.14,
      Paint()
        ..color = vivid
            ? const Color(0xFFFFF1C7).withValues(alpha: 0.92)
            : const Color(0xFFD8DDE4).withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    // Distant ridge
    final farPath = Path()
      ..moveTo(r.left, r.bottom)
      ..lineTo(r.left, r.top + r.height * 0.62)
      ..lineTo(r.left + r.width * 0.28, r.top + r.height * 0.44)
      ..lineTo(r.left + r.width * 0.58, r.top + r.height * 0.58)
      ..lineTo(r.left + r.width * 0.84, r.top + r.height * 0.40)
      ..lineTo(r.right, r.top + r.height * 0.52)
      ..lineTo(r.right, r.bottom)
      ..close();
    canvas.drawPath(
      farPath,
      Paint()..color = vivid ? const Color(0xFF3E4A68) : const Color(0xFF4D545E),
    );
    // Foreground ridge
    final nearPath = Path()
      ..moveTo(r.left, r.bottom)
      ..lineTo(r.left, r.top + r.height * 0.74)
      ..lineTo(r.left + r.width * 0.36, r.top + r.height * 0.58)
      ..lineTo(r.left + r.width * 0.72, r.top + r.height * 0.72)
      ..lineTo(r.right, r.top + r.height * 0.62)
      ..lineTo(r.right, r.bottom)
      ..close();
    canvas.drawPath(
      nearPath,
      Paint()..color = vivid ? const Color(0xFF1E2738) : const Color(0xFF333942),
    );
  }

  void _paintMiniArch(Canvas canvas, Rect r) {
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE6C8A5), Color(0xFFB5865E)],
        ).createShader(r),
    );
    final archRect = Rect.fromLTWH(
      r.left + r.width * 0.25,
      r.top + r.height * 0.24,
      r.width * 0.50,
      r.height * 0.76,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        archRect,
        topLeft: Radius.circular(r.width * 0.26),
        topRight: Radius.circular(r.width * 0.26),
      ),
      Paint()..color = const Color(0xFF3B4D66),
    );
  }

  void _paintMiniCoast(Canvas canvas, Rect r) {
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5FA5B8), Color(0xFF1D6E7E), Color(0xFF0E3F4F)],
        ).createShader(r),
    );
    canvas.drawCircle(
      Offset(r.left + r.width * 0.68, r.top + r.height * 0.28),
      r.shortestSide * 0.14,
      Paint()..color = const Color(0xFFFFE5B0),
    );
  }

  /// 2. CAHAYA OTOMATIS — Before: severely underexposed dark scene | After: balanced bright golden exposure
  void _paintAutoLightSample(Canvas canvas, Size size, bool after) {
    final rect = Offset.zero & size;
    // Sky & atmospheric light
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: after
              ? const [Color(0xFF598CC6), Color(0xFFE5B982), Color(0xFFFFE2B3)]
              : const [Color(0xFF12161E), Color(0xFF1E232D), Color(0xFF2B2F39)],
        ).createShader(rect),
    );

    // Sunburst bloom in After
    final sunPos = Offset(size.width * 0.72, size.height * 0.28);
    if (after) {
      canvas.drawCircle(
        sunPos,
        size.width * 0.32,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFF7DA).withValues(alpha: 0.90),
              const Color(0xFFFFC978).withValues(alpha: 0.28),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: sunPos, radius: size.width * 0.32)),
      );
    } else {
      canvas.drawCircle(
        sunPos,
        size.width * 0.12,
        Paint()
          ..color = const Color(0xFF58606E).withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }

    // Layered valley peaks
    final p1 = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.56)
      ..lineTo(size.width * 0.26, size.height * 0.38)
      ..lineTo(size.width * 0.52, size.height * 0.54)
      ..lineTo(size.width * 0.80, size.height * 0.36)
      ..lineTo(size.width, size.height * 0.48)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      p1,
      Paint()
        ..color = after ? const Color(0xFF5E748D) : const Color(0xFF191D26),
    );

    // Foreground hillside + sunlit cabin silhouette
    final p2 = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.45,
        size.height * 0.58,
        size.width,
        size.height * 0.68,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      p2,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: after
              ? const [Color(0xFF4F7A52), Color(0xFF28442C)]
              : const [Color(0xFF14181F), Color(0xFF0A0C10)],
        ).createShader(rect),
    );

    // Sunlit cottage / barn landmark in lower-center so user clearly sees shadow recovery
    final houseRect = Rect.fromLTWH(
      size.width * 0.36,
      size.height * 0.56,
      size.width * 0.24,
      size.height * 0.20,
    );
    canvas.drawRect(
      houseRect,
      Paint()
        ..color = after ? const Color(0xFFEBD9BE) : const Color(0xFF232730),
    );
    final roof = Path()
      ..moveTo(houseRect.left - 5, houseRect.top)
      ..lineTo(houseRect.center.dx, houseRect.top - size.height * 0.10)
      ..lineTo(houseRect.right + 5, houseRect.top)
      ..close();
    canvas.drawPath(
      roof,
      Paint()
        ..color = after ? const Color(0xFFA65239) : const Color(0xFF191C23),
    );
    // Warm lit window
    canvas.drawRect(
      Rect.fromLTWH(
        houseRect.left + houseRect.width * 0.36,
        houseRect.top + houseRect.height * 0.34,
        houseRect.width * 0.28,
        houseRect.height * 0.34,
      ),
      Paint()
        ..color = after ? const Color(0xFFFFD87D) : const Color(0xFF333845),
    );
  }

  /// 3. SETEL WARNA — Before: flat desaturated neutral coast | After: rich turquoise & golden-hour HSL
  void _paintColorGradeSample(Canvas canvas, Size size, bool after) {
    final horizonY = size.height * 0.54;

    // Sky gradient
    final skyRect = Rect.fromLTWH(0, 0, size.width, horizonY);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: after
              ? const [Color(0xFF1C5F8F), Color(0xFFE27C4F), Color(0xFFFFC971)]
              : const [Color(0xFF6B7178), Color(0xFF8C9094), Color(0xFFA8AAAD)],
        ).createShader(skyRect),
    );

    // Clouds
    final cloudPaint = Paint()
      ..color = after
          ? const Color(0xFFFFD7A3).withValues(alpha: 0.72)
          : const Color(0xFFC5C7CA).withValues(alpha: 0.55)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawOval(
      Rect.fromLTWH(size.width * 0.12, size.height * 0.16, size.width * 0.36, 14),
      cloudPaint,
    );
    canvas.drawOval(
      Rect.fromLTWH(size.width * 0.54, size.height * 0.24, size.width * 0.34, 12),
      cloudPaint,
    );

    // Ocean & turquoise lagoon
    final seaRect =
        Rect.fromLTWH(0, horizonY, size.width, size.height - horizonY);
    canvas.drawRect(
      seaRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: after
              ? const [Color(0xFF1AB5AE), Color(0xFF0E7C86), Color(0xFF0A495C)]
              : const [Color(0xFF777C80), Color(0xFF5D6266), Color(0xFF474B4F)],
        ).createShader(seaRect),
    );

    // Water shimmer lines
    final shimmerPaint = Paint()
      ..color = after
          ? const Color(0xFFFFDE9E).withValues(alpha: 0.65)
          : const Color(0xFFB4B7BA).withValues(alpha: 0.32)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final y = horizonY + 8 + i * 9.0;
      final w = size.width * (0.26 - i * 0.035);
      canvas.drawLine(
        Offset(size.width * 0.52 - w * 0.5, y),
        Offset(size.width * 0.52 + w * 0.5, y),
        shimmerPaint,
      );
    }

    // Coastal emerald headland cliffs on left & right
    final cliffLeft = Path()
      ..moveTo(0, horizonY + 4)
      ..lineTo(0, horizonY - size.height * 0.18)
      ..quadraticBezierTo(
        size.width * 0.18,
        horizonY - size.height * 0.14,
        size.width * 0.34,
        horizonY + 6,
      )
      ..close();
    canvas.drawPath(
      cliffLeft,
      Paint()
        ..color = after ? const Color(0xFF1C7A52) : const Color(0xFF5B605E),
    );

    final cliffRight = Path()
      ..moveTo(size.width, horizonY + 8)
      ..lineTo(size.width, horizonY - size.height * 0.14)
      ..quadraticBezierTo(
        size.width * 0.80,
        horizonY - size.height * 0.08,
        size.width * 0.66,
        horizonY + 8,
      )
      ..close();
    canvas.drawPath(
      cliffRight,
      Paint()
        ..color = after ? const Color(0xFF155E43) : const Color(0xFF4F5452),
    );
  }

  /// 4. POLES WAJAH — Before: dull uneven skin shadows & texture spots | After: luminous smooth studio portrait
  void _paintRetouchSample(Canvas canvas, Size size, bool after) {
    final rect = Offset.zero & size;
    // Soft editorial portrait backdrop
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 0.95,
          colors: after
              ? const [Color(0xFF4B423D), Color(0xFF24201E)]
              : const [Color(0xFF2E3136), Color(0xFF17191D)],
        ).createShader(rect),
    );

    final cx = size.width * 0.50;
    final headCy = size.height * 0.44;
    final headRx = size.width * 0.19;
    final headRy = size.height * 0.25;

    // Hair silhouette back
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, headCy + 2),
        width: headRx * 2.48,
        height: headRy * 2.38,
      ),
      Paint()
        ..color = after ? const Color(0xFF231915) : const Color(0xFF1B1A1C),
    );

    // Shoulders & studio turtleneck
    final shoulders = Path()
      ..moveTo(cx - headRx * 2.1, size.height)
      ..quadraticBezierTo(
        cx - headRx * 1.4,
        headCy + headRy * 1.15,
        cx - headRx * 0.55,
        headCy + headRy * 1.05,
      )
      ..lineTo(cx + headRx * 0.55, headCy + headRy * 1.05)
      ..quadraticBezierTo(
        cx + headRx * 1.4,
        headCy + headRy * 1.15,
        cx + headRx * 2.1,
        size.height,
      )
      ..close();
    canvas.drawPath(
      shoulders,
      Paint()
        ..color = after ? const Color(0xFF2E2A2B) : const Color(0xFF222429),
    );

    // Neck
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(cx, headCy + headRy * 0.95),
        width: headRx * 0.72,
        height: headRy * 0.65,
      ),
      Paint()
        ..color = after ? const Color(0xFFDDA885) : const Color(0xFFA88672),
    );

    // Face oval with realistic studio lighting gradient
    final faceRect = Rect.fromCenter(
      center: Offset(cx, headCy),
      width: headRx * 2.0,
      height: headRy * 2.0,
    );
    canvas.drawOval(
      faceRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.15, -0.25),
          radius: 0.95,
          colors: after
              ? const [
                  Color(0xFFFAD0B2),
                  Color(0xFFE7B28F),
                  Color(0xFFC98F6D),
                ]
              : const [
                  Color(0xFFC9A490),
                  Color(0xFFA98370),
                  Color(0xFF7D5D4F),
                ],
        ).createShader(faceRect),
    );

    // Hair bangs curve
    final bangs = Path()
      ..moveTo(cx - headRx * 1.05, headCy - headRy * 0.20)
      ..quadraticBezierTo(
        cx - headRx * 0.40,
        headCy - headRy * 0.85,
        cx + headRx * 0.15,
        headCy - headRy * 0.72,
      )
      ..quadraticBezierTo(
        cx + headRx * 0.75,
        headCy - headRy * 0.62,
        cx + headRx * 1.05,
        headCy - headRy * 0.12,
      )
      ..quadraticBezierTo(
        cx + headRx * 1.1,
        headCy - headRy * 1.2,
        cx,
        headCy - headRy * 1.18,
      )
      ..quadraticBezierTo(
        cx - headRx * 1.1,
        headCy - headRy * 1.18,
        cx - headRx * 1.05,
        headCy - headRy * 0.20,
      )
      ..close();
    canvas.drawPath(
      bangs,
      Paint()
        ..color = after ? const Color(0xFF261B16) : const Color(0xFF1B1A1C),
    );

    // Eyes & gentle eyebrows
    final eyeY = headCy - headRy * 0.06;
    final eyeDx = headRx * 0.38;
    final eyePaint = Paint()..color = const Color(0xFF231A17);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx - eyeDx, eyeY), width: 6.5, height: 4.0),
      eyePaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + eyeDx, eyeY), width: 6.5, height: 4.0),
      eyePaint,
    );
    if (after) {
      // Bright catchlight sparkles in eyes
      canvas.drawCircle(
        Offset(cx - eyeDx + 1.2, eyeY - 0.8),
        1.1,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(cx + eyeDx + 1.2, eyeY - 0.8),
        1.1,
        Paint()..color = Colors.white,
      );
    }

    // Subtle smile lip arc
    final smilePath = Path()
      ..moveTo(cx - headRx * 0.28, headCy + headRy * 0.42)
      ..quadraticBezierTo(
        cx,
        headCy + headRy * 0.56,
        cx + headRx * 0.28,
        headCy + headRy * 0.42,
      );
    canvas.drawPath(
      smilePath,
      Paint()
        ..color = after ? const Color(0xFFC56C63) : const Color(0xFF8C5B55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    if (!after) {
      // Visible harsh under-eye dark circles + uneven spots on Before side
      final shadowPaint = Paint()
        ..color = const Color(0xFF533931).withValues(alpha: 0.48)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx - eyeDx, eyeY + 5.2),
          width: 10,
          height: 4.5,
        ),
        shadowPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + eyeDx, eyeY + 5.2),
          width: 10,
          height: 4.5,
        ),
        shadowPaint,
      );
      final spotPaint = Paint()
        ..color = const Color(0xFF7D4B41).withValues(alpha: 0.65);
      canvas.drawCircle(Offset(cx - headRx * 0.45, headCy + 6), 2.1, spotPaint);
      canvas.drawCircle(Offset(cx - headRx * 0.28, headCy + 12), 1.6, spotPaint);
      canvas.drawCircle(Offset(cx - headRx * 0.52, headCy - 3), 1.5, spotPaint);
      canvas.drawCircle(Offset(cx - headRx * 0.16, headCy - 14), 1.6, spotPaint);
    } else {
      // Soft luminous rosy-warm glow on cheek + subtle sparkle highlight
      final glowPaint = Paint()
        ..color = const Color(0xFFFFBBA2).withValues(alpha: 0.34)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(Offset(cx + headRx * 0.42, headCy + 7), 8, glowPaint);
      canvas.drawCircle(Offset(cx - headRx * 0.42, headCy + 7), 8, glowPaint);
      _drawSparkle(
        canvas,
        Offset(cx + headRx * 1.18, headCy - headRy * 0.48),
        5.5,
        const Color(0xFFFFEBC2),
      );
    }
  }

  /// 5. KELOLA PRESET — Before: flat daylight street | After: cinematic filmic Teal & Warm Amber look
  void _paintPresetsSample(Canvas canvas, Size size, bool after) {
    final rect = Offset.zero & size;
    // Atmospheric urban dusk sky
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: after
              ? const [Color(0xFF0A2233), Color(0xFF174A5A), Color(0xFF285963)]
              : const [Color(0xFF788492), Color(0xFF9BA5B0), Color(0xFFB5BCC3)],
        ).createShader(rect),
    );

    // Left & right city buildings framing alley
    final bLeft = Rect.fromLTWH(0, size.height * 0.16, size.width * 0.34, size.height * 0.84);
    final bRight = Rect.fromLTWH(size.width * 0.64, size.height * 0.10, size.width * 0.36, size.height * 0.90);
    canvas.drawRect(
      bLeft,
      Paint()..color = after ? const Color(0xFF0E1D28) : const Color(0xFF555E68),
    );
    canvas.drawRect(
      bRight,
      Paint()..color = after ? const Color(0xFF11222E) : const Color(0xFF4A535D),
    );

    // Wet street perspective floor
    final road = Path()
      ..moveTo(size.width * 0.30, size.height * 0.66)
      ..lineTo(size.width * 0.68, size.height * 0.66)
      ..lineTo(size.width * 0.95, size.height)
      ..lineTo(size.width * 0.05, size.height)
      ..close();
    canvas.drawPath(
      road,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: after
              ? const [Color(0xFF173642), Color(0xFF0A141D)]
              : const [Color(0xFF70777F), Color(0xFF596068)],
        ).createShader(rect),
    );

    // Warm café window & streetlamp reflections (dramatic Amber-Teal LUT pop in After)
    final lampPos = Offset(size.width * 0.72, size.height * 0.42);
    if (after) {
      canvas.drawCircle(
        lampPos,
        24,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFB24C).withValues(alpha: 0.95),
              const Color(0xFFFF7A29).withValues(alpha: 0.32),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: lampPos, radius: 24)),
      );
      // Amber reflection streak on wet street
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * 0.68, size.height * 0.84),
          width: 24,
          height: 8,
        ),
        Paint()
          ..color = const Color(0xFFFF9C3B).withValues(alpha: 0.62)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: lampPos, width: 14, height: 18),
        const Radius.circular(3),
      ),
      Paint()
        ..color = after ? const Color(0xFFFFD68A) : const Color(0xFFD5D9DD),
    );
    // Left building lit windows
    for (var row = 0; row < 2; row++) {
      canvas.drawRect(
        Rect.fromLTWH(
          size.width * 0.10,
          size.height * (0.34 + row * 0.18),
          12,
          10,
        ),
        Paint()
          ..color = after
              ? const Color(0xFFFFBE6B).withValues(alpha: 0.85)
              : const Color(0xFFC2C8CE),
      );
    }

    // Subtle filmic vignette overlay on After side
    if (after) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            radius: 0.85,
            colors: [
              Colors.transparent,
              Colors.black.withValues(alpha: 0.38),
            ],
          ).createShader(rect),
      );
    }
  }

  /// 6. HAPUS OBJEK — Before: serene boardwalk with bright orange cone + brush highlight | After: spotless path
  void _paintObjectRemovalSample(Canvas canvas, Size size, bool after) {
    final horizonY = size.height * 0.52;

    // Clean morning coastal sky
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, horizonY),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4F87B5), Color(0xFF9AC2DC), Color(0xFFE7DFD3)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, horizonY)),
    );

    // Calm turquoise sea strip
    canvas.drawRect(
      Rect.fromLTWH(0, horizonY, size.width, size.height * 0.16),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2D7D94), Color(0xFF4CA0B3)],
        ).createShader(Rect.fromLTWH(0, horizonY, size.width, size.height * 0.16)),
    );

    // Clean wooden boardwalk / sand promenade foreground
    final deckY = horizonY + size.height * 0.15;
    canvas.drawRect(
      Rect.fromLTWH(0, deckY, size.width, size.height - deckY),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFDCC9AE), Color(0xFFBFA685)],
        ).createShader(Rect.fromLTWH(0, deckY, size.width, size.height - deckY)),
    );

    // Perspective plank lines on promenade
    final plankPaint = Paint()
      ..color = const Color(0xFF9E8669).withValues(alpha: 0.45)
      ..strokeWidth = 1.0;
    for (var i = 1; i <= 3; i++) {
      final y = deckY + (size.height - deckY) * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), plankPaint);
    }

    if (!after) {
      // Stray unwanted bright red/orange traffic cone on the left-center walkway
      final coneBaseX = size.width * 0.30;
      final coneBaseY = size.height * 0.84;

      // Ground shadow
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(coneBaseX + 3, coneBaseY + 2),
          width: 26,
          height: 6,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.25),
      );

      // Cone base & body
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(coneBaseX, coneBaseY),
            width: 24,
            height: 5,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFFD94326),
      );
      final coneBody = Path()
        ..moveTo(coneBaseX - 9, coneBaseY - 1)
        ..lineTo(coneBaseX - 2.5, coneBaseY - 26)
        ..lineTo(coneBaseX + 2.5, coneBaseY - 26)
        ..lineTo(coneBaseX + 9, coneBaseY - 1)
        ..close();
      canvas.drawPath(coneBody, Paint()..color = const Color(0xFFFF5733));

      // Reflective white stripe on cone
      final stripe = Path()
        ..moveTo(coneBaseX - 5.5, coneBaseY - 12)
        ..lineTo(coneBaseX - 3.8, coneBaseY - 18)
        ..lineTo(coneBaseX + 3.8, coneBaseY - 18)
        ..lineTo(coneBaseX + 5.5, coneBaseY - 12)
        ..close();
      canvas.drawPath(stripe, Paint()..color = Colors.white);

      // Smart eraser brush selection halo around unwanted object
      canvas.drawCircle(
        Offset(coneBaseX, coneBaseY - 12),
        17,
        Paint()..color = const Color(0xFFFF3B6B).withValues(alpha: 0.26),
      );
      canvas.drawCircle(
        Offset(coneBaseX, coneBaseY - 12),
        17,
        Paint()
          ..color = const Color(0xFFFF5C87)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    } else {
      // Clean spotless promenade with crisp subtle sparkle indicators showing object vanished
      _drawSparkle(
        canvas,
        Offset(size.width * 0.74, size.height * 0.72),
        6.5,
        Colors.white,
      );
      _drawSparkle(
        canvas,
        Offset(size.width * 0.84, size.height * 0.62),
        4.0,
        const Color(0xFFFFF4D6),
      );
    }
  }

  void _drawSparkle(Canvas canvas, Offset center, double r, Color color) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final ang = i * math.pi / 4;
      final rad = i.isEven ? r : r * 0.28;
      final pt = Offset(
        center.dx + math.cos(ang) * rad,
        center.dy + math.sin(ang) * rad,
      );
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
  bool shouldRepaint(covariant _StudioSampleScenePainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.isAfter != isAfter;
}
