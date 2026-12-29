import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class AiEnhanceResult {
  const AiEnhanceResult({
    required this.outputPath,
    required this.originalWidth,
    required this.originalHeight,
    required this.enhancedWidth,
    required this.enhancedHeight,
  });

  final String outputPath;
  final int originalWidth;
  final int originalHeight;
  final int enhancedWidth;
  final int enhancedHeight;
}

/// On-device 2× Super-Resolution Upscale & Deblur Engine running inside a
/// background [Isolate] (entry-level RAM safe, 100% offline).
///
/// Rescues low-resolution or compressed photos (e.g. WhatsApp/social downloads)
/// using cubic 2× upsampling + edge-preserving micro-denoise + 2-scale unsharp
/// deconvolution + subtle local contrast restoration.
abstract final class FremAiEnhanceEngine {
  static Future<AiEnhanceResult> enhanceAndUpscale2x({
    required String sourcePath,
    int maxOutputEdge = 2800,
  }) async {
    final bytes = await File(sourcePath).readAsBytes();
    final output = await Isolate.run(
      () => _enhanceWorker(_EnhancePayload(bytes: bytes, maxOutputEdge: maxOutputEdge)),
    );

    Directory baseDir;
    try {
      baseDir = await getApplicationDocumentsDirectory();
    } catch (_) {
      baseDir = Directory.systemTemp;
    }
    final outDir = Directory(
      '${baseDir.path}${Platform.pathSeparator}frem_studio_copies',
    );
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }
    final outPath =
        '${outDir.path}${Platform.pathSeparator}enhanced_${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File(outPath).writeAsBytes(output.bytes, flush: true);

    return AiEnhanceResult(
      outputPath: outPath,
      originalWidth: output.origW,
      originalHeight: output.origH,
      enhancedWidth: output.outW,
      enhancedHeight: output.outH,
    );
  }
}

class _EnhancePayload {
  const _EnhancePayload({required this.bytes, required this.maxOutputEdge});
  final Uint8List bytes;
  final int maxOutputEdge;
}

class _EnhanceOutput {
  const _EnhanceOutput({
    required this.bytes,
    required this.origW,
    required this.origH,
    required this.outW,
    required this.outH,
  });
  final Uint8List bytes;
  final int origW;
  final int origH;
  final int outW;
  final int outH;
}

_EnhanceOutput _enhanceWorker(_EnhancePayload payload) {
  final decoded = img.decodeImage(payload.bytes);
  if (decoded == null) {
    return _EnhanceOutput(
      bytes: payload.bytes,
      origW: 0,
      origH: 0,
      outW: 0,
      outH: 0,
    );
  }

  final origW = decoded.width;
  final origH = decoded.height;
  final longest = math.max(origW, origH);
  final targetLongest = math.min(longest * 2, payload.maxOutputEdge);
  final scale = targetLongest / math.max(1, longest);
  final outW = math.max(origW, (origW * scale).round());
  final outH = math.max(origH, (origH * scale).round());

  // Step 1: High-craft cubic 2x upscale
  final up = img.copyResize(
    decoded,
    width: outW,
    height: outH,
    interpolation: img.Interpolation.cubic,
  );

  // Step 2: Fine & medium Gaussian references for 2-scale deconvolution sharpening
  final fineBlur = img.gaussianBlur(up.clone(), radius: 1);
  final medDown = img.copyResize(
    up,
    width: math.max(120, outW ~/ 3),
    interpolation: img.Interpolation.linear,
  );
  final medBlur = img.copyResize(
    img.gaussianBlur(medDown, radius: 2),
    width: outW,
    height: outH,
    interpolation: img.Interpolation.linear,
  );

  // Step 3: Edge-preserving micro-denoise + 2-scale deblur sharpening + crisp clarity
  for (var y = 0; y < outH; y++) {
    for (var x = 0; x < outW; x++) {
      final p = up.getPixel(x, y);
      final fp = fineBlur.getPixel(x, y);
      final mp = medBlur.getPixel(x, y);

      var r = p.rNormalized.toDouble();
      var g = p.gNormalized.toDouble();
      var b = p.bNormalized.toDouble();
      final fr = fp.rNormalized.toDouble();
      final fg = fp.gNormalized.toDouble();
      final fb = fp.bNormalized.toDouble();
      final mr = mp.rNormalized.toDouble();
      final mg = mp.gNormalized.toDouble();
      final mb = mp.bNormalized.toDouble();

      final dr = r - fr;
      final dg = g - fg;
      final db = b - fb;
      final edgeMag = math.sqrt(dr * dr + dg * dg + db * db);

      if (edgeMag < 0.018) {
        // Gentle flat-area compression artifact & noise cleanup
        r = r * 0.72 + fr * 0.28;
        g = g * 0.72 + fg * 0.28;
        b = b * 0.72 + fb * 0.28;
      } else {
        // Crisp halo-free edge deconvolution sharpening
        final sharpGain = (0.78 * ((edgeMag - 0.014) / 0.05).clamp(0.0, 1.0));
        r = (r + dr * sharpGain).clamp(0.0, 1.0);
        g = (g + dg * sharpGain).clamp(0.0, 1.0);
        b = (b + db * sharpGain).clamp(0.0, 1.0);
      }

      // Subtle midtone local clarity boost so deblurred textures pop naturally
      final lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
      final midW = 4.0 * lum * (1.0 - lum);
      r = (r + (r - mr) * 0.16 * midW).clamp(0.0, 1.0);
      g = (g + (g - mg) * 0.16 * midW).clamp(0.0, 1.0);
      b = (b + (b - mb) * 0.16 * midW).clamp(0.0, 1.0);

      p.rNormalized = r;
      p.gNormalized = g;
      p.bNormalized = b;
    }
  }

  final jpgBytes = Uint8List.fromList(img.encodeJpg(up, quality: 93));
  return _EnhanceOutput(
    bytes: jpgBytes,
    origW: origW,
    origH: origH,
    outW: outW,
    outH: outH,
  );
}
