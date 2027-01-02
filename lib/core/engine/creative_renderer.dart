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
  'AbrilFatface',
  'Anton',
  'Bangers',
  'BebasNeue',
  'Courgette',
  'Lobster',
  'Orbitron',
  'Pacifico',
  'Righteous',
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
      canvas.save();
      canvas.scale(layer.stretchX, layer.stretchY);
      final bounds = _draw(canvas, size, layer);
      final photo = photos[layer.photo];
      if (photo != null) {
        canvas.save();
        if (layer.mask) canvas.clipPath(Path()..addOval(bounds));
        final imageRect = Rect.fromLTWH(
          0,
          0,
          photo.width.toDouble(),
          photo.height.toDouble(),
        );
        final cropped = Rect.fromCenter(
          center: imageRect.center,
          width: imageRect.width * (1 - 2 * layer.crop),
          height: imageRect.height * (1 - 2 * layer.crop),
        );
        canvas.drawImageRect(
          photo,
          cropped,
          bounds,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..color = Colors.white.withValues(alpha: layer.opacity),
        );
        canvas.restore();
      }
      canvas.restore();
      if (layer.blend != LayerBlend.normal) {
        canvas.restore();
        canvas.translate(layer.x * size.width, layer.y * size.height);
        canvas.rotate(layer.angle * math.pi / 180);
      }
      if (i == selected) {
        final rect = _stretch(bounds, layer).inflate(3);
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
          rect.centerLeft,
          rect.centerRight,
          rect.topCenter,
          rect.bottomCenter,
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
    final rect = _stretch(_draw(null, size, layer), layer).inflate(3);
    final transform = Matrix4.identity()
      ..translateByDouble(layer.x * size.width, layer.y * size.height, 0, 1)
      ..rotateZ(layer.angle * math.pi / 180);
    return MatrixUtils.transformRect(transform, rect);
  }

  static Rect _stretch(Rect rect, CreativeLayer layer) => Rect.fromLTRB(
    rect.left * layer.stretchX,
    rect.top * layer.stretchY,
    rect.right * layer.stretchX,
    rect.bottom * layer.stretchY,
  );

  static Offset? resizeHandle(CreativeLayer layer, Size size, Offset point) {
    final delta = point - Offset(layer.x * size.width, layer.y * size.height);
    final angle = layer.angle * math.pi / 180;
    final local = Offset(
      delta.dx * math.cos(angle) + delta.dy * math.sin(angle),
      delta.dy * math.cos(angle) - delta.dx * math.sin(angle),
    );
    final rect = _stretch(_draw(null, size, layer), layer).inflate(3);
    Offset? handle;
    double nearest = 18;
    for (final x in [-1.0, 0.0, 1.0]) {
      for (final y in [-1.0, 0.0, 1.0]) {
        if (x == 0 && y == 0) continue;
        final radius = Offset(x * rect.width / 2, y * rect.height / 2);
        final distance = (local - rect.center - radius).distance;
        if (distance < nearest && distance < radius.distance * .8) {
          nearest = distance;
          // Exclude the selection border from the object's resize radius.
          handle = Offset(x * (rect.width - 6) / 2, y * (rect.height - 6) / 2);
        }
      }
    }
    return handle;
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
      if (_stretch(
        _draw(null, size, layer),
        layer,
      ).inflate(20).contains(local)) {
        yield i;
      }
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
    if (l.path.length >= 4) {
      final points = l.path;
      final path = Path()..moveTo(points[0] * unit, points[1] * unit);
      if (l.bezier && points.length == 6) {
        path.quadraticBezierTo(
          points[2] * unit,
          points[3] * unit,
          points[4] * unit,
          points[5] * unit,
        );
      } else {
        for (int n = 2; n + 1 < points.length; n += 2) {
          path.lineTo(points[n] * unit, points[n + 1] * unit);
        }
      }
      final width = unit * math.max(.003, l.stroke);
      canvas?.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      return path.getBounds().inflate(width / 2);
    }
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
        case LayerKind.diamond:
        case LayerKind.pentagon:
        case LayerKind.hexagon:
        case LayerKind.octagon:
        case LayerKind.burst:
          final count = switch (l.kind) {
            LayerKind.diamond => 4,
            LayerKind.pentagon => 5,
            LayerKind.hexagon => 6,
            LayerKind.octagon => 8,
            _ => 24,
          };
          path.addPolygon([
            for (var i = 0; i < count; i++)
              Offset.fromDirection(
                2 * math.pi * i / count - math.pi / 2,
                count == 24 && i.isOdd ? h * .68 : h,
              ),
          ], true);
        case LayerKind.rounded:
          path.addRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(h * .35)),
          );
        case LayerKind.pill:
          path.addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(-h, -h * .5, h, h * .5),
              Radius.circular(h * .5),
            ),
          );
        case LayerKind.cross:
          path.addPolygon([
            for (final point in const [
              Offset(-.3, -1),
              Offset(.3, -1),
              Offset(.3, -.3),
              Offset(1, -.3),
              Offset(1, .3),
              Offset(.3, .3),
              Offset(.3, 1),
              Offset(-.3, 1),
              Offset(-.3, .3),
              Offset(-1, .3),
              Offset(-1, -.3),
              Offset(-.3, -.3),
            ])
              point * h,
          ], true);
        case LayerKind.bolt:
          path
            ..moveTo(.4 * h, -h)
            ..lineTo(-.78 * h, .14 * h)
            ..lineTo(-.15 * h, .14 * h)
            ..lineTo(-.4 * h, h)
            ..lineTo(.78 * h, -.14 * h)
            ..lineTo(.15 * h, -.14 * h)
            ..close();
        case LayerKind.speech:
          path
            ..moveTo(-h, -.8 * h)
            ..lineTo(h, -.8 * h)
            ..lineTo(h, .55 * h)
            ..lineTo(0, .55 * h)
            ..lineTo(-.6 * h, h)
            ..lineTo(-.6 * h, .55 * h)
            ..lineTo(-h, .55 * h)
            ..close();
        case LayerKind.moon:
          path
            ..moveTo(.3 * h, -h)
            ..cubicTo(-1.35 * h, -.9 * h, -1.05 * h, 1.7 * h, h, .65 * h)
            ..cubicTo(-.1 * h, .8 * h, -.5 * h, -.45 * h, .3 * h, -h)
            ..close();
        case LayerKind.doubleArrow:
          path
            ..moveTo(-h, 0)
            ..lineTo(-.35 * h, -.65 * h)
            ..lineTo(-.35 * h, -.25 * h)
            ..lineTo(.35 * h, -.25 * h)
            ..lineTo(.35 * h, -.65 * h)
            ..lineTo(h, 0)
            ..lineTo(.35 * h, .65 * h)
            ..lineTo(.35 * h, .25 * h)
            ..lineTo(-.35 * h, .25 * h)
            ..lineTo(-.35 * h, .65 * h)
            ..close();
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
    TextPainter make(bool outline, {bool edge = false, Color? tint}) {
      final paint = Paint()
        ..color = edge
            ? tint ?? Colors.black.withValues(alpha: l.opacity * .7)
            : outline
            ? bg
            : color;
      if (l.texture && !outline && !edge) {
        paint.shader = ui.Gradient.linear(
          Offset.zero,
          Offset(unit * .16, unit * .16),
          [color, color, bg, bg],
          [0, .5, .5, 1],
          TileMode.repeated,
        );
      }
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
            shadows: l.shadow && !outline && !edge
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
      width: text.width + unit * l.padding * 2 + l.skew.abs() * text.height,
      height: text.height + unit * (l.padding * .815 + l.curve.abs()),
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
      canvas.save();
      canvas.skew(l.skew, 0);
      if (l.tilt != 0 || l.tiltX != 0 || l.perspective != 0) {
        final matrix = Matrix4.identity()
          ..setEntry(3, 0, l.perspective / math.max(1, rect.width))
          ..setEntry(3, 2, -.45 / math.max(1, rect.longestSide))
          ..rotateX(l.tiltX * 1.2)
          ..rotateY(l.tilt * 1.2);
        canvas.transform(matrix.storage);
      }
      // Preserve grapheme clusters (including emoji) when bending short labels.
      final glyphPictures = <TextPainter, ui.Picture>{};
      void paintRun(TextPainter run, Offset offset) {
        if (l.curve == 0 || run.width <= 0) {
          run.paint(canvas, offset);
          return;
        }
        // Reuse the same curved glyphs across all depth and shadow passes.
        final picture = glyphPictures.putIfAbsent(run, () {
          final recorder = ui.PictureRecorder();
          final recording = Canvas(recorder);
          int start = 0;
          for (final cluster in l.text.characters) {
            final boxes = run.getBoxesForSelection(
              TextSelection(
                baseOffset: start,
                extentOffset: start + cluster.length,
              ),
            );
            start += cluster.length;
            if (boxes.isEmpty || cluster.trim().isEmpty) continue;
            final center = boxes.first.toRect().center;
            final x = center.dx / run.width * 2 - 1;
            final glyph = TextPainter(
              text: TextSpan(text: cluster, style: run.text!.style),
              textDirection: TextDirection.ltr,
            )..layout();
            recording.save();
            recording.translate(
              center.dx,
              center.dy + l.curve * unit * (x * x - .5),
            );
            recording.rotate(math.atan(4 * l.curve * unit * x / run.width));
            glyph.paint(recording, Offset(-glyph.width / 2, -glyph.height / 2));
            recording.restore();
            glyph.dispose();
          }
          return recorder.endRecording();
        });
        canvas.save();
        canvas.translate(offset.dx, offset.dy);
        canvas.drawPicture(picture);
        canvas.restore();
      }

      final offset = Offset(-text.width / 2, -text.height / 2);
      if (l.depth > 0 || l.cast || l.emboss) {
        final edge = make(false, edge: true);
        if (l.cast) {
          canvas.save();
          final shadow = make(
            false,
            edge: true,
            tint: Color(l.castColor).withValues(alpha: l.opacity * l.castAlpha),
          );
          canvas.translate(text.width * l.castX, text.height * l.castY);
          canvas.rotate(l.castAngle * math.pi / 180);
          canvas.skew(l.castSkew, 0);
          canvas.scale(1, l.castScale);
          if (l.castBlur > 0) {
            final sigma = math.min(64.0, l.castBlur * unit);
            canvas.saveLayer(
              rect.inflate(sigma * 3),
              Paint()
                ..imageFilter = ui.ImageFilter.blur(
                  sigmaX: sigma,
                  sigmaY: sigma,
                ),
            );
          }
          paintRun(shadow, offset);
          if (l.castBlur > 0) canvas.restore();
          shadow.dispose();
          canvas.restore();
        }
        if (l.emboss) {
          paintRun(edge, offset + Offset(1, 1) * unit * .045);
          canvas.saveLayer(
            rect,
            Paint()
              ..colorFilter = const ColorFilter.mode(
                Colors.white70,
                BlendMode.srcIn,
              ),
          );
          paintRun(edge, offset - Offset(1, 1) * unit * .045);
          canvas.restore();
        }
        if (l.depth > 0) {
          final direction = Offset.fromDirection(
            l.depthAngle * math.pi / 180,
            math.sqrt2 * unit * l.depth,
          );
          final side = make(false, edge: true, tint: Color(l.depthColor));
          canvas.saveLayer(
            rect.inflate(direction.distance + unit),
            Paint()
              ..color = Colors.white.withValues(
                alpha: l.depthAlpha * l.opacity,
              ),
          );
          for (int i = 12; i > 0; i--) {
            paintRun(side, offset + direction * (i / 12));
          }
          canvas.restore();
          side.dispose();
        }
        edge.dispose();
      }
      if (l.stroke > 0) {
        final outline = make(true);
        paintRun(outline, offset);
        outline.dispose();
      }
      paintRun(text, offset);
      if (l.inner) {
        final edge = make(false, edge: true);
        canvas.saveLayer(rect, Paint());
        paintRun(edge, offset);
        canvas.saveLayer(rect, Paint()..blendMode = BlendMode.dstOut);
        paintRun(edge, offset + Offset(1, 1) * unit * .055);
        canvas.restore();
        canvas.restore();
        edge.dispose();
      }

      for (final picture in glyphPictures.values) {
        picture.dispose();
      }
      canvas.restore();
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
