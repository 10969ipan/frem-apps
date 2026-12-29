import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/edit_config.dart';

class CuteStickerSpec {
  const CuteStickerSpec({
    required this.key,
    required this.label,
  });

  final String key;
  final String label;
}

/// Curated set of 16 cute studio vector stickers rendered crisply on Canvas
/// (both live preview and full-resolution export without OS emoji mismatch).
const List<CuteStickerSpec> kFremCuteStickers = [
  CuteStickerSpec(key: 'sparkle', label: 'Kilau'),
  CuteStickerSpec(key: 'heart', label: 'Hati'),
  CuteStickerSpec(key: 'sakura', label: 'Sakura'),
  CuteStickerSpec(key: 'cloud', label: 'Awan'),
  CuteStickerSpec(key: 'bow', label: 'Pita'),
  CuteStickerSpec(key: 'cat', label: 'Kucing'),
  CuteStickerSpec(key: 'rainbow', label: 'Pelangi'),
  CuteStickerSpec(key: 'strawberry', label: 'Stroberi'),
  CuteStickerSpec(key: 'sun', label: 'Mentari'),
  CuteStickerSpec(key: 'moon', label: 'Bulan'),
  CuteStickerSpec(key: 'butterfly', label: 'Kupu'),
  CuteStickerSpec(key: 'crown', label: 'Mahkota'),
  CuteStickerSpec(key: 'paw', label: 'Jejak'),
  CuteStickerSpec(key: 'daisy', label: 'Bunga'),
  CuteStickerSpec(key: 'love_tag', label: 'LOVE'),
  CuteStickerSpec(key: 'cute_tag', label: 'CUTE'),
];

/// Interactive & WYSIWYG Frame + Cute Stickers overlay placed directly on top
/// of the photo canvas in Editor & Export Preview.
class FrameStickerOverlay extends StatefulWidget {
  const FrameStickerOverlay({
    required this.adjustment,
    this.interactive = false,
    this.selectedStickerId,
    this.onSelectSticker,
    this.onUpdateSticker,
    this.onDeleteSticker,
    this.onDragStart,
    this.onDragEnd,
    super.key,
  });

  final FrameStickerAdjustment adjustment;
  final bool interactive;
  final String? selectedStickerId;
  final ValueChanged<String?>? onSelectSticker;
  final ValueChanged<StickerItem>? onUpdateSticker;
  final ValueChanged<String>? onDeleteSticker;
  final VoidCallback? onDragStart;
  final VoidCallback? onDragEnd;

  /// Pre-renders the exact Frame + Stickers layer to transparent RGBA bytes
  /// so [FremExportPipeline] composites pixel-identical overlays in the Isolate.
  static Future<Uint8List?> renderToRgbaBytes(
    FrameStickerAdjustment adjustment,
    int width,
    int height,
  ) async {
    if (!adjustment.isActive || width <= 0 || height <= 0) return null;
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final size = Size(width.toDouble(), height.toDouble());
      FrameStickerPainter(adjustment: adjustment).paint(canvas, size);
      final picture = recorder.endRecording();
      final img = await picture.toImage(width, height);
      final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      img.dispose();
      picture.dispose();
      return bd?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  @override
  State<FrameStickerOverlay> createState() => _FrameStickerOverlayState();
}

class _FrameStickerOverlayState extends State<FrameStickerOverlay> {
  String? _draggingId;

