import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'frem_engine_bridge.dart';

final class _FremHistogramStruct extends Struct {
  @Array(256)
  external Array<Uint32> red;

  @Array(256)
  external Array<Uint32> green;

  @Array(256)
  external Array<Uint32> blue;

  @Array(256)
  external Array<Uint32> luma;
}

final class _FremDngInfoStruct extends Struct {
  @Bool()
  external bool isValidTiff;

  @Bool()
  external bool isDng;

  @Array(4)
  external Array<Uint8> dngVersion;

  @Int32()
  external int previewOffset;

  @Int32()
  external int previewLength;

  @Array(3)
  external Array<Float> asShotNeutral;

  @Bool()
  external bool hasAsShotNeutral;
}

typedef _VersionNative = Int32 Function();
typedef _VersionDart = int Function();

typedef _ComputeHistNative = Int32 Function(
  Pointer<Uint8> rgba,
  Int32 pixelCount,
  Pointer<_FremHistogramStruct> outHist,
);
typedef _ComputeHistDart = int Function(
  Pointer<Uint8> rgba,
  int pixelCount,
  Pointer<_FremHistogramStruct> outHist,
);

typedef _HorizonNative = Float Function(
  Pointer<Uint8> rgba,
  Int32 width,
  Int32 height,
);
typedef _HorizonDart = double Function(
  Pointer<Uint8> rgba,
  int width,
  int height,
);

typedef _ParseDngNative = Int32 Function(
  Pointer<Uint8> data,
  Int32 byteLen,
  Pointer<_FremDngInfoStruct> outInfo,
);
typedef _ParseDngDart = int Function(
  Pointer<Uint8> data,
  int byteLen,
  Pointer<_FremDngInfoStruct> outInfo,
);

typedef _LensOpticsNative = Int32 Function(
  Pointer<Uint8> srcRgba,
  Pointer<Uint8> dstRgba,
  Int32 width,
  Int32 height,
  Float distortionK1,
  Float caStrength,
  Float vignetteGain,
);
typedef _LensOpticsDart = int Function(
  Pointer<Uint8> srcRgba,
  Pointer<Uint8> dstRgba,
  int width,
  int height,
  double distortionK1,
  double caStrength,
  double vignetteGain,
);

class DngHeaderInfo {
  const DngHeaderInfo({
    this.isValidTiff = false,
    this.isDng = false,
    this.dngVersion = const [0, 0, 0, 0],
    this.previewOffset = 0,
    this.previewLength = 0,
    this.asShotNeutral = const [1.0, 1.0, 1.0],
    this.hasAsShotNeutral = false,
  });

  final bool isValidTiff;
  final bool isDng;
  final List<int> dngVersion;
  final int previewOffset;
  final int previewLength;
  final List<double> asShotNeutral;
  final bool hasAsShotNeutral;

  bool get hasEmbeddedPreview => previewOffset > 0 && previewLength > 2048;

  String get versionString =>
      '${dngVersion[0]}.${dngVersion[1]}.${dngVersion[2]}.${dngVersion[3]}';
}

/// Dart FFI bridge to the native C++17 `libfrem_engine.so` (Android) / static
/// framework (iOS). Falls back cleanly when unavailable (e.g., headless tests).
class NativeFfiEngine {
  NativeFfiEngine._();
  static final NativeFfiEngine instance = NativeFfiEngine._();

  bool _initialized = false;
  bool _available = false;

  _VersionDart? _versionFn;
  _ComputeHistDart? _computeHistFn;
  _HorizonDart? _horizonFn;
  _ParseDngDart? _parseDngFn;
  _LensOpticsDart? _lensOpticsFn;

  bool get isAvailable {
    _ensureLoaded();
    return _available;
  }

