import 'dart:convert';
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

class SquareInpaintPatch {
  const SquareInpaintPatch({
    required this.patchImageBytes,
    required this.patchMaskBytes,
    required this.cropX,
    required this.cropY,
    required this.cropSize,
  });

  final Uint8List patchImageBytes;
  final Uint8List patchMaskBytes;
  final int cropX;
  final int cropY;
  final int cropSize;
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
  static const List<String> _geminiImageModels = [
    'gemini-2.5-flash-image',
    'gemini-3.1-flash-image',
    'gemini-2.0-flash-exp-image-generation',
  ];

  /// Checks `GET <workerUrl>/health` on the user's free Cloudflare Worker.
  static Future<({bool ok, String message})> checkCloudflareWorkerHealth(
    String workerUrl,
  ) async {
    final base = workerUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (!base.startsWith('http://') && !base.startsWith('https://')) {
      return (ok: false, message: 'URL harus diawali https://');
    }
    try {
      final resp = await http
          .get(Uri.parse('$base/health'))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        return (ok: true, message: 'Terhubung ke Cloudflare Workers AI (Gratis)');
      }
      return (ok: false, message: 'Server merespons status ${resp.statusCode}');
    } catch (_) {
      return (ok: false, message: 'Tidak dapat menjangkau URL Worker.');
    }
  }

  /// Crops a generous 2.2x square context window around [strokes] resized to
  /// `512x512` (optimal native resolution for Stable Diffusion v1.5 Inpainting)
  /// along with a pixel-aligned `512x512` white-on-black mask PNG.
  static Future<SquareInpaintPatch> prepareSquareInpaintPatch({
    required Uint8List originalBytes,
    required List<List<double>> strokes,
  }) {
    final payload = _AnnotatePayload(bytes: originalBytes, strokes: strokes);
    return Isolate.run(() => _prepareSquarePatchWorker(payload));
  }

  /// Composites a `512x512` inpainted patch returned by Cloudflare Workers AI
  /// back onto the exact full-resolution original photo ONLY inside the
  /// dilated & Gaussian-feathered stroke mask (preserving 100% original pixels outside).
  static Future<Uint8List> compositeSquarePatchBack({
    required Uint8List originalBytes,
    required Uint8List inpaintedPatchBytes,
    required int cropX,
    required int cropY,
    required int cropSize,
    required List<List<double>> strokes,
  }) {
    final payload = _SquareCompositePayload(
      originalBytes: originalBytes,
      patchBytes: inpaintedPatchBytes,
      cropX: cropX,
      cropY: cropY,
      cropSize: cropSize,
      strokes: strokes,
    );
    return Isolate.run(() => _compositeSquarePatchWorker(payload));
  }

  /// Free Generative Object Removal via the developer's **Cloudflare Workers AI**
  /// (`@cf/runwayml/stable-diffusion-v1-5-inpainting` — 10,000 free Neurons/day).
  static Future<CloudCleanupResult> removeObjectWithCloudflareWorker({
    required Uint8List imageBytes,
    required List<List<double>> strokes,
    required String workerUrl,
  }) async {
    final base = workerUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (!base.startsWith('http://') && !base.startsWith('https://')) {
      return const CloudCleanupResult(
        bytes: null,
        usedCloudAi: false,
        errorMessage: 'URL Cloudflare Worker belum diatur.',
      );
    }

    try {
      final patch = await prepareSquareInpaintPatch(
        originalBytes: imageBytes,
        strokes: strokes,
      );

      final uri = Uri.parse('$base/inpaint');
      final req = http.MultipartRequest('POST', uri)
        ..files.add(
          http.MultipartFile.fromBytes(
            'image',
            patch.patchImageBytes,
            filename: 'patch.jpg',
          ),
        )
        ..files.add(
          http.MultipartFile.fromBytes(
            'mask',
            patch.patchMaskBytes,
            filename: 'mask.png',
          ),
        );

      final streamed = await req.send().timeout(const Duration(seconds: 45));
      final bodyBytes = await streamed.stream.toBytes();
      if (streamed.statusCode == 200 && bodyBytes.isNotEmpty) {
        final merged = await compositeSquarePatchBack(
          originalBytes: imageBytes,
          inpaintedPatchBytes: bodyBytes,
          cropX: patch.cropX,
          cropY: patch.cropY,
          cropSize: patch.cropSize,
          strokes: strokes,
        );
        return CloudCleanupResult(bytes: merged, usedCloudAi: true);
      }

      String err = 'Cloudflare AI error (${streamed.statusCode}).';
      try {
        final parsed = jsonDecode(utf8.decode(bodyBytes)) as Map<String, dynamic>;
        if (parsed['error'] != null) err = parsed['error'].toString();
      } catch (_) {}
      return CloudCleanupResult(
        bytes: null,
        usedCloudAi: false,
        errorMessage: err,
      );
    } catch (_) {
      return const CloudCleanupResult(
        bytes: null,
        usedCloudAi: false,
        errorMessage: 'Gagal terhubung ke Cloudflare Worker (periksa URL & internet).',
      );
    }
  }

  /// Creates an annotated JPEG highlighting the user's strokes in vivid magenta
  /// so Gemini Native Image Editing knows the exact object/person to remove.
  static Future<Uint8List> buildAnnotatedHighlightJpeg({
    required Uint8List originalBytes,
    required List<List<double>> strokes,
  }) {
    final payload = _AnnotatePayload(bytes: originalBytes, strokes: strokes);
    return Isolate.run(() => _buildAnnotatedHighlightWorker(payload));
  }

  /// Photoshop-style **Seamless Masked Fill Compositing**:
  /// blends Gemini's generated output ONLY inside the smoothly feathered painted
  /// mask while preserving 100% untouched original pixels outside the mask
  /// (so faces, text, and sharpness outside the erased object never shift).
  static Future<Uint8List> compositeSeamlessMaskedFill({
    required Uint8List originalBytes,
    required Uint8List generatedBytes,
    required List<List<double>> strokes,
  }) {
    final payload = _CompositePayload(
      originalBytes: originalBytes,
      generatedBytes: generatedBytes,
      strokes: strokes,
    );
    return Isolate.run(() => _compositeSeamlessFillWorker(payload));
  }

  /// Photorealistic Generative Object Removal powered by **Google Gemini Native
  /// Image Editing** (`gemini-2.5-flash-image` / `gemini-3.1-flash-image`).
  ///
  /// Sends both the original photo and a magenta-highlighted mask copy, then
  /// seamlessly blends ONLY the reconstructed area back onto the original photo.
  static Future<CloudCleanupResult> removeObjectWithGemini({
    required Uint8List imageBytes,
    required List<List<double>> strokes,
    required String apiKey,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      return const CloudCleanupResult(
        bytes: null,
        usedCloudAi: false,
        errorMessage: 'API key Gemini belum diatur.',
      );
    }

    try {
      final annotatedBytes = await buildAnnotatedHighlightJpeg(
        originalBytes: imageBytes,
        strokes: strokes,
      );
      final origB64 = base64Encode(imageBytes);
      final maskB64 = base64Encode(annotatedBytes);

      const prompt =
          'Image 1 is the original photograph. Image 2 shows the exact unwanted '
          'object or person painted over in bright solid magenta-pink. '
          'Completely remove everything covered by the bright magenta-pink mask '
          'from Image 1, and photorealistically reconstruct the hidden background '
          '(continuing walls, murals, text, furniture, tables, chairs, gravel/floor, '
          'natural shadows, lighting, color temperature, and subtle camera grain) '
          'so the result looks 100% authentic as if the object was never there. '
          'Do NOT leave any magenta color, blur smear, or ghost silhouette. '
          'Keep all people, faces, objects, framing, and aspect ratio outside the '
          'magenta area completely identical to Image 1.';

      final bodyJson = jsonEncode({
        'contents': [
          {
            'role': 'user',
            'parts': [
              {
                'inlineData': {
                  'mimeType': 'image/jpeg',
                  'data': origB64,
                },
              },
              {
                'inlineData': {
                  'mimeType': 'image/jpeg',
                  'data': maskB64,
                },
              },
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {
          'responseModalities': ['TEXT', 'IMAGE'],
          'temperature': 0.25,
        },
      });

      String lastError = 'Gemini AI gagal mengembalikan gambar.';
      for (final model in _geminiImageModels) {
        final uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
        );
        final resp = await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': trimmedKey,
              },
              body: bodyJson,
            )
            .timeout(const Duration(seconds: 45));

        if (resp.statusCode == 200) {
          final parsed = jsonDecode(resp.body) as Map<String, dynamic>;
          final generatedBytes = _extractGeminiImageBytes(parsed);
          if (generatedBytes != null && generatedBytes.isNotEmpty) {
            final blended = await compositeSeamlessMaskedFill(
              originalBytes: imageBytes,
              generatedBytes: generatedBytes,
              strokes: strokes,
            );
            return CloudCleanupResult(bytes: blended, usedCloudAi: true);
          }
          lastError = 'Gemini tidak menghasilkan gambar untuk area ini.';
          continue;
        }

        if (resp.statusCode == 401 || resp.statusCode == 403) {
          return const CloudCleanupResult(
            bytes: null,
            usedCloudAi: false,
            errorMessage: 'API key Gemini tidak valid atau akses ditolak (403).',
          );
        }
        if (resp.statusCode == 429) {
          return const CloudCleanupResult(
            bytes: null,
            usedCloudAi: false,
            errorMessage:
                'Kuota / billing Gemini Image API penuh (429). Aktifkan billing atau tunggu sebentar.',
          );
        }
        if (resp.statusCode == 404) {
          lastError = 'Model $model tidak tersedia, mencoba model cadangan...';
          continue;
        }

        // Extract concise API error message if present
        try {
          final errJson = jsonDecode(resp.body) as Map<String, dynamic>;
          final msg = (errJson['error'] as Map<String, dynamic>?)?['message']
              ?.toString();
          lastError = msg != null && msg.isNotEmpty
              ? 'Gemini (${resp.statusCode}): $msg'
              : 'Gemini API error (${resp.statusCode}).';
        } catch (_) {
          lastError = 'Gemini API error (${resp.statusCode}).';
        }
      }

      return CloudCleanupResult(
        bytes: null,
        usedCloudAi: false,
        errorMessage: lastError,
      );
    } catch (_) {
      return const CloudCleanupResult(
        bytes: null,
        usedCloudAi: false,
        errorMessage: 'Tidak dapat terhubung ke Gemini API (periksa internet).',
      );
    }
  }

  static Uint8List? _extractGeminiImageBytes(Map<String, dynamic> json) {
    final candidates = json['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) return null;
    for (final cand in candidates) {
      final content = (cand as Map<String, dynamic>)['content']
          as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>?;
      if (parts == null) continue;
      for (final part in parts) {
        final p = part as Map<String, dynamic>;
        final inline = (p['inlineData'] ?? p['inline_data'])
            as Map<String, dynamic>?;
        final data = inline?['data']?.toString();
        if (data != null && data.isNotEmpty) {
          return base64Decode(data);
        }
      }
    }
    return null;
  }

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

class _AnnotatePayload {
  const _AnnotatePayload({required this.bytes, required this.strokes});
  final Uint8List bytes;
  final List<List<double>> strokes;
}

Uint8List _buildAnnotatedHighlightWorker(_AnnotatePayload payload) {
  final decoded = img.decodeImage(payload.bytes);
  if (decoded == null) return payload.bytes;
  final copy = decoded.clone();
  final w = copy.width;
  final h = copy.height;
  final shortSide = math.min(w, h);

  for (final s in payload.strokes) {
    final cx = (s[0].clamp(0.0, 1.0) * (w - 1)).round();
    final cy = (s[1].clamp(0.0, 1.0) * (h - 1)).round();
    final r = math.max(5, (s[2] * shortSide * 1.08).round());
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
          // Vivid unmistakable magenta highlight so Gemini targets exact object bounds
          copy.setPixelRgb(x, y, 255, 0, 140);
        }
      }
    }
  }
  return Uint8List.fromList(img.encodeJpg(copy, quality: 90));
}

