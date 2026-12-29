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
import '../services/cloud_studio_ai_service.dart';
import 'histogram_analyzer.dart';
import 'subject_mask_engine.dart';

enum FremSceneType {
  portrait,
  sunset,
  landscape,
  night,
  foodWarm,
  architecture,
}

class FremSceneAnalysis {
  const FremSceneAnalysis({
    required this.scene,
    required this.labelId,
    required this.labelEn,
    required this.recommendedPresetIds,
    required this.suggestedConfig,
    required this.detectedFaces,
    required this.usedMlKit,
  });

  final FremSceneType scene;
  final String labelId;
  final String labelEn;
  final List<String> recommendedPresetIds;
  final EditConfig suggestedConfig;
  final List<Rect> detectedFaces;
  final bool usedMlKit;
}

/// Entry-level On-Device AI Engine combining:
/// 1. Google ML Kit Subject Segmentation (Android Play Services, 0 MB APK bloat —
///    segments ANY subject: humans, pets, products, food, vehicles!)
/// 2. Google ML Kit Selfie Segmentation (portrait fallback on iOS & Android)
/// 3. Google ML Kit Face Detection (face-aware retouch & Smart Crop)
/// 4. Zero-lag On-Device Scene Classifier & Top-3 Preset Recommender
/// 5. Rule-of-Thirds AI Smart Crop calculator
///
/// Automatically falls back cleanly to pure-Dart algorithms on desktop/VM tests
/// so it never crashes or blocks the UI thread.
abstract final class FremOnDeviceAiEngine {
  static bool get _isMobilePlatform => Platform.isAndroid || Platform.isIOS;

  /// Computes a `320×320` subject matte (`0..255`).
  ///
  /// 3-tier automatic cascade:
  /// - **Tier 1 (Android):** Google ML Kit Subject Segmentation (segments humans,
  ///   pets, products, objects — 0 MB APK bloat via Play Services) + RGB Defringe.
  /// - **Tier 2 (iOS & Android fallback):** Google ML Kit Selfie Segmentation + RGB Defringe.
  /// - **Tier 3 (Offline/Desktop fallback):** Pure-Dart RGB-guided [SubjectMaskEngine].
  static Future<({Uint8List matte, bool usedMlKit, String engineLabel})>
      segmentSubjectMatte({
    required String filePath,
    required Uint8List fallbackMaskRgba192,
  }) async {
    final fallback = SubjectMaskEngine.computeBaseMatte(fallbackMaskRgba192);
    if (!_isMobilePlatform || filePath.isEmpty || !File(filePath).existsSync()) {
      return (matte: fallback, usedMlKit: false, engineLabel: 'Studio AI');
    }

    // Tier 1: Google ML Kit Subject Segmentation (Android — supports ANY object & humans!)
    if (Platform.isAndroid) {
      final subjMatte = await _tryMlKitSubjectSegmentation(
        filePath: filePath,
        rgbProxy: fallbackMaskRgba192,
      );
      if (subjMatte != null) {
        return (
          matte: subjMatte,
          usedMlKit: true,
          engineLabel: 'ML Kit Subject AI',
        );
      }
    }

    // Tier 2: Google ML Kit Selfie Segmentation (iOS + Android fallback)
    SelfieSegmenter? segmenter;
    try {
      segmenter = SelfieSegmenter(
        mode: SegmenterMode.single,
        enableRawSizeMask: true,
      );
      final inputImage = InputImage.fromFilePath(filePath);
      final mask = await segmenter.processImage(inputImage);
      if (mask == null || mask.width <= 0 || mask.height <= 0) {
        return (matte: fallback, usedMlKit: false, engineLabel: 'Studio AI');
      }

      // Check whether ML Kit actually found a human subject (> 4% foreground pixels)
      final conf = mask.confidences;
      var fgCount = 0;
      for (var i = 0; i < conf.length; i++) {
        if (conf[i] > 0.5) fgCount++;
      }
      final fgRatio = fgCount / math.max(1, conf.length);
      if (fgRatio < 0.04 || fgRatio > 0.97) {
        return (matte: fallback, usedMlKit: false, engineLabel: 'Studio AI');
      }

      const dstSize = SubjectMaskEngine.maskSize;
      final out = Uint8List(dstSize * dstSize);
      final srcW = mask.width;
      final srcH = mask.height;
      for (var y = 0; y < dstSize; y++) {
        final sy = (y * (srcH - 1) / (dstSize - 1)).clamp(0.0, srcH - 1.0);
        final y0 = sy.floor();
        final y1 = math.min(srcH - 1, y0 + 1);
        final fy = sy - y0;
        for (var x = 0; x < dstSize; x++) {
          final sx = (x * (srcW - 1) / (dstSize - 1)).clamp(0.0, srcW - 1.0);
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
          out[y * dstSize + x] = (c * 255).round();
        }
      }
      final refined = SubjectMaskEngine.refineMlKitMatte(
        out,
        fallbackMaskRgba192,
      );
      return (
        matte: refined,
        usedMlKit: true,
        engineLabel: 'ML Kit Selfie AI',
      );
    } catch (_) {
      return (matte: fallback, usedMlKit: false, engineLabel: 'Studio AI');
    } finally {
      try {
        await segmenter?.close();
      } catch (_) {}
    }
  }