  void _ensureLoaded() {
    if (_initialized) return;
    _initialized = true;
    try {
      final DynamicLibrary lib;
      if (Platform.isAndroid) {
        lib = DynamicLibrary.open('libfrem_engine.so');
      } else if (Platform.isIOS) {
        lib = DynamicLibrary.process();
      } else {
        return;
      }

      _versionFn = lib.lookupFunction<_VersionNative, _VersionDart>(
        'frem_engine_version',
      );
      _computeHistFn = lib.lookupFunction<_ComputeHistNative, _ComputeHistDart>(
        'frem_compute_histogram_rgba',
      );
      _horizonFn = lib.lookupFunction<_HorizonNative, _HorizonDart>(
        'frem_estimate_horizon_deg',
      );
      _parseDngFn = lib.lookupFunction<_ParseDngNative, _ParseDngDart>(
        'frem_parse_dng_header',
      );
      _lensOpticsFn = lib.lookupFunction<_LensOpticsNative, _LensOpticsDart>(
        'frem_apply_lens_optics_rgba',
      );
      _available = (_versionFn?.call() ?? 0) >= 200;
    } catch (_) {
      _available = false;
    }
  }

  int? get nativeVersion => isAvailable ? _versionFn?.call() : null;

  HistogramData? computeHistogram(Uint8List rgba) {
    if (!isAvailable || _computeHistFn == null || rgba.length < 4) return null;
    final pixelCount = rgba.length ~/ 4;
    final buf = calloc<Uint8>(rgba.length);
    final out = calloc<_FremHistogramStruct>();
    try {
      buf.asTypedList(rgba.length).setAll(0, rgba);
      final rc = _computeHistFn!(buf, pixelCount, out);
      if (rc != 0) return null;
      final r = List<int>.generate(256, (i) => out.ref.red[i], growable: false);
      final g = List<int>.generate(256, (i) => out.ref.green[i], growable: false);
      final b = List<int>.generate(256, (i) => out.ref.blue[i], growable: false);
      final l = List<int>.generate(256, (i) => out.ref.luma[i], growable: false);
      return HistogramData(red: r, green: g, blue: b, luma: l);
    } finally {
      calloc.free(buf);
      calloc.free(out);
    }
  }

  double? estimateHorizonDeg(Uint8List rgba, int width, int height) {
    if (width < 8 || height < 8 || width > rgba.length ~/ 4 ~/ height) {
      return null;
    }
    if (!isAvailable || _horizonFn == null) return null;
    final length = width * height * 4;
    final buf = malloc<Uint8>(length);
    try {
      buf.asTypedList(length).setRange(0, length, rgba);
      return _horizonFn!(buf, width, height);
    } finally {
      malloc.free(buf);
    }
  }

  DngHeaderInfo? parseDngHeader(Uint8List bytes) {
    if (!isAvailable || _parseDngFn == null || bytes.length < 16) return null;
    final buf = calloc<Uint8>(bytes.length);
    final out = calloc<_FremDngInfoStruct>();
    try {
      buf.asTypedList(bytes.length).setAll(0, bytes);
      final rc = _parseDngFn!(buf, bytes.length, out);
      if (rc != 0) return null;
      return DngHeaderInfo(
        isValidTiff: out.ref.isValidTiff,
        isDng: out.ref.isDng,
        dngVersion: [
          out.ref.dngVersion[0],
          out.ref.dngVersion[1],
          out.ref.dngVersion[2],
          out.ref.dngVersion[3],
        ],
        previewOffset: out.ref.previewOffset,
        previewLength: out.ref.previewLength,
        asShotNeutral: [
          out.ref.asShotNeutral[0],
          out.ref.asShotNeutral[1],
          out.ref.asShotNeutral[2],
        ],
        hasAsShotNeutral: out.ref.hasAsShotNeutral,
      );
    } finally {
      calloc.free(buf);
      calloc.free(out);
    }
  }

  Uint8List? applyLensOptics({
    required Uint8List srcRgba,
    required int width,
    required int height,
    required double distortionK1,
    required double caStrength,
    required double vignetteGain,
  }) {
    if (!isAvailable ||
        _lensOpticsFn == null ||
        srcRgba.length < width * height * 4) {
      return null;
    }
    final len = width * height * 4;
    final srcPtr = calloc<Uint8>(len);
    final dstPtr = calloc<Uint8>(len);
    try {
      srcPtr.asTypedList(len).setAll(0, srcRgba);
      final rc = _lensOpticsFn!(
        srcPtr,
        dstPtr,
        width,
        height,
        distortionK1,
        caStrength,
        vignetteGain,
      );
      if (rc != 0) return null;
      return Uint8List.fromList(dstPtr.asTypedList(len));
    } finally {
      calloc.free(srcPtr);
      calloc.free(dstPtr);
    }
  }
}