  @override
  Widget build(BuildContext context) {
    final adj = widget.adjustment;
    if (!adj.isActive) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final baseStickerPx = (size.shortestSide * 0.22).clamp(32.0, 120.0);

        return Stack(
          fit: StackFit.expand,
          children: [
            // Frame layer (always non-intercepting so gestures reach stickers/photo)
            IgnorePointer(
              child: CustomPaint(
                painter: FrameStickerPainter(
                  adjustment: adj,
                  paintStickers: !widget.interactive,
                ),
                size: Size.infinite,
              ),
            ),

            // Interactive sticker handles when Frame & Sticker tab is active
            if (widget.interactive) ...[
              // Tap empty canvas to deselect active sticker
              if (widget.selectedStickerId != null)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => widget.onSelectSticker?.call(null),
                  ),
                ),
              for (final st in adj.stickers)
                _buildInteractiveSticker(st, size, baseStickerPx),
            ],
          ],
        );
      },
    );
  }

  Widget _buildInteractiveSticker(
    StickerItem st,
    Size canvasSize,
    double basePx,
  ) {
    final boxSize = (basePx * st.scale).clamp(28.0, canvasSize.shortestSide * 0.65);
    final cx = st.x * canvasSize.width;
    final cy = st.y * canvasSize.height;
    final selected = widget.selectedStickerId == st.id;

    return Positioned(
      left: cx - boxSize * 0.5 - 10,
      top: cy - boxSize * 0.5 - 10,
      width: boxSize + 20,
      height: boxSize + 20,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSelectSticker?.call(st.id),
        onPanStart: (_) {
          _draggingId = st.id;
          widget.onSelectSticker?.call(st.id);
          widget.onDragStart?.call();
        },
        onPanUpdate: (details) {
          if (_draggingId != st.id) return;
          final nx = (st.x + details.delta.dx / math.max(1.0, canvasSize.width))
              .clamp(0.06, 0.94);
          final ny = (st.y + details.delta.dy / math.max(1.0, canvasSize.height))
              .clamp(0.06, 0.94);
          widget.onUpdateSticker?.call(st.copyWith(x: nx, y: ny));
        },
        onPanEnd: (_) {
          _draggingId = null;
          widget.onDragEnd?.call();
        },
        onPanCancel: () {
          _draggingId = null;
          widget.onDragEnd?.call();
        },
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: st.rotation,
              child: Container(
                width: boxSize,
                height: boxSize,
                decoration: selected
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.92),
                          width: 1.4,
                        ),
                        color: Colors.black.withValues(alpha: 0.10),
                      )
                    : null,
                padding: const EdgeInsets.all(4),
                child: CustomPaint(
                  painter: CuteStickerIconPainter(stickerKey: st.stickerKey),
                ),
              ),
            ),
            if (selected)
              Positioned(
                top: 0,
                right: 0,
                child: GestureDetector(
                  onTap: () => widget.onDeleteSticker?.call(st.id),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Paints both Studio Frames and Cute Stickers identically for Live Canvas & Export.
class FrameStickerPainter extends CustomPainter {
  const FrameStickerPainter({
    required this.adjustment,
    this.paintStickers = true,
  });

  final FrameStickerAdjustment adjustment;
  final bool paintStickers;

  @override
  void paint(Canvas canvas, Size size) {
    _paintFrame(canvas, size, adjustment.frameStyle, adjustment.frameThickness);
    if (paintStickers && adjustment.stickers.isNotEmpty) {
      final basePx = size.shortestSide * 0.22;
      for (final st in adjustment.stickers) {
        final boxSize =
            (basePx * st.scale).clamp(24.0, size.shortestSide * 0.65);
        final cx = st.x * size.width;
        final cy = st.y * size.height;
        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(st.rotation);
        canvas.translate(-boxSize * 0.5, -boxSize * 0.5);
        CuteStickerIconPainter.paintSticker(
          canvas,
          Size(boxSize, boxSize),
          st.stickerKey,
        );
        canvas.restore();
      }
    }
  }

  void _paintFrame(
    Canvas canvas,
    Size size,
    StudioFrameStyle style,
    double thicknessFrac,
  ) {
    if (style == StudioFrameStyle.none) return;
    final short = size.shortestSide;
    final border = (short * thicknessFrac.clamp(0.02, 0.14)).clamp(4.0, short * 0.20);

    void drawMatBorder(
      double left,
      double top,
      double right,
      double bottom,
      Color color, {
      double innerRadius = 0,
      Color? innerStroke,
    }) {
      final outer = Path()..addRect(Offset.zero & size);
      final innerRect = Rect.fromLTRB(
        left,
        top,
        math.max(left + 4, size.width - right),
        math.max(top + 4, size.height - bottom),
      );
      final inner = innerRadius > 0
          ? (Path()
            ..addRRect(
              RRect.fromRectAndRadius(innerRect, Radius.circular(innerRadius)),
            ))
          : (Path()..addRect(innerRect));
      final framePath = Path.combine(PathOperation.difference, outer, inner);
      canvas.drawPath(framePath, Paint()..color = color);
      if (innerStroke != null) {
        canvas.drawPath(
          inner,
          Paint()
            ..color = innerStroke
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, short * 0.004),
        );
      }
    }

    switch (style) {
      case StudioFrameStyle.none:
        return;
      case StudioFrameStyle.minimalWhite:
        drawMatBorder(
          border,
          border,
          border,
          border,
          const Color(0xFFFAFAFA),
          innerStroke: Colors.black.withValues(alpha: 0.08),
        );
      case StudioFrameStyle.galleryBlack:
        drawMatBorder(
          border,
          border,
          border,
          border,
          const Color(0xFF0C0D10),
          innerStroke: Colors.white.withValues(alpha: 0.18),
        );
      case StudioFrameStyle.polaroid:
        final bottomChin = math.max(border * 3.1, short * 0.17);
        drawMatBorder(
          border,
          border,
          border,
          bottomChin,
          const Color(0xFFFDFBF7),
          innerStroke: const Color(0xFFD6D0C4),
        );
        // Subtle Polaroid minimalist studio mark on bottom chin
        final tp = TextPainter(
          text: TextSpan(
            text: 'F R E M   S T U D I O',
            style: TextStyle(
              color: const Color(0xFF5A564E),
              fontSize: (bottomChin * 0.22).clamp(8.0, 26.0),
              fontWeight: FontWeight.w500,
              letterSpacing: 1.5,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            (size.width - tp.width) * 0.5,
            size.height - bottomChin * 0.5 - tp.height * 0.5,
          ),
        );
      case StudioFrameStyle.instaxCream:
        final bottomChin = math.max(border * 2.5, short * 0.14);
        drawMatBorder(
          border * 1.1,
          border * 1.1,
          border * 1.1,
          bottomChin,
          const Color(0xFFF7EFE2),
          innerRadius: math.max(4.0, short * 0.02),
          innerStroke: const Color(0xFFDCCEB8),
        );
      case StudioFrameStyle.film35mm:
        final sideBand = math.max(border * 1.45, short * 0.085);
        final tbBand = math.max(border * 0.65, short * 0.032);
        drawMatBorder(
          sideBand,
          tbBand,
          sideBand,
          tbBand,
          const Color(0xFF101114),
          innerRadius: 2.0,
          innerStroke: const Color(0xFF2B2E35),
        );
        // Authentic 35mm sprocket holes along left & right edges
        final holeW = sideBand * 0.42;
        final holeH = holeW * 1.38;
        final step = holeH * 1.95;
        final holePaint = Paint()..color = const Color(0xFFE7E5E0);
        for (var y = tbBand + holeH * 0.5;
            y < size.height - tbBand - holeH;
            y += step) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH((sideBand - holeW) * 0.5, y, holeW, holeH),
              Radius.circular(holeW * 0.25),
            ),
            holePaint,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                size.width - sideBand + (sideBand - holeW) * 0.5,
                y,
                holeW,
                holeH,
              ),
              Radius.circular(holeW * 0.25),
            ),
            holePaint,
          );
        }
      case StudioFrameStyle.pastelCute:
        final pad = math.max(border * 1.15, short * 0.06);
        drawMatBorder(
          pad,
          pad,
          pad,
          pad * 1.2,
          const Color(0xFFFCE7F3),
          innerRadius: math.max(8.0, short * 0.045),
          innerStroke: const Color(0xFFF9A8D4),
        );
        // Tiny cute corner sparkles on the pastel frame
        final miniR = (pad * 0.34).clamp(4.0, 18.0);
        CuteStickerIconPainter.drawSparkleStar(
          canvas,
          Offset(pad * 0.52, pad * 0.52),
          miniR,
          const Color(0xFFF472B6),
        );
        CuteStickerIconPainter.drawSparkleStar(
          canvas,
          Offset(size.width - pad * 0.52, pad * 0.52),
          miniR,
          const Color(0xFFA78BFA),
        );
        CuteStickerIconPainter.drawMiniHeart(
          canvas,
          Offset(pad * 0.52, size.height - pad * 0.58),
          miniR * 0.9,
          const Color(0xFFFB7185),
        );
        CuteStickerIconPainter.drawSparkleStar(
          canvas,
          Offset(size.width - pad * 0.52, size.height - pad * 0.58),
          miniR,
          const Color(0xFFFBBF24),
        );
    }
  }

  @override
  bool shouldRepaint(covariant FrameStickerPainter oldDelegate) =>
      oldDelegate.adjustment != adjustment ||
      oldDelegate.paintStickers != paintStickers;
}