  /// Runs Google ML Kit Subject Segmentation on a lightweight `<= 768px` proxy
  /// image (preventing Android Binder IPC OOM on 12–50MP camera photos), extracts
  /// the smooth PNG alpha matte, and applies RGB-guided defringing.
  static Future<Uint8List?> _tryMlKitSubjectSegmentation({
    required String filePath,
    required Uint8List rgbProxy,
  }) async {
    SubjectSegmenter? segmenter;
    File? tempProxyFile;
    try {
      // Prepare compact <= 768px proxy file with EXIF orientation baked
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

      final rawMatte =
          await FremCloudStudioAiService.extractAlphaMatteFromPng(fgPng);
      if (rawMatte == null) return null;

      // Reject degenerate empty/full masks so Selfie Segmenter can take over
      var fgCount = 0;
      for (var i = 0; i < rawMatte.length; i++) {
        if (rawMatte[i] > 128) fgCount++;
      }
      final fgRatio = fgCount / math.max(1, rawMatte.length);
      if (fgRatio < 0.03 || fgRatio > 0.97) return null;

      return SubjectMaskEngine.refineMlKitMatte(rawMatte, rgbProxy);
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

  /// Detects normalized face rectangles (`0..1` coordinates) using Google ML Kit
  /// on Android/iOS, falling back to YCbCr skin-cluster estimation offline/tests.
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

    // Pure-Dart fallback skin-region detector on 96×96 proxy
    final fallbackFace = _estimateSkinFaceRect(histogramRgba96);
    return (
      faces: fallbackFace != null ? [fallbackFace] : const <Rect>[],
      usedMlKit: false,
    );
  }

  /// Fast on-device Scene Analyzer recommending the Top 3 best presets and
  /// scene-aware Auto-Balance settings.
  static FremSceneAnalysis analyzeScene({
    required Uint8List histogramRgba96,
    required EditConfig currentConfig,
    List<Rect> detectedFaces = const <Rect>[],
    bool usedMlKit = false,
  }) {
    final autoLight = HistogramAnalyzer.computeAutoLight(
      histogramRgba96,
      currentConfig.light,
    );

    const n = 96;
    if (histogramRgba96.length < n * n * 4) {
      return FremSceneAnalysis(
        scene: FremSceneType.architecture,
        labelId: 'Umum',
        labelEn: 'General',
        recommendedPresetIds: const ['filmic', 'vivid_pop', 'nordic'],
        suggestedConfig: currentConfig.copyWith(light: autoLight),
        detectedFaces: detectedFaces,
        usedMlKit: usedMlKit,
      );
    }

    var sumLuma = 0.0;
    var sumR = 0.0;
    var sumG = 0.0;
    var sumB = 0.0;
    var skyBlueRatio = 0.0;
    var greenRatio = 0.0;
    var warmTopRatio = 0.0;
    var total = 0;

    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final o = (y * n + x) * 4;
        final r = histogramRgba96[o] / 255.0;
        final g = histogramRgba96[o + 1] / 255.0;
        final b = histogramRgba96[o + 2] / 255.0;
        final l = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        sumLuma += l;
        sumR += r;
        sumG += g;
        sumB += b;
        total++;

        if (y < n * 0.42) {
          if (b > r + 0.07 && b > g * 0.95 && l > 0.30) skyBlueRatio++;
          if (r > b + 0.14 && r > 0.48 && g > 0.26) warmTopRatio++;
        }
        if (g > r + 0.05 && g > b + 0.05) greenRatio++;
      }
    }