class _CompositePayload {
  const _CompositePayload({
    required this.originalBytes,
    required this.generatedBytes,
    required this.strokes,
  });
  final Uint8List originalBytes;
  final Uint8List generatedBytes;
  final List<List<double>> strokes;
}

Uint8List _compositeSeamlessFillWorker(_CompositePayload payload) {
  final orig = img.decodeImage(payload.originalBytes);
  final genRaw = img.decodeImage(payload.generatedBytes);
  if (orig == null || genRaw == null) return payload.generatedBytes;

  final w = orig.width;
  final h = orig.height;
  final gen = (genRaw.width == w && genRaw.height == h)
      ? genRaw
      : img.copyResize(
          genRaw,
          width: w,
          height: h,
          interpolation: img.Interpolation.cubic,
        );

  // Build soft dilated + feathered alpha mask on a compact 256px grid for fast silky edges
  const mSize = 256;
  final maskImg = img.Image(width: mSize, height: mSize, numChannels: 1);
  img.fill(maskImg, color: img.ColorRgb8(0, 0, 0));

  final aspect = w / math.max(1.0, h.toDouble());
  for (final s in payload.strokes) {
    final cx = (s[0].clamp(0.0, 1.0) * (mSize - 1)).round();
    final cy = (s[1].clamp(0.0, 1.0) * (mSize - 1)).round();
    // Dilate slightly (+18%) so cast shadows & outer fringe of removed object are also replaced
    final rx = math.max(
      4,
      ((s[2] * (aspect >= 1.0 ? (1.0 / aspect) : 1.0)) * mSize * 1.18).round(),
    );
    final ry = math.max(
      4,
      ((s[2] * (aspect < 1.0 ? aspect : 1.0)) * mSize * 1.18).round(),
    );
    final x0 = math.max(0, cx - rx);
    final x1 = math.min(mSize - 1, cx + rx);
    final y0 = math.max(0, cy - ry);
    final y1 = math.min(mSize - 1, cy + ry);
    for (var y = y0; y <= y1; y++) {
      final ny = (y - cy) / math.max(1, ry);
      for (var x = x0; x <= x1; x++) {
        final nx = (x - cx) / math.max(1, rx);
        if (nx * nx + ny * ny <= 1.0) {
          maskImg.setPixelR(x, y, 255);
        }
      }
    }
  }

  final softMask = img.gaussianBlur(maskImg, radius: 4);
  final out = orig.clone();
  final invW = (mSize - 1) / math.max(1, w - 1);
  final invH = (mSize - 1) / math.max(1, h - 1);

  for (var y = 0; y < h; y++) {
    final my = (y * invH).round().clamp(0, mSize - 1);
    for (var x = 0; x < w; x++) {
      final mx = (x * invW).round().clamp(0, mSize - 1);
      final alpha = (softMask.getPixel(mx, my).r / 255.0).clamp(0.0, 1.0);
      if (alpha <= 0.004) continue;

      final gp = gen.getPixel(x, y);
      if (alpha >= 0.996) {
        out.setPixelRgb(x, y, gp.r.toInt(), gp.g.toInt(), gp.b.toInt());
      } else {
        final op = orig.getPixel(x, y);
        final rr = (op.r * (1.0 - alpha) + gp.r * alpha).round().clamp(0, 255);
        final gg = (op.g * (1.0 - alpha) + gp.g * alpha).round().clamp(0, 255);
        final bb = (op.b * (1.0 - alpha) + gp.b * alpha).round().clamp(0, 255);
        out.setPixelRgb(x, y, rr, gg, bb);
      }
    }
  }

  return Uint8List.fromList(img.encodeJpg(out, quality: 94));
}

