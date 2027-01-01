import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../models/creative_layer.dart';

const layerFamilies = [
  'sans-serif',
  'serif',
  'monospace',
  'cursive',
  'sans-serif-condensed',
];

class CreativePainter extends CustomPainter {
  CreativePainter(
    this.layers, {
    this.photos = const {},
    this.selected = -1,
    this.split,
  }) : super(repaint: split);
  final List<CreativeLayer> layers;
  final Map<String, ui.Image> photos;
  final int selected;
  final ValueListenable<double>? split;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        (split?.value ?? 0) * size.width,
        0,
        size.width,
        size.height,
      ),
    );
    for (var i = 0; i < layers.length; i++) {
      final layer = layers[i];
      if (layer.hidden) continue;
      canvas.save();
      if (layer.blend != LayerBlend.normal) {
        canvas.saveLayer(
          Offset.zero & size,
          Paint()..blendMode = BlendMode.values.byName(layer.blend.name),
        );
      }
      canvas.translate(layer.x * size.width, layer.y * size.height);
      canvas.rotate(layer.angle * math.pi / 180);
      final bounds = _draw(canvas, size, layer);
      final photo = photos[layer.photo];
      if (photo != null) {
        canvas.drawImageRect(
          photo,
          Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
          bounds,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..color = Colors.white.withValues(alpha: layer.opacity),
        );
      }
      if (layer.blend != LayerBlend.normal) {
        canvas.restore();
        canvas.translate(layer.x * size.width, layer.y * size.height);
        canvas.rotate(layer.angle * math.pi / 180);
      }
      if (i == selected) {
        final rect = bounds.inflate(3);
        canvas.drawRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.black54
            ..strokeWidth = 3,
        );
        canvas.drawRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.white
            ..strokeWidth = 1.3,
        );
        for (final point in [
          rect.topLeft,
          rect.topRight,
          rect.bottomRight,
          rect.bottomLeft,
        ]) {
          canvas.drawCircle(point, 6, Paint()..color = Colors.black54);
          canvas.drawCircle(point, 4.5, Paint()..color = Colors.white);
        }
      }
      canvas.restore();
    }
    canvas.restore();
  }

  static Rect selectionBounds(CreativeLayer layer, Size size) {
    final rect = _draw(null, size, layer).inflate(3);
    final transform = Matrix4.identity()
      ..translateByDouble(layer.x * size.width, layer.y * size.height, 0, 1)
      ..rotateZ(layer.angle * math.pi / 180);
    return MatrixUtils.transformRect(transform, rect);
  }

  static bool nearCorner(CreativeLayer layer, Size size, Offset point) {
    final delta = point - Offset(layer.x * size.width, layer.y * size.height);
    final angle = layer.angle * math.pi / 180;
    final local = Offset(
      delta.dx * math.cos(angle) + delta.dy * math.sin(angle),
      delta.dy * math.cos(angle) - delta.dx * math.sin(angle),
    );
    final rect = _draw(null, size, layer).inflate(3);
    return [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight].any(
      (corner) =>
          (local - corner).distance < math.min(18, corner.distance * .55),
    );
  }

  static Iterable<int> hits(
    List<CreativeLayer> layers,
    Size size,
    Offset point,
  ) sync* {
    for (var i = layers.length - 1; i >= 0; i--) {
      final layer = layers[i];
      if (!layer.editable) continue;
      final delta = point - Offset(layer.x * size.width, layer.y * size.height);
      final angle = layer.angle * math.pi / 180;
      final local = Offset(
        delta.dx * math.cos(angle) + delta.dy * math.sin(angle),
        delta.dy * math.cos(angle) - delta.dx * math.sin(angle),
      );
      if (_draw(null, size, layer).inflate(20).contains(local)) yield i;
    }
  }

  static Rect _draw(Canvas? canvas, Size frame, CreativeLayer l) {
    final unit = frame.shortestSide * l.size;
    if (l.photo.isNotEmpty) {
      return Rect.fromCenter(
        center: Offset.zero,
        width: unit,
        height: unit / l.aspect,
      );
    }
    final color = Color(l.color).withValues(alpha: l.opacity);
    final bg = Color(l.background).withValues(alpha: l.opacity);
    if (l.kind != LayerKind.text) {
      final h = unit / 2;
      final path = Path();
      final rect = Rect.fromLTRB(-h, -h, h, h);
      switch (l.kind) {
        case LayerKind.arrow:
          path
            ..moveTo(-h, 0)
            ..lineTo(h, 0)
            ..moveTo(h * .44, -h * .5)
            ..lineTo(h, 0)
            ..lineTo(h * .44, h * .5);
        case LayerKind.line:
          path
            ..moveTo(-h, 0)
            ..lineTo(h, 0);
        case LayerKind.box:
          path.addRect(rect);
        case LayerKind.circle:
          path.addOval(rect);
        case LayerKind.triangle:
          path
            ..moveTo(0, -h)
            ..lineTo(h, h)
            ..lineTo(-h, h)
            ..close();
        case LayerKind.star:
          for (int i = 0; i < 10; i++) {
            final r = i.isEven ? h : h * .45;
            final a = i * math.pi / 5;
            if (i == 0) {
              path.moveTo(0, -h);
            } else {
              path.lineTo(r * math.sin(a), -r * math.cos(a));
            }
          }
          path.close();
        case LayerKind.heart:
          path
            ..moveTo(0, h)
            ..cubicTo(-2 * h, -h * .35, -h * .5, -h * 1.45, 0, -h * .55)
            ..cubicTo(h * .5, -h * 1.45, 2 * h, -h * .35, 0, h)
            ..close();
        case LayerKind.text:
          break;
      }
      final fill =
          l.filled && l.kind != LayerKind.arrow && l.kind != LayerKind.line;
      canvas?.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = unit * math.max(.01, l.stroke),
      );
      return rect;
    }
    TextPainter make(bool outline) {
      final paint = Paint()..color = outline ? bg : color;
      if (outline) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit * l.stroke
          ..strokeJoin = StrokeJoin.round;
      }
      return TextPainter(
        text: TextSpan(
          text: l.text,
          style: TextStyle(
            fontSize: unit,
            fontFamily: layerFamilies[l.font.index],
            foreground: paint,
            fontStyle: l.italic ? FontStyle.italic : FontStyle.normal,
            fontWeight: l.bold ? FontWeight.bold : FontWeight.normal,
            height: l.height,
            letterSpacing: l.spacing * unit,
            decoration: TextDecoration.combine([
              if (l.underline) TextDecoration.underline,
              if (l.strike) TextDecoration.lineThrough,
            ]),
            decorationColor: color,
            shadows: l.shadow && !outline
                ? [
                    Shadow(
                      color: Colors.black.withValues(alpha: l.opacity * .8),
                      offset: Offset(unit * .04, unit * .06),
                      blurRadius: unit * .09,
                    ),
                  ]
                : null,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: [TextAlign.left, TextAlign.center, TextAlign.right][l.align],
      )..layout(maxWidth: math.max(1, frame.width * .94 - unit * .6));
    }

    final text = make(false);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: text.width + unit * .54,
      height: text.height + unit * .22,
    );
    if (canvas != null) {
      if (l.badge != TextBadge.none) {
        final paint = Paint()..color = bg;
        if (l.badge == TextBadge.outline) {
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = unit * .045;
        }
        if (l.badge == TextBadge.gradient) {
          paint.shader = LinearGradient(
            colors: [
              bg,
              bg.withValues(alpha: l.opacity * .2),
            ],
          ).createShader(rect);
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect,
            Radius.circular(
              l.badge == TextBadge.pill ? rect.height / 2 : unit * .12,
            ),
          ),
          paint,
        );
      }
      final offset = Offset(-text.width / 2, -text.height / 2);
      if (l.stroke > 0) {
        final outline = make(true);
        outline.paint(canvas, offset);
        outline.dispose();
      }
      text.paint(canvas, offset);
    }
    text.dispose();
    return rect;
  }

  @override
  bool shouldRepaint(CreativePainter old) =>
      old.photos != photos ||
      old.layers != layers ||
      old.selected != selected ||
      old.split != split;
}

/// Rasterize only a bounded tile at a time, at the actual export resolution.
Future<ui.Image> creativeTile(
  List<CreativeLayer> layers,
  Size size,
  int x,
  int y,
  int w,
  int h,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..translate(-x.toDouble(), -y.toDouble());
  CreativePainter(layers).paint(canvas, size);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(w, h);
  } finally {
    picture.dispose();
  }
}