    final avgL = sumLuma / total;
    final avgR = sumR / total;
    final avgG = sumG / total;
    final avgB = sumB / total;
    final topPixels = (n * n * 0.42).clamp(1.0, 1e9);
    final skyFrac = skyBlueRatio / topPixels;
    final warmTopFrac = warmTopRatio / topPixels;
    final greenFrac = greenRatio / total;

    // Auto White Balance estimate (gentle gray-world pull toward neutral)
    final rbDiff = (avgB - avgR).clamp(-0.25, 0.25);
    final autoKelvin = (5400 + rbDiff * 3600).round().clamp(3800, 7400);

    if (detectedFaces.isNotEmpty) {
      return FremSceneAnalysis(
        scene: FremSceneType.portrait,
        labelId: 'Potret',
        labelEn: 'Portrait',
        recommendedPresetIds: const ['soft_peach', 'creamy_studio', 'golden_hour'],
        suggestedConfig: currentConfig.copyWith(
          light: autoLight,
          color: currentConfig.color.copyWith(
            temperatureK: (autoKelvin + 150).clamp(4200, 6800),
            vibrance: 10,
          ),
          retouch: currentConfig.retouch.isActive
              ? currentConfig.retouch
              : const RetouchAdjustment(
                  skinSmooth: 0.25,
                  faceBrighten: 0.14,
                  softenShadows: 0.16,
                ),
        ),
        detectedFaces: detectedFaces,
        usedMlKit: usedMlKit,
      );
    }

    if (avgL < 0.27) {
      return FremSceneAnalysis(
        scene: FremSceneType.night,
        labelId: 'Malam',
        labelEn: 'Night',
        recommendedPresetIds: const ['cyber_neon', 'cobalt', 'noir'],
        suggestedConfig: currentConfig.copyWith(
          light: autoLight.copyWith(shadows: (autoLight.shadows + 14).clamp(-100, 100)),
          detail: currentConfig.detail.copyWith(
            noiseReduction: math.max(currentConfig.detail.noiseReduction, 28),
            colorNoiseReduction: math.max(currentConfig.detail.colorNoiseReduction, 32),
          ),
          effects: currentConfig.effects.copyWith(clarity: 12),
        ),
        detectedFaces: detectedFaces,
        usedMlKit: usedMlKit,
      );
    }

    if (warmTopFrac > 0.22) {
      return FremSceneAnalysis(
        scene: FremSceneType.sunset,
        labelId: 'Senja',
        labelEn: 'Golden Hour',
        recommendedPresetIds: const ['golden_hour', 'kodak_gold', 'filmic'],
        suggestedConfig: currentConfig.copyWith(
          light: autoLight,
          color: currentConfig.color.copyWith(
            temperatureK: 6100,
            vibrance: 18,
          ),
          effects: currentConfig.effects.copyWith(dehaze: 10, glow: 14),
        ),
        detectedFaces: detectedFaces,
        usedMlKit: usedMlKit,
      );
    }

    if (skyFrac > 0.18 || greenFrac > 0.18) {
      return FremSceneAnalysis(
        scene: FremSceneType.landscape,
        labelId: 'Lanskap',
        labelEn: 'Landscape',
        recommendedPresetIds: const ['vivid_pop', 'fuji_velvet', 'nordic'],
        suggestedConfig: currentConfig.copyWith(
          light: autoLight,
          color: currentConfig.color.copyWith(
            temperatureK: autoKelvin,
            vibrance: 16,
          ),
          effects: currentConfig.effects.copyWith(clarity: 16, dehaze: 14),
        ),
        detectedFaces: detectedFaces,
        usedMlKit: usedMlKit,
      );
    }