SquareInpaintPatch _prepareSquarePatchWorker(_AnnotatePayload payload) {
  final decoded = img.decodeImage(payload.bytes);
  if (decoded == null) {
    return SquareInpaintPatch(
      patchImageBytes: payload.bytes,
      patchMaskBytes: payload.bytes,
      cropX: 0,
      cropY: 0,
      cropSize: 512,
    );
  }
  final w = decoded.width;
  final h = decoded.height;
  final shortSide = math.min(w, h);

  var minX = w;
  var maxX = 0;
  var minY = h;
  var maxY = 0;
  for (final s in payload.strokes) {
    final cx = (s[0].clamp(0.0, 1.0) * (w - 1)).round();
    final cy = (s[1].clamp(0.0, 1.0) * (h - 1)).round();
    final r = math.max(8, (s[2] * shortSide * 1.15).round());
    minX = math.min(minX, cx - r);
    maxX = math.max(maxX, cx + r);
    minY = math.min(minY, cy - r);
    maxY = math.max(maxY, cy + r);
  }

  minX = minX.clamp(0, w - 1);
  maxX = maxX.clamp(0, w - 1);
  minY = minY.clamp(0, h - 1);
  maxY = maxY.clamp(0, h - 1);

  final objSpan = math.max(maxX - minX + 1, maxY - minY + 1);
  // Generous 2.4x surrounding context square (capped at shortest side of image)
  final cropSize = math
      .min(shortSide, math.max(192, (objSpan * 2.4).round()))
      .clamp(64, shortSide)
      .toInt();
  final centerX = ((minX + maxX) * 0.5).round();
  final centerY = ((minY + maxY) * 0.5).round();
  final cropX =
      (centerX - cropSize ~/ 2).clamp(0, math.max(0, w - cropSize)).toInt();
  final cropY =
      (centerY - cropSize ~/ 2).clamp(0, math.max(0, h - cropSize)).toInt();

  final cropped = img.copyCrop(
    decoded,
    x: cropX,
    y: cropY,
    width: cropSize,
    height: cropSize,
  );
  final patchImg512 = img.copyResize(
    cropped,
    width: 512,
    height: 512,
    interpolation: img.Interpolation.cubic,
  );

  // Build pixel-aligned 512x512 binary mask (white = area to inpaint, black = keep)
  final mask512 = img.Image(width: 512, height: 512, numChannels: 3);
  img.fill(mask512, color: img.ColorRgb8(0, 0, 0));
  final scale = 512.0 / math.max(1, cropSize);

  for (final s in payload.strokes) {
    final sx = s[0].clamp(0.0, 1.0) * (w - 1);
    final sy = s[1].clamp(0.0, 1.0) * (h - 1);
    final sr = math.max(8.0, s[2] * shortSide * 1.15);

    final mx = ((sx - cropX) * scale).round();
    final my = ((sy - cropY) * scale).round();
    final mr = math.max(6, (sr * scale).round());
    final mr2 = mr * mr;
    final x0 = math.max(0, mx - mr);
    final x1 = math.min(511, mx + mr);
    final y0 = math.max(0, my - mr);
    final y1 = math.min(511, my + mr);
    for (var y = y0; y <= y1; y++) {
      final dy = y - my;
      final dy2 = dy * dy;
      for (var x = x0; x <= x1; x++) {
        final dx = x - mx;
        if (dx * dx + dy2 <= mr2) {
          mask512.setPixelRgb(x, y, 255, 255, 255);
        }
      }
    }
  }

  return SquareInpaintPatch(
    patchImageBytes: Uint8List.fromList(img.encodeJpg(patchImg512, quality: 92)),
    patchMaskBytes: Uint8List.fromList(img.encodePng(mask512, level: 3)),
    cropX: cropX,
    cropY: cropY,
    cropSize: cropSize,
  );
}

