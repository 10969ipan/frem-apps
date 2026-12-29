import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import '../engine/subject_mask_engine.dart';

class CloudCleanupResult {
  const CloudCleanupResult({
    required this.bytes,
    required this.usedCloudAi,
    this.errorMessage,
  });

  final Uint8List? bytes;
  final bool usedCloudAi;
  final String? errorMessage;
}

class CloudBgMatteResult {
  const CloudBgMatteResult({
    required this.matte,
    required this.providerName,
    this.errorMessage,
  });

  final Uint8List? matte;
  final String providerName;
  final String? errorMessage;
}

/// Optional **Cloud Studio AI** integration for entry-level smartphones
/// (zero APK bloat — runs on cloud GPUs ONLY when the user configures their own
/// optional ClipDrop or Remove.bg API key in Settings → AI & Otomatisasi):
///
/// 1. **ClipDrop Cleanup API (`LaMa` Generative Inpainting):**
///    Photorealistically erases large objects/people and reconstructs hidden
///    backgrounds (chairs, walls, tablecloths).
/// 2. **Remove.bg & ClipDrop Remove Background API:**
///    Produces studio hair-strand cutouts and extracts their 8-bit Alpha matte
///    into Frem's non-destructive `SubjectMaskEngine` so users can STILL switch
///    background colors, blur, transparency, and paint `Pulihkan Area` freely!
abstract final class FremCloudStudioAiService {
  /// Converts normalized circular brush strokes (`[x, y, radius]`) into a crisp
  /// binary black-background / white-mask PNG matching [width] × [height] for
  /// ClipDrop Cleanup (LaMa) API.
  static Future<Uint8List> buildBinaryMaskPng({
    required int width,
    required int height,
    required List<List<double>> strokes,
  }) {
    final payload = _MaskBuildPayload(
      width: width,
      height: height,
      strokes: strokes,
    );
    return Isolate.run(() => _buildBinaryMaskWorker(payload));
  }

  /// Extracts a `320×320` single-channel alpha matte (`0..255`) from a transparent
  /// PNG returned by Remove.bg, ClipDrop Remove Background, or ML Kit Subject Segmentation.
  static Future<Uint8List?> extractAlphaMatteFromPng(Uint8List pngBytes) {
    return Isolate.run(() => _extractAlphaMatteWorker(pngBytes));
  }

  /// Calls **ClipDrop Cleanup API** (`POST https://clipdrop-api.co/cleanup/v1`)
  /// using LaMa generative inpainting (`mode=quality`).
  static Future<CloudCleanupResult> cleanupObjectWithClipDrop({
    required Uint8List imageBytes,
    required int imageWidth,
    required int imageHeight,
    required List<List<double>> strokes,
    required String apiKey,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      return const CloudCleanupResult(
        bytes: null,
        usedCloudAi: false,
        errorMessage: 'API key ClipDrop belum diatur.',
      );
    }

    try {
      final maskPng = await buildBinaryMaskPng(
        width: imageWidth,
        height: imageHeight,
        strokes: strokes,
      );

      final uri = Uri.parse('https://clipdrop-api.co/cleanup/v1');
      final req = http.MultipartRequest('POST', uri)
        ..headers['x-api-key'] = trimmedKey
        ..fields['mode'] = 'quality'
        ..files.add(
          http.MultipartFile.fromBytes(
            'image_file',
            imageBytes,
            filename: 'photo.jpg',
          ),
        )
        ..files.add(
          http.MultipartFile.fromBytes(
            'mask_file',
            maskPng,
            filename: 'mask.png',
          ),
        );

      final streamed = await req.send().timeout(const Duration(seconds: 30));
      final bodyBytes = await streamed.stream.toBytes();
      if (streamed.statusCode == 200 && bodyBytes.isNotEmpty) {
        return CloudCleanupResult(bytes: bodyBytes, usedCloudAi: true);
      }

      return CloudCleanupResult(
        bytes: null,
        usedCloudAi: false,
        errorMessage: streamed.statusCode == 401 || streamed.statusCode == 403
            ? 'API key ClipDrop tidak valid atau kuota habis.'
            : 'ClipDrop API error (${streamed.statusCode}).',
      );
    } catch (_) {
      return const CloudCleanupResult(
        bytes: null,
        usedCloudAi: false,
        errorMessage: 'Tidak dapat terhubung ke Cloud AI (beralih ke AI Offline).',
      );
    }
  }

  /// Calls **Remove.bg** (priority if configured) or **ClipDrop Remove Background**
  /// to compute a studio hair-strand alpha matte (`320×320`) that feeds directly
  /// into Frem's non-destructive GPU Background Removal shader.
  static Future<CloudBgMatteResult> segmentWithCloudAi({
    required String filePath,
    String removeBgApiKey = '',
    String clipDropApiKey = '',
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return const CloudBgMatteResult(
        matte: null,
        providerName: 'Cloud AI',
        errorMessage: 'Berkas foto tidak ditemukan.',
      );
    }

    final rawBytes = await file.readAsBytes();
    final uploadBytes = await Isolate.run(() => _prepareUploadJpeg(rawBytes));

    if (removeBgApiKey.trim().isNotEmpty) {
      final res = await _callRemoveBg(uploadBytes, removeBgApiKey.trim());
      if (res.matte != null) return res;
      if (clipDropApiKey.trim().isEmpty) return res;
    }

    if (clipDropApiKey.trim().isNotEmpty) {
      return _callClipDropRemoveBg(uploadBytes, clipDropApiKey.trim());
    }

    return const CloudBgMatteResult(
      matte: null,
      providerName: 'Cloud AI',
      errorMessage: 'API key Remove.bg atau ClipDrop belum diatur.',
    );
  }

