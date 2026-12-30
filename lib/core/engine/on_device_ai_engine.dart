import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';
import 'package:google_mlkit_subject_segmentation/google_mlkit_subject_segmentation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../models/edit_config.dart';
import 'subject_mask_engine.dart';

/// On-device silent segmentation & portrait-framing engine powering
/// ultra-smooth **Hapus Latar Belakang** (Background Removal) and **Bokeh**.
///
/// 3-tier automatic cascade (100% on-device, zero network, 0 MB APK bloat):
/// 1. **Android:** Google ML Kit Subject Segmentation (`<= 1024px` proxy JPEG)
///    → extracts native aspect-preserving alpha matte → **Color-Guided Filter**
/// 2. **iOS & Android fallback:** Google ML Kit Selfie Segmentation
///    → bilinear upsample to aspect-preserving `(maskWidth × maskHeight)`
///    → **Color-Guided Filter**
/// 3. **Offline/Desktop fallback:** Pure-Dart RGB-guided [SubjectMaskEngine].
abstract final class FremOnDeviceAiEngine {
  static bool get _isMobilePlatform => Platform.isAndroid || Platform.isIOS;

  /// Computes an aspect-preserving high-resolution [SubjectMatte] (`0..255`).
  static Future<({SubjectMatte matte, bool usedMlKit})> segmentSubjectMatte({
    required String filePath,
    required Uint8List fallbackMaskRgba,
    required int maskWidth,
    required int maskHeight,
  }) async {
    final fallback = SubjectMaskEngine.computeBaseMatteWithSize(
      fallbackMaskRgba,
      maskWidth,
      maskHeight,
    );
    if (!_isMobilePlatform || filePath.isEmpty || !File(filePath).existsSync()) {
      return (matte: fallback, usedMlKit: false);
    }

    // Tier 1: Google ML Kit Subject Segmentation (Android — crisp humans & objects!)
    if (Platform.isAndroid) {
      final subjMatte = await _tryMlKitSubjectSegmentation(
        filePath: filePath,
        rgbProxy: fallbackMaskRgba,
        maskWidth: maskWidth,
        maskHeight: maskHeight,
      );
      if (subjMatte != null) {
        return (matte: subjMatte, usedMlKit: true);
      }
    }

    // Tier 2: Google ML Kit Selfie Segmentation (iOS & Android fallback)
    SelfieSegmenter? segmenter;
    try {
      segmenter = SelfieSegmenter(
        mode: SegmenterMode.single,
        enableRawSizeMask: true,
      );
      final inputImage = InputImage.fromFilePath(filePath);
      final mask = await segmenter.processImage(inputImage);
      if (mask == null || mask.width <= 0 || mask.height <= 0) {
        return (matte: fallback, usedMlKit: false);
      }

      final conf = mask.confidences;
      var fgCount = 0;
      for (var i = 0; i < conf.length; i++) {
        if (conf[i] > 0.5) fgCount++;
      }
      final fgRatio = fgCount / math.max(1, conf.length);
      if (fgRatio < 0.04 || fgRatio > 0.97) {
        return (matte: fallback, usedMlKit: false);
      }

      final srcW = mask.width;
      final srcH = mask.height;
      final out = Uint8List(maskWidth * maskHeight);
      for (var y = 0; y < maskHeight; y++) {
        final sy = (y * (srcH - 1) / math.max(1, maskHeight - 1))
            .clamp(0.0, srcH - 1.0);
        final y0 = sy.floor();
        final y1 = math.min(srcH - 1, y0 + 1);
        final fy = sy - y0;
        final rowDst = y * maskWidth;
        for (var x = 0; x < maskWidth; x++) {
          final sx = (x * (srcW - 1) / math.max(1, maskWidth - 1))
              .clamp(0.0, srcW - 1.0);
          final x0 = sx.floor();
          final x1 = math.min(srcW - 1, x0 + 1);
          final fx = sx - x0;
          final c00 = conf[y0 * srcW + x0];
          final c10 = conf[y0 * srcW + x1];
          final c01 = conf[y1 * srcW + x0];
          final c11 = conf[y1 * srcW + x1];
          final top = c00 + (c10 - c00) * fx;
          final bot = c01 + (c11 - c01) * fx;
          final c = (top + (bot - top) * fy).clamp(0.0, 1.0);
          out[rowDst + x] = (c * 255).round();
        }
      }

      final refined = SubjectMaskEngine.refineMlKitMatteWithSize(
        out,
        fallbackMaskRgba,
        maskWidth,
        maskHeight,
      );
      return (
        matte: SubjectMatte(width: maskWidth, height: maskHeight, data: refined),
        usedMlKit: true,
      );
    } catch (_) {
      return (matte: fallback, usedMlKit: false);
    } finally {
      try {
        await segmenter?.close();
      } catch (_) {}
    }
  }