class _SquareCompositePayload {
  const _SquareCompositePayload({
    required this.originalBytes,
    required this.patchBytes,
    required this.cropX,
    required this.cropY,
    required this.cropSize,
    required this.strokes,
  });

  final Uint8List originalBytes;
  final Uint8List patchBytes;
  final int cropX;
  final int cropY;
  final int cropSize;
  final List<List<double>> strokes;
}

Uint8List _compositeSquarePatchWorker(_SquareCompositePayload payload) {
  final orig = img.decodeImage(payload.originalBytes);
  final patchRaw = img.decodeImage(payload.patchBytes);
  if (orig == null || patchRaw == null) return payload.originalBytes;

  final w = orig.width;
  final h = orig.height;
  final shortSide = math.min(w, h);
  final cs = payload.cropSize.clamp(16, math.min(w, h)).toInt();
  final cx0 = payload.cropX.clamp(0, math.max(0, w - cs)).toInt();
  final cy0 = payload.cropY.clamp(0, math.max(0, h - cs)).toInt();

  final patchResized = (patchRaw.width == cs && patchRaw.height == cs)
      ? patchRaw
      : img.copyResize(
          patchRaw,
          width: cs,
          height: cs,
          interpolation: img.Interpolation.cubic,
        );

  // Build soft Gaussian-feathered mask in patch coordinates
  const mSize = 256;
  final maskImg = img.Image(width: mSize, height: mSize, numChannels: 1);
  img.fill(maskImg, color: img.ColorRgb8(0, 0, 0));
  final scale = mSize / math.max(1.0, cs.toDouble());

  for (final s in payload.strokes) {
    final sx = s[0].clamp(0.0, 1.0) * (w - 1);
    final sy = s[1].clamp(0.0, 1.0) * (h - 1);
    final sr = math.max(8.0, s[2] * shortSide * 1.18);
    final mx = ((sx - cx0) * scale).round();
    final my = ((sy - cy0) * scale).round();
    final mr = math.max(4, (sr * scale).round());
    final mr2 = mr * mr;
    final x0 = math.max(0, mx - mr);
    final x1 = math.min(mSize - 1, mx + mr);
    final y0 = math.max(0, my - mr);
    final y1 = math.min(mSize - 1, my + mr);
    for (var y = y0; y <= y1; y++) {
      final dy = y - my;
      final dy2 = dy * dy;
      for (var x = x0; x <= x1; x++) {
        final dx = x - mx;
        if (dx * dx + dy2 <= mr2) {
          maskImg.setPixelR(x, y, 255);
        }
      }
    }
  }

  final softMask = img.gaussianBlur(maskImg, radius: 5);
  final out = orig.clone();
  final invCs = (mSize - 1) / math.max(1, cs - 1);

  for (var py = 0; py < cs; py++) {
    final iy = cy0 + py;
    if (iy < 0 || iy >= h) continue;
    final my = (py * invCs).round().clamp(0, mSize - 1);
    for (var px = 0; px < cs; px++) {
      final ix = cx0 + px;
      if (ix < 0 || ix >= w) continue;
      final mx = (px * invCs).round().clamp(0, mSize - 1);
      final alpha = (softMask.getPixel(mx, my).r / 255.0).clamp(0.0, 1.0);
      if (alpha <= 0.004) continue;

      final gp = patchResized.getPixel(px, py);
      if (alpha >= 0.996) {
        out.setPixelRgb(ix, iy, gp.r.toInt(), gp.g.toInt(), gp.b.toInt());
      } else {
        final op = orig.getPixel(ix, iy);
        out.setPixelRgb(
          ix,
          iy,
          (op.r * (1.0 - alpha) + gp.r * alpha).round().clamp(0, 255),
          (op.g * (1.0 - alpha) + gp.g * alpha).round().clamp(0, 255),
          (op.b * (1.0 - alpha) + gp.b * alpha).round().clamp(0, 255),
        );
      }
    }
  }

  return Uint8List.fromList(img.encodeJpg(out, quality: 94));
}