  static Future<CloudBgMatteResult> _callRemoveBg(
    Uint8List jpegBytes,
    String apiKey,
  ) async {
    try {
      final uri = Uri.parse('https://api.remove.bg/v1.0/removebg');
      final req = http.MultipartRequest('POST', uri)
        ..headers['X-Api-Key'] = apiKey
        ..fields['size'] = 'auto'
        ..fields['format'] = 'png'
        ..files.add(
          http.MultipartFile.fromBytes(
            'image_file',
            jpegBytes,
            filename: 'photo.jpg',
          ),
        );

      final streamed = await req.send().timeout(const Duration(seconds: 30));
      final body = await streamed.stream.toBytes();
      if (streamed.statusCode == 200 && body.isNotEmpty) {
        final matte = await extractAlphaMatteFromPng(body);
        if (matte != null) {
          return CloudBgMatteResult(matte: matte, providerName: 'Remove.bg AI');
        }
      }
      return CloudBgMatteResult(
        matte: null,
        providerName: 'Remove.bg AI',
        errorMessage: streamed.statusCode == 402 || streamed.statusCode == 403
            ? 'API key Remove.bg tidak valid atau kredit habis.'
            : 'Remove.bg API error (${streamed.statusCode}).',
      );
    } catch (_) {
      return const CloudBgMatteResult(
        matte: null,
        providerName: 'Remove.bg AI',
        errorMessage: 'Gagal terhubung ke Remove.bg.',
      );
    }
  }

  static Future<CloudBgMatteResult> _callClipDropRemoveBg(
    Uint8List jpegBytes,
    String apiKey,
  ) async {
    try {
      final uri = Uri.parse('https://clipdrop-api.co/remove-background/v1');
      final req = http.MultipartRequest('POST', uri)
        ..headers['x-api-key'] = apiKey
        ..files.add(
          http.MultipartFile.fromBytes(
            'image_file',
            jpegBytes,
            filename: 'photo.jpg',
          ),
        );

      final streamed = await req.send().timeout(const Duration(seconds: 30));
      final body = await streamed.stream.toBytes();
      if (streamed.statusCode == 200 && body.isNotEmpty) {
        final matte = await extractAlphaMatteFromPng(body);
        if (matte != null) {
          return CloudBgMatteResult(matte: matte, providerName: 'ClipDrop AI');
        }
      }
      return CloudBgMatteResult(
        matte: null,
        providerName: 'ClipDrop AI',
        errorMessage: streamed.statusCode == 401 || streamed.statusCode == 403
            ? 'API key ClipDrop tidak valid atau kredit habis.'
            : 'ClipDrop RemoveBG error (${streamed.statusCode}).',
      );
    } catch (_) {
      return const CloudBgMatteResult(
        matte: null,
        providerName: 'ClipDrop AI',
        errorMessage: 'Gagal terhubung ke ClipDrop.',
      );
    }
  }
}

class _MaskBuildPayload {
  const _MaskBuildPayload({
    required this.width,
    required this.height,
    required this.strokes,
  });
  final int width;
  final int height;
  final List<List<double>> strokes;
}

Uint8List _buildBinaryMaskWorker(_MaskBuildPayload p) {
  final w = math.max(8, p.width);
  final h = math.max(8, p.height);
  final shortSide = math.min(w, h);
  final maskImg = img.Image(width: w, height: h, numChannels: 3);
  img.fill(maskImg, color: img.ColorRgb8(0, 0, 0));

  for (final s in p.strokes) {
    final cx = (s[0].clamp(0.0, 1.0) * (w - 1)).round();
    final cy = (s[1].clamp(0.0, 1.0) * (h - 1)).round();
    // Slight +15% dilation gives LaMa clean margin around object edges
    final r = math.max(6, (s[2] * shortSide * 1.15).round());
    final r2 = r * r;
    final x0 = math.max(0, cx - r);
    final x1 = math.min(w - 1, cx + r);
    final y0 = math.max(0, cy - r);
    final y1 = math.min(h - 1, cy + r);
    for (var y = y0; y <= y1; y++) {
      final dy = y - cy;
      final dy2 = dy * dy;
      for (var x = x0; x <= x1; x++) {
        final dx = x - cx;
        if (dx * dx + dy2 <= r2) {
          maskImg.setPixelRgb(x, y, 255, 255, 255);
        }
      }
    }
  }
  return Uint8List.fromList(img.encodePng(maskImg, level: 3));
}

Uint8List? _extractAlphaMatteWorker(Uint8List pngBytes) {
  final decoded = img.decodePng(pngBytes);
  if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
    return null;
  }
  const dstSize = SubjectMaskEngine.maskSize;
  final resized = (decoded.width == dstSize && decoded.height == dstSize)
      ? decoded
      : img.copyResize(
          decoded,
          width: dstSize,
          height: dstSize,
          interpolation: img.Interpolation.linear,
        );
  final out = Uint8List(dstSize * dstSize);
  for (var y = 0; y < dstSize; y++) {
    final row = y * dstSize;
    for (var x = 0; x < dstSize; x++) {
      final px = resized.getPixel(x, y);
      out[row + x] = (px.aNormalized * 255.0).round().clamp(0, 255);
    }
  }
  return out;
}

Uint8List _prepareUploadJpeg(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) return rawBytes;
  var working = img.bakeOrientation(decoded);
  if (working.width > 1600 || working.height > 1600) {
    working = working.width >= working.height
        ? img.copyResize(working, width: 1600)
        : img.copyResize(working, height: 1600);
  }
  return Uint8List.fromList(img.encodeJpg(working, quality: 92));
}