/// Crisp custom vector painter for all 16 cute stickers (used in picker grid,
/// interactive editor canvas, AND full-res export).
class CuteStickerIconPainter extends CustomPainter {
  const CuteStickerIconPainter({required this.stickerKey});

  final String stickerKey;

  @override
  void paint(Canvas canvas, Size size) {
    paintSticker(canvas, size, stickerKey);
  }

  static void paintSticker(Canvas canvas, Size size, String key) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    final r = size.shortestSide * 0.44;
    final strokeW = math.max(1.4, size.shortestSide * 0.042);

    switch (key) {
      case 'sparkle':
        drawSparkleStar(canvas, Offset(cx - r * 0.14, cy), r * 0.85, const Color(0xFFFFD84D));
        drawSparkleStar(canvas, Offset(cx + r * 0.58, cy - r * 0.48), r * 0.38, const Color(0xFFFFF2A6));
        drawSparkleStar(canvas, Offset(cx + r * 0.46, cy + r * 0.54), r * 0.28, const Color(0xFFFFA8D5));
      case 'heart':
        drawMiniHeart(canvas, Offset(cx, cy + r * 0.06), r * 0.95, const Color(0xFFFF5C8A));
        canvas.drawCircle(
          Offset(cx - r * 0.28, cy - r * 0.22),
          r * 0.13,
          Paint()..color = Colors.white.withValues(alpha: 0.65),
        );
      case 'sakura':
        for (var i = 0; i < 5; i++) {
          canvas.save();
          canvas.translate(cx, cy);
          canvas.rotate(i * 2 * math.pi / 5);
          final petal = Path()
            ..moveTo(0, 0)
            ..cubicTo(-r * 0.38, -r * 0.35, -r * 0.30, -r * 0.98, 0, -r * 0.85)
            ..cubicTo(r * 0.30, -r * 0.98, r * 0.38, -r * 0.35, 0, 0)
            ..close();
          canvas.drawPath(petal, Paint()..color = const Color(0xFFFFB7D5));
          canvas.drawPath(
            petal,
            Paint()
              ..color = const Color(0xFFF472B6)
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeW * 0.65,
          );
          canvas.restore();
        }
        canvas.drawCircle(Offset(cx, cy), r * 0.20, Paint()..color = const Color(0xFFFDE047));
      case 'cloud':
        final cPaint = Paint()..color = const Color(0xFFF0F9FF);
        final outPaint = Paint()
          ..color = const Color(0xFF7DD3FC)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW;
        final path = Path()
          ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy + r * 0.22), width: r * 1.75, height: r * 0.78),
            Radius.circular(r * 0.40),
          ))
          ..addOval(Rect.fromCircle(center: Offset(cx - r * 0.34, cy - r * 0.04), radius: r * 0.44))
          ..addOval(Rect.fromCircle(center: Offset(cx + r * 0.20, cy - r * 0.14), radius: r * 0.52));
        canvas.drawPath(path, cPaint);
        canvas.drawPath(path, outPaint);
        _drawKawaiiFace(canvas, Offset(cx, cy + r * 0.16), r * 0.42);
      case 'bow':
        final bowPaint = Paint()..color = const Color(0xFFFF7AA2);
        final bowStroke = Paint()
          ..color = const Color(0xFFBE185D)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW * 0.75;
        final leftWing = Path()
          ..moveTo(cx, cy)
          ..cubicTo(cx - r * 0.95, cy - r * 0.75, cx - r * 1.05, cy + r * 0.55, cx, cy + r * 0.10)
          ..close();
        final rightWing = Path()
          ..moveTo(cx, cy)
          ..cubicTo(cx + r * 0.95, cy - r * 0.75, cx + r * 1.05, cy + r * 0.55, cx, cy + r * 0.10)
          ..close();
        canvas.drawPath(leftWing, bowPaint);
        canvas.drawPath(rightWing, bowPaint);
        canvas.drawPath(leftWing, bowStroke);
        canvas.drawPath(rightWing, bowStroke);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, cy), width: r * 0.42, height: r * 0.38),
          Paint()..color = const Color(0xFFF43F5E),
        );
      case 'cat':
        // Cute kawaii white cat head with pink inner ears & blushing cheeks
        final catFill = Paint()..color = const Color(0xFFFFFAF5);
        final catStroke = Paint()
          ..color = const Color(0xFF3F3B3A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW;
        final leftEar = Path()
          ..moveTo(cx - r * 0.68, cy - r * 0.18)
          ..lineTo(cx - r * 0.72, cy - r * 0.88)
          ..lineTo(cx - r * 0.16, cy - r * 0.58)
          ..close();
        final rightEar = Path()
          ..moveTo(cx + r * 0.68, cy - r * 0.18)
          ..lineTo(cx + r * 0.72, cy - r * 0.88)
          ..lineTo(cx + r * 0.16, cy - r * 0.58)
          ..close();
        canvas.drawPath(leftEar, catFill);
        canvas.drawPath(rightEar, catFill);
        canvas.drawPath(leftEar, catStroke);
        canvas.drawPath(rightEar, catStroke);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, cy + r * 0.08), width: r * 1.56, height: r * 1.30),
          catFill,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, cy + r * 0.08), width: r * 1.56, height: r * 1.30),
          catStroke,
        );
        _drawKawaiiFace(canvas, Offset(cx, cy + r * 0.12), r * 0.50);
      case 'rainbow':
        const colors = [
          Color(0xFFFF6B8B),
          Color(0xFFFFB347),
          Color(0xFFFFE45E),
          Color(0xFF7AE582),
          Color(0xFF60A5FA),
        ];
        for (var i = 0; i < colors.length; i++) {
          final rad = r * (0.95 - i * 0.13);
          canvas.drawArc(
            Rect.fromCircle(center: Offset(cx, cy + r * 0.42), radius: rad),
            math.pi,
            math.pi,
            false,
            Paint()
              ..color = colors[i]
              ..style = PaintingStyle.stroke
              ..strokeWidth = r * 0.15
              ..strokeCap = StrokeCap.round,
          );
        }
        canvas.drawCircle(Offset(cx - r * 0.65, cy + r * 0.42), r * 0.28, Paint()..color = Colors.white);
        canvas.drawCircle(Offset(cx + r * 0.65, cy + r * 0.42), r * 0.28, Paint()..color = Colors.white);
      case 'strawberry':
        final berry = Path()
          ..moveTo(cx, cy + r * 0.92)
          ..cubicTo(cx - r * 0.95, cy + r * 0.35, cx - r * 0.85, cy - r * 0.58, cx, cy - r * 0.42)
          ..cubicTo(cx + r * 0.85, cy - r * 0.58, cx + r * 0.95, cy + r * 0.35, cx, cy + r * 0.92)
          ..close();
        canvas.drawPath(berry, Paint()..color = const Color(0xFFFF4D6D));
        // Cute green crown leaf
        final leaf = Path()
          ..moveTo(cx - r * 0.55, cy - r * 0.38)
          ..lineTo(cx - r * 0.18, cy - r * 0.82)
          ..lineTo(cx, cy - r * 0.55)
          ..lineTo(cx + r * 0.18, cy - r * 0.82)
          ..lineTo(cx + r * 0.55, cy - r * 0.38)
          ..close();
        canvas.drawPath(leaf, Paint()..color = const Color(0xFF4ADE80));
        final seedPaint = Paint()..color = const Color(0xFFFFF3B0);
        for (final pt in [
          Offset(-0.34, 0.02),
          Offset(0.34, 0.02),
          Offset(0.0, 0.48),
          Offset(-0.22, 0.36),
          Offset(0.22, 0.36),
        ]) {
          canvas.drawCircle(Offset(cx + pt.dx * r, cy + pt.dy * r), r * 0.055, seedPaint);
        }
        _drawKawaiiFace(canvas, Offset(cx, cy + r * 0.08), r * 0.35);
      case 'sun':
        final rayPaint = Paint()
          ..color = const Color(0xFFFBBF24)
          ..strokeWidth = strokeW * 1.15
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawLine(
            Offset(cx + math.cos(a) * r * 0.72, cy + math.sin(a) * r * 0.72),
            Offset(cx + math.cos(a) * r * 0.98, cy + math.sin(a) * r * 0.98),
            rayPaint,
          );
        }
        canvas.drawCircle(Offset(cx, cy), r * 0.58, Paint()..color = const Color(0xFFFDE047));
        _drawKawaiiFace(canvas, Offset(cx, cy + r * 0.04), r * 0.38);
      case 'moon':
        final moonOuter = Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r * 0.82));
        final moonCut = Path()
          ..addOval(Rect.fromCircle(center: Offset(cx + r * 0.36, cy - r * 0.24), radius: r * 0.68));
        final crescent = Path.combine(PathOperation.difference, moonOuter, moonCut);
        canvas.drawPath(crescent, Paint()..color = const Color(0xFFFEF08A));
        drawSparkleStar(canvas, Offset(cx + r * 0.45, cy - r * 0.35), r * 0.28, Colors.white);
      case 'butterfly':
        final w1 = Paint()..color = const Color(0xFFC084FC);
        final w2 = Paint()..color = const Color(0xFFF472B6);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx - r * 0.42, cy - r * 0.22), width: r * 0.85, height: r * 0.72), w1);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx + r * 0.42, cy - r * 0.22), width: r * 0.85, height: r * 0.72), w1);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx - r * 0.34, cy + r * 0.34), width: r * 0.62, height: r * 0.56), w2);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx + r * 0.34, cy + r * 0.34), width: r * 0.62, height: r * 0.56), w2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy + r * 0.04), width: r * 0.22, height: r * 1.0),
            Radius.circular(r * 0.12),
          ),
          Paint()..color = const Color(0xFF3B0764),
        );
      case 'crown':
        final crown = Path()
          ..moveTo(cx - r * 0.78, cy + r * 0.48)
          ..lineTo(cx - r * 0.88, cy - r * 0.36)
          ..lineTo(cx - r * 0.35, cy + r * 0.02)
          ..lineTo(cx, cy - r * 0.62)
          ..lineTo(cx + r * 0.35, cy + r * 0.02)
          ..lineTo(cx + r * 0.88, cy - r * 0.36)
          ..lineTo(cx + r * 0.78, cy + r * 0.48)
          ..close();
        canvas.drawPath(crown, Paint()..color = const Color(0xFFFACC15));
        canvas.drawCircle(Offset(cx, cy - r * 0.66), r * 0.13, Paint()..color = const Color(0xFFF43F5E));
        canvas.drawCircle(Offset(cx - r * 0.88, cy - r * 0.40), r * 0.11, Paint()..color = const Color(0xFF60A5FA));
        canvas.drawCircle(Offset(cx + r * 0.88, cy - r * 0.40), r * 0.11, Paint()..color = const Color(0xFF60A5FA));
      case 'paw':
        final pawPaint = Paint()..color = const Color(0xFFFFA6C9);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy + r * 0.26), width: r * 0.96, height: r * 0.76), pawPaint);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx - r * 0.58, cy - r * 0.16), width: r * 0.36, height: r * 0.46), pawPaint);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx - r * 0.20, cy - r * 0.44), width: r * 0.36, height: r * 0.48), pawPaint);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx + r * 0.20, cy - r * 0.44), width: r * 0.36, height: r * 0.48), pawPaint);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx + r * 0.58, cy - r * 0.16), width: r * 0.36, height: r * 0.46), pawPaint);
      case 'daisy':
        for (var i = 0; i < 8; i++) {
          canvas.save();
          canvas.translate(cx, cy);
          canvas.rotate(i * math.pi / 4);
          canvas.drawOval(
            Rect.fromCenter(center: Offset(0, -r * 0.52), width: r * 0.36, height: r * 0.68),
            Paint()..color = Colors.white,
          );
          canvas.restore();
        }
        canvas.drawCircle(Offset(cx, cy), r * 0.32, Paint()..color = const Color(0xFFFACC15));
      case 'love_tag':
        _drawBadgeSticker(canvas, size, 'LOVE', const Color(0xFFFF5C8A), Colors.white);
      case 'cute_tag':
        _drawBadgeSticker(canvas, size, 'CUTE', const Color(0xFFA78BFA), Colors.white);
      default:
        drawSparkleStar(canvas, Offset(cx, cy), r * 0.85, const Color(0xFFFFD84D));
    }
  }

  static void _drawKawaiiFace(Canvas canvas, Offset center, double scale) {
    final eyePaint = Paint()..color = const Color(0xFF27272A);
    canvas.drawCircle(Offset(center.dx - scale * 0.52, center.dy - scale * 0.08), scale * 0.14, eyePaint);
    canvas.drawCircle(Offset(center.dx + scale * 0.52, center.dy - scale * 0.08), scale * 0.14, eyePaint);
    // Cute rosy cheeks
    final cheek = Paint()..color = const Color(0xFFFF8FAB).withValues(alpha: 0.72);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(center.dx - scale * 0.72, center.dy + scale * 0.16), width: scale * 0.36, height: scale * 0.22),
      cheek,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(center.dx + scale * 0.72, center.dy + scale * 0.16), width: scale * 0.36, height: scale * 0.22),
      cheek,
    );
    // Tiny happy smile
    final smile = Path()
      ..moveTo(center.dx - scale * 0.22, center.dy + scale * 0.12)
      ..quadraticBezierTo(center.dx, center.dy + scale * 0.38, center.dx + scale * 0.22, center.dy + scale * 0.12);
    canvas.drawPath(
      smile,
      Paint()
        ..color = const Color(0xFF27272A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, scale * 0.11)
        ..strokeCap = StrokeCap.round,
    );
  }

  static void _drawBadgeSticker(
    Canvas canvas,
    Size size,
    String text,
    Color bg,
    Color fg,
  ) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width * 0.5, size.height * 0.5),
        width: size.width * 0.88,
        height: size.height * 0.48,
      ),
      Radius.circular(size.height * 0.24),
    );
    canvas.drawRRect(rect, Paint()..color = bg);
    canvas.drawRRect(
      rect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, size.shortestSide * 0.05),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: fg,
          fontSize: (size.shortestSide * 0.24).clamp(9.0, 48.0),
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset((size.width - tp.width) * 0.5, (size.height - tp.height) * 0.5),
    );
  }

  static void drawSparkleStar(Canvas canvas, Offset center, double r, Color color) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final rad = i.isEven ? r : r * 0.28;
      final x = center.dx + math.cos(a) * rad;
      final y = center.dy + math.sin(a) * rad;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  static void drawMiniHeart(Canvas canvas, Offset center, double r, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy + r * 0.72)
      ..cubicTo(
        center.dx - r * 1.15,
        center.dy + r * 0.05,
        center.dx - r * 0.95,
        center.dy - r * 0.92,
        center.dx,
        center.dy - r * 0.28,
      )
      ..cubicTo(
        center.dx + r * 0.95,
        center.dy - r * 0.92,
        center.dx + r * 1.15,
        center.dy + r * 0.05,
        center.dx,
        center.dy + r * 0.72,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CuteStickerIconPainter oldDelegate) =>
      oldDelegate.stickerKey != stickerKey;
}