    if (avgR > avgG && avgG > avgB + 0.04) {
      return FremSceneAnalysis(
        scene: FremSceneType.foodWarm,
        labelId: 'Kuliner',
        labelEn: 'Warm / Food',
        recommendedPresetIds: const ['kodak_gold', 'filmic', 'creamy_studio'],
        suggestedConfig: currentConfig.copyWith(
          light: autoLight,
          color: currentConfig.color.copyWith(
            temperatureK: 5800,
            vibrance: 14,
          ),
          effects: currentConfig.effects.copyWith(texture: 14, clarity: 10),
        ),
        detectedFaces: detectedFaces,
        usedMlKit: usedMlKit,
      );
    }

    return FremSceneAnalysis(
      scene: FremSceneType.architecture,
      labelId: 'Arsitektur',
      labelEn: 'Architecture',
      recommendedPresetIds: const ['nordic', 'silver_bw', 'teal_orange'],
      suggestedConfig: currentConfig.copyWith(
        light: autoLight,
        color: currentConfig.color.copyWith(temperatureK: autoKelvin),
        effects: currentConfig.effects.copyWith(clarity: 18, dehaze: 8),
        detail: currentConfig.detail.copyWith(
          sharpen: math.max(currentConfig.detail.sharpen, 20),
        ),
      ),
      detectedFaces: detectedFaces,
      usedMlKit: usedMlKit,
    );
  }

  /// AI Smart Crop — frames the chosen [targetAspect] around ML Kit detected
  /// faces (keeping eyes near the upper Rule-of-Thirds line!) or visual saliency centroid.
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

    // Determine focal anchor point (normalized 0..1)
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
      // Place faces cleanly on the upper Rule-of-Thirds line (~0.34 from top)
      focusY = minT + (maxB - minT) * 0.42;
      desiredYInCrop = 0.34;
    } else if (histogramRgba96 != null && histogramRgba96.length >= 96 * 96 * 4) {
      final sal = _saliencyCentroid(histogramRgba96);
      focusX = sal.dx;
      focusY = sal.dy;
      desiredYInCrop = 0.50;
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

  static Offset _saliencyCentroid(Uint8List rgba96) {
    const n = 96;
    var sumW = 0.0;
    var sumX = 0.0;
    var sumY = 0.0;
    for (var y = 2; y < n - 2; y += 2) {
      for (var x = 2; x < n - 2; x += 2) {
        final o = (y * n + x) * 4;
        final oR = (y * n + (x + 2)) * 4;
        final oD = ((y + 2) * n + x) * 4;
        final gx = (rgba96[oR] - rgba96[o]).abs() +
            (rgba96[oR + 1] - rgba96[o + 1]).abs() +
            (rgba96[oR + 2] - rgba96[o + 2]).abs();
        final gy = (rgba96[oD] - rgba96[o]).abs() +
            (rgba96[oD + 1] - rgba96[o + 1]).abs() +
            (rgba96[oD + 2] - rgba96[o + 2]).abs();
        final energy = (gx + gy).toDouble();
        if (energy > 45) {
          sumW += energy;
          sumX += (x / n) * energy;
          sumY += (y / n) * energy;
        }
      }
    }
    if (sumW < 100) return const Offset(0.5, 0.5);
    return Offset(
      (sumX / sumW).clamp(0.15, 0.85),
      (sumY / sumW).clamp(0.15, 0.85),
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

/// Top-level Isolate helper producing a fast `<= 768px` EXIF-oriented JPEG
/// for ML Kit Subject Segmentation so 12–50MP camera photos never trigger
/// Android Binder IPC OOM on entry-level phones.
Uint8List _makeMlKitProxyJpeg(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) return rawBytes;
  var working = img.bakeOrientation(decoded);
  if (working.width > 768 || working.height > 768) {
    working = working.width >= working.height
        ? img.copyResize(working, width: 768)
        : img.copyResize(working, height: 768);
  }
  return Uint8List.fromList(img.encodeJpg(working, quality: 90));
}
