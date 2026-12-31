import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;

import 'package:ffi/ffi.dart';
import 'package:image/image.dart' as img;

typedef _Native = Int32 Function(Pointer<Uint8>, Int32, Int32, Pointer<Double>);
typedef _Grade = int Function(Pointer<Uint8>, int, int, Pointer<Double>);

class NativeColorExport {
  NativeColorExport(DynamicLibrary library)
    : _grade = library.lookupFunction<_Native, _Grade>('frem_export_color_v1');

  final _Grade _grade;
  static final instance = _load();

  static NativeColorExport? _load() {
    try {
      if (Platform.isAndroid) {
        return NativeColorExport(DynamicLibrary.open('libfrem_engine.so'));
      }
      if (Platform.isIOS) return NativeColorExport(DynamicLibrary.process());
    } on ArgumentError {
      // Builds without this optional entry point use the Dart renderer.
    }
    return null;
  }

  bool apply(
    img.Image image,
    List<double> params,
    void Function(double) progress,
  ) {
    final channels = image.numChannels;
    if (image.format != img.Format.uint8 ||
        image.hasPalette ||
        (channels != 3 && channels != 4) ||
        image.numFrames != 1 ||
        params.length != 277 ||
        params.any((v) => !v.isFinite || v.abs() > 1e6)) {
      return false;
    }
    final pixels = image.toUint8List();
    final total = image.width * image.height;
    if (total == 0 || pixels.length != total * channels) return false;
    final capacity = math.min(total, 524288);
    final args = malloc<Double>(params.length);
    try {
      args.asTypedList(params.length).setAll(0, params);
      final block = malloc<Uint8>(capacity * channels);
      try {
        final view = block.asTypedList(capacity * channels);
        for (var start = 0; start < total; start += capacity) {
          final n = math.min(capacity, total - start);
          final offset = start * channels;
          final size = n * channels;
          view.setRange(0, size, pixels, offset);
          if (_grade(block, n, channels, args) != 0) {
            if (start == 0) return false;
            throw StateError(
              'Native color export failed after a partial render',
            );
          }
          pixels.setRange(offset, offset + size, view);
          progress((start + n) / total);
        }
        return true;
      } finally {
        malloc.free(block);
      }
    } finally {
      malloc.free(args);
    }
  }
}