  /// Runs ML Kit Subject Segmentation on a crisp `<= 1024px` proxy JPEG (safe
  /// from Android Binder IPC OOM on 12–50MP photos), extracts the native alpha
  /// matte at `(maskWidth × maskHeight)`, and runs our exact **Color-Guided Filter**.
  static Future<SubjectMatte?> _tryMlKitSubjectSegmentation({
    required String filePath,
    required Uint8List rgbProxy,
    required int maskWidth,
    required int maskHeight,
  }) async {
    SubjectSegmenter? segmenter;
    File? tempProxyFile;
    try {
      final rawBytes = await File(filePath).readAsBytes();
      final proxyBytes = await Isolate.run(() => _makeMlKitProxyJpeg(rawBytes));
      final tmpDir = await getTemporaryDirectory();
      tempProxyFile = File(
        '${tmpDir.path}${Platform.pathSeparator}frem_mlkit_subj_${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      await tempProxyFile.writeAsBytes(proxyBytes, flush: true);

      segmenter = SubjectSegmenter(
        options: SubjectSegmenterOptions(
          enableForegroundBitmap: true,
          enableForegroundConfidenceMask: false,
          enableMultipleSubjects: SubjectResultOptions(
            enableConfidenceMask: false,
            enableSubjectBitmap: false,
          ),
        ),
      );

      final result = await segmenter.processImage(
        InputImage.fromFilePath(tempProxyFile.path),
      );
      final fgPng = result.foregroundBitmap;
      if (fgPng == null || fgPng.isEmpty) return null;

      final payload = _AlphaExtractPayload(
        pngBytes: fgPng,
        targetWidth: maskWidth,
        targetHeight: maskHeight,
      );
      final rawMatte = await Isolate.run(() => _extractAlphaMatteWorker(payload));
      if (rawMatte == null) return null;

      var fgCount = 0;
      for (var i = 0; i < rawMatte.length; i++) {
        if (rawMatte[i] > 128) fgCount++;
      }
      final fgRatio = fgCount / math.max(1, rawMatte.length);
      if (fgRatio < 0.03 || fgRatio > 0.97) return null;

      final refined = SubjectMaskEngine.refineMlKitMatteWithSize(
        rawMatte,
        rgbProxy,
        maskWidth,
        maskHeight,
      );
      return SubjectMatte(width: maskWidth, height: maskHeight, data: refined);
    } catch (_) {
      return null;
    } finally {
      try {
        await segmenter?.close();
      } catch (_) {}
      try {
        if (tempProxyFile != null && await tempProxyFile.exists()) {
          await tempProxyFile.delete();
        }
      } catch (_) {}
    }
  }

  /// Detects normalized face rectangles (`0..1` coordinates) on-device.
  static Future<({List<Rect> faces, bool usedMlKit})> detectFacesNormalized({
    required String filePath,
    required int imageWidth,
    required int imageHeight,
    required Uint8List histogramRgba96,
  }) async {
    if (_isMobilePlatform &&
        filePath.isNotEmpty &&
        imageWidth > 0 &&
        imageHeight > 0 &&
        File(filePath).existsSync()) {
      FaceDetector? detector;
      try {
        detector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.fast,
            minFaceSize: 0.08,
          ),
        );
        final input = InputImage.fromFilePath(filePath);
        final rawFaces = await detector.processImage(input);
        if (rawFaces.isNotEmpty) {
          final normalized = rawFaces.map((f) {
            final b = f.boundingBox;
            return Rect.fromLTRB(
              (b.left / imageWidth).clamp(0.0, 1.0),
              (b.top / imageHeight).clamp(0.0, 1.0),
              (b.right / imageWidth).clamp(0.0, 1.0),
              (b.bottom / imageHeight).clamp(0.0, 1.0),
            );
          }).toList(growable: false);
          return (faces: normalized, usedMlKit: true);
        }
      } catch (_) {
      } finally {
        try {
          await detector?.close();
        } catch (_) {}
      }
    }

