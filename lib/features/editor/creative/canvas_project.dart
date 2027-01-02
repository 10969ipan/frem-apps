import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import '../../../core/models/creative_layer.dart';
import '../../../core/engine/creative_renderer.dart';

class CanvasProject {
  CanvasProject(
    this.directory,
    this.width,
    this.height,
    this.colors,
    this.layers,
  ) {
    if (width < 64 ||
        height < 64 ||
        width > 4096 ||
        height > 4096 ||
        width * height > 12000000 ||
        colors.length > 2) {
      throw const FormatException('Canvas size');
    }
  }
  final Directory directory;
  final int width, height;
  final List<int> colors;
  final List<CreativeLayer> layers;
  Size get size => Size(width.toDouble(), height.toDouble());
  String get dimensions => '$width × $height';
  static Future<Directory> root() async => Directory(
    '${(await getApplicationDocumentsDirectory()).path}/canvas',
  ).create(recursive: true);
  static Future<List<CanvasProject>> recent() async {
    final projects = <CanvasProject>[];
    await for (final dir in (await root()).list(followLinks: false)) {
      if (dir is! Directory) continue;
      try {
        projects.add(await load(dir));
      } on FileSystemException {
        continue;
      } on TypeError {
        continue;
      } on FormatException {
        continue;
      }
    }
    projects.sort(
      (a, b) => b.file.lastModifiedSync().compareTo(a.file.lastModifiedSync()),
    );
    return projects;
  }

  Future<void> delete() async {
    final base = await (await root()).resolveSymbolicLinks();
    final target = Directory(await directory.resolveSymbolicLinks());
    if (target.parent.path != base ||
        !RegExp(
          r'^[0-9]+$',
        ).hasMatch(target.uri.pathSegments.where((e) => e.isNotEmpty).last) ||
        !await file.exists()) {
      throw FileSystemException('Invalid canvas project', directory.path);
    }
    await target.delete(recursive: true);
  }

  File get file => File('${directory.path}/project.json');
  static Future<CanvasProject> load(Directory dir) async {
    final json = jsonDecode(
      await File('${dir.path}/project.json').readAsString(),
    );
    return CanvasProject(
      dir,
      json['width'],
      json['height'],
      List<int>.from(json['colors']),
      [for (final data in json['layers']) CreativeLayer.fromJson(data)],
    );
  }

  void save(List<CreativeLayer> current) {
    directory.createSync(recursive: true);
    final tmp = File('${file.path}.tmp');
    tmp.writeAsStringSync(
      jsonEncode({
        'width': width,
        'height': height,
        'colors': colors,
        'layers': current.map((e) => e.toJson()).toList(),
      }),
      flush: true,
    );
    tmp.renameSync(file.path);
  }

  File asset(String name) {
    if (!RegExp(r'^[0-9]+$').hasMatch(name)) {
      throw const FormatException('Photo ID');
    }
    return File('${directory.path}/$name');
  }

  Future<ui.Image> decode(String id) async {
    final buffer = await ui.ImmutableBuffer.fromFilePath(asset(id).path);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final scale =
            (size.longestSide /
                    (descriptor.width > descriptor.height
                        ? descriptor.width
                        : descriptor.height))
                .clamp(0.0, 1.0);
        final codec = await descriptor.instantiateCodec(
          targetWidth: (descriptor.width * scale).round().clamp(1, 4096),
        );
        try {
          return (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  Future<Uint8List> encode(
    List<CreativeLayer> current,
    Map<String, ui.Image> photos,
    String format,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (format == 'jpg') canvas.drawColor(Colors.white, BlendMode.src);
    CanvasBackground(colors).paint(canvas, size);
    CreativePainter(current, photos: photos).paint(canvas, size);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(width, height);
      try {
        final bytes = (await image.toByteData(
          format: format == 'png'
              ? ui.ImageByteFormat.png
              : ui.ImageByteFormat.rawStraightRgba,
        ))!.buffer.asUint8List();
        if (format == 'png') return bytes;
        return await _compress(bytes, width, height, format);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}

Future<Uint8List> _compress(Uint8List bytes, int w, int h, String format) =>
    Isolate.run(() {
      final image = img.Image.fromBytes(
        width: w,
        height: h,
        bytes: bytes.buffer,
        numChannels: 4,
      );
      return format == 'jpg'
          ? img.encodeJpg(image, quality: 92)
          : img.encodeWebP(image, lossless: true);
    });

class CanvasBackground extends CustomPainter {
  CanvasBackground(this.colors, {this.preview = false});
  final List<int> colors;
  final bool preview;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (colors.isEmpty) {
      if (!preview) return;
      canvas.drawColor(const Color(0xffdadada), BlendMode.src);
      final paint = Paint()..color = const Color(0xffbdbdbd);
      for (int y = 0; y < size.height; y += 12) {
        for (int x = y % 24 == 0 ? 0 : 12; x < size.width; x += 24) {
          canvas.drawRect(
            Rect.fromLTWH(x.toDouble(), y.toDouble(), 12, 12),
            paint,
          );
        }
      }
    } else if (colors.length == 1) {
      canvas.drawRect(rect, Paint()..color = Color(colors.first));
    } else {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            rect.bottomRight,
            colors.map(Color.new).toList(),
          ),
      );
    }
  }

  @override
  bool shouldRepaint(CanvasBackground old) =>
      old.colors != colors || preview != old.preview;
}