    final fallbackFace = _estimateSkinFaceRect(histogramRgba96);
    return (
      faces: fallbackFace != null ? [fallbackFace] : const <Rect>[],
      usedMlKit: false,
    );
  }

  /// Pure-Dart helper kept for tests & crop framing utilities.
  static CropAdjustment computeSmartCrop({
    required CropAdjustment current,
    required double imageAspect,
    required double targetAspect,
    required String presetId,
    List<Rect> detectedFaces = const <Rect>[],
    Uint8List? histogramRgba96,
  }) {
    final double wFrac;
    final double hFrac;
    if (imageAspect > targetAspect) {
      hFrac = 1.0;
      wFrac = (targetAspect / imageAspect).clamp(0.18, 1.0);
    } else {
      wFrac = 1.0;
      hFrac = (imageAspect / targetAspect).clamp(0.18, 1.0);
    }

    double focusX = 0.5;
    double focusY = 0.45;
    double desiredYInCrop = 0.42;

    if (detectedFaces.isNotEmpty) {
      var minL = 1.0, minT = 1.0, maxR = 0.0, maxB = 0.0;
      for (final f in detectedFaces) {
        minL = math.min(minL, f.left);
        minT = math.min(minT, f.top);
        maxR = math.max(maxR, f.right);
        maxB = math.max(maxB, f.bottom);
      }
      focusX = (minL + maxR) * 0.5;
      focusY = minT + (maxB - minT) * 0.42;
      desiredYInCrop = 0.34;
    }

    final left = (focusX - wFrac * 0.5).clamp(0.0, 1.0 - wFrac);
    final top = (focusY - hFrac * desiredYInCrop).clamp(0.0, 1.0 - hFrac);

    return current.copyWith(
      left: left,
      top: top,
      right: (left + wFrac).clamp(left + 0.12, 1.0),
      bottom: (top + hFrac).clamp(top + 0.12, 1.0),
      aspectPresetId: presetId,
    );
  }

  static Rect? _estimateSkinFaceRect(Uint8List rgba96) {
    const n = 96;
    if (rgba96.length < n * n * 4) return null;
    var count = 0;
    var minX = n, maxX = 0, minY = n, maxY = 0;
    for (var y = 6; y < (n * 0.72).round(); y++) {
      for (var x = 8; x < n - 8; x++) {
        final o = (y * n + x) * 4;
        final r = rgba96[o] / 255.0;
        final g = rgba96[o + 1] / 255.0;
        final b = rgba96[o + 2] / 255.0;
        final cb = -0.168736 * r - 0.331264 * g + 0.5 * b + 0.5;
        final cr = 0.5 * r - 0.418688 * g - 0.081312 * b + 0.5;
        if (cb >= 0.30 && cb <= 0.49 && cr >= 0.53 && cr <= 0.70) {
          count++;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }
    final frac = count / (n * n);
    if (frac < 0.035 || frac > 0.55 || maxX <= minX || maxY <= minY) {
      return null;
    }
    return Rect.fromLTRB(minX / n, minY / n, maxX / n, maxY / n);
  }
}

class _AlphaExtractPayload {
  const _AlphaExtractPayload({
    required this.pngBytes,
    required this.targetWidth,
    required this.targetHeight,
  });

  final Uint8List pngBytes;
  final int targetWidth;
  final int targetHeight;
}

/// Top-level Isolate helper producing a crisp `<= 1024px` EXIF-oriented JPEG
/// for ML Kit Subject Segmentation (higher edge resolution with safe RAM usage).
Uint8List _makeMlKitProxyJpeg(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) return rawBytes;
  var working = img.bakeOrientation(decoded);
  if (working.width > 1024 || working.height > 1024) {
    working = working.width >= working.height
        ? img.copyResize(working, width: 1024, interpolation: img.Interpolation.linear)
        : img.copyResize(working, height: 1024, interpolation: img.Interpolation.linear);
  }
  return Uint8List.fromList(img.encodeJpg(working, quality: 92));
}

Uint8List? _extractAlphaMatteWorker(_AlphaExtractPayload p) {
  final decoded = img.decodePng(p.pngBytes);
  if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
    return null;
  }
  final resized =
      (decoded.width == p.targetWidth && decoded.height == p.targetHeight)
          ? decoded
          : img.copyResize(
              decoded,
              width: p.targetWidth,
              height: p.targetHeight,
              interpolation: img.Interpolation.linear,
            );
  final out = Uint8List(p.targetWidth * p.targetHeight);
  for (var y = 0; y < p.targetHeight; y++) {
    final row = y * p.targetWidth;
    for (var x = 0; x < p.targetWidth; x++) {
      final px = resized.getPixel(x, y);
      out[row + x] = (px.aNormalized * 255.0).round().clamp(0, 255);
    }
  }
  return out;
}
