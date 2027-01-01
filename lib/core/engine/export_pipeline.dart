import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/edit_config.dart';
import '../models/export_options.dart';
import '../models/photo_asset.dart';
import '../services/app_preferences_provider.dart';
import '../services/background_export.dart';
import '../services/gallery_saver_service.dart';
import 'creative_renderer.dart';
import 'curve_lut.dart';
import 'grading_tint.dart';
import 'detail_blur.dart';
import 'dng_raw_decoder.dart';
import 'exif_reader.dart';
import 'icc_exif_writer.dart';
import 'native_color_export.dart';
import 'subject_mask_engine.dart';

class WatermarkExportSpec {
  const WatermarkExportSpec({
    this.text,
    this.imagePath,
    this.x = 0.82,
    this.y = 0.90,
    this.scale = 0.24,
    this.opacity = 0.78,
  });

  final String? text;
  final String? imagePath;
  final double x;
  final double y;
  final double scale;
  final double opacity;

  bool get hasImage => imagePath != null && imagePath!.isNotEmpty;
  bool get hasText => text != null && text!.trim().isNotEmpty;
  bool get isActive => hasImage || hasText;

  static WatermarkExportSpec? fromPreferences(AppPreferencesState prefs) {
    if (!prefs.watermarkEnabled) return null;
    if (prefs.watermarkType == WatermarkType.image && prefs.hasWatermarkImage) {
      return WatermarkExportSpec(
        imagePath: prefs.watermarkImagePath,
        x: prefs.watermarkX,
        y: prefs.watermarkY,
        scale: prefs.watermarkScale,
        opacity: prefs.watermarkOpacity,
      );
    }
    return WatermarkExportSpec(
      text: prefs.watermarkText,
      x: prefs.watermarkX,
      y: prefs.watermarkY,
      scale: prefs.watermarkScale,
      opacity: prefs.watermarkOpacity,
    );
  }
}

class ExportResult {
  const ExportResult({
    required this.outputPath,
    required this.fileName,
    required this.fileSizeBytes,
    required this.width,
    required this.height,
    required this.savedToDeviceGallery,
    this.errorMessage,
  });

  final String outputPath;
  final String fileName;
  final int fileSizeBytes;
  final int width;
  final int height;
  final bool savedToDeviceGallery;
  final String? errorMessage;

  String get formattedSizeMb {
    final mb = fileSizeBytes / (1024 * 1024);
    if (mb < 0.1) {
      return '${(fileSizeBytes / 1024).round()} KB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }
}

/// Real-time streaming background-Isolate full-resolution export pipeline.
///
/// Uses `Isolate.spawn` + `ReceivePort` to emit continuous scanline-level progress
/// (`0% -> 100%`) while mirroring 100% of GPU edits (Crop/Flip/Rotate 90°, Lens Optics,
/// Poles Wajah, Light/Curves, 8-band HSL, Masks, Presets, Background Removal + Custom Color,
/// Display P3/sRGB ICC profile, EXIF, and XMP sidecars).
class FremExportPipeline {
  bool _cancelled = false;
  Isolate? _activeIsolate;

  void cancel() {
    _cancelled = true;
    _activeIsolate?.kill(priority: Isolate.immediate);
    _activeIsolate = null;
  }

  static double estimateFileSizeMb(PhotoAsset asset, ExportOptions options) {
    final scale = switch (options.resolution) {
      ExportResolution.original => 1.0,
      ExportResolution.uhd4k => 0.78,
      ExportResolution.qhd2k => 0.48,
      ExportResolution.web => 0.22,
    };
    final basePixels = (asset.width * asset.height) / 1e6;
    final bppFactor = switch (options.format) {
      ExportFormat.pngTransparent => 0.66,
      ExportFormat.dngRaw => 1.15,
      ExportFormat.jpeg => 0.24 * (options.compressionQuality / 100.0),
      ExportFormat.webp => 0.16 * (options.compressionQuality / 100.0),
    };
    return (basePixels * scale * bppFactor).clamp(0.2, 48.0);
  }

  static String extensionForFormat(ExportFormat format) => switch (format) {
        ExportFormat.pngTransparent => 'png',
        ExportFormat.jpeg => 'jpg',
        ExportFormat.dngRaw => 'png',
        ExportFormat.webp => 'webp',
      };

  static String displayExtensionForFormat(ExportFormat format) =>
      switch (format) {
        ExportFormat.pngTransparent => 'png',
        ExportFormat.jpeg => 'jpg',
        ExportFormat.dngRaw => 'dng',
        ExportFormat.webp => 'webp',
      };

  /// Pre-decodes any user watermark image (PNG/WebP/JPEG/HEIC/GIF/BMP) via
  /// Flutter's native codec into raw RGBA pixels so the background Isolate can
  /// composite ANY image format cleanly with full alpha transparency.
  static Future<(Uint8List rgba, int w, int h)?> _decodeWatermarkRgba(
    String path,
  ) async {
    try {
      final f = File(path);
      if (!await f.exists()) return null;
      final bytes = await f.readAsBytes();
      try {
        final codec = await ui.instantiateImageCodec(bytes, targetWidth: 640);
        final frame = await codec.getNextFrame();
        final im = frame.image;
        final bd = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
        final w = im.width;
        final h = im.height;
        im.dispose();
        codec.dispose();
        if (bd != null) {
          return (bd.buffer.asUint8List(), w, h);
        }
      } catch (_) {
        // Headless fallback for Dart VM unit tests
        final decoded = img.decodeImage(bytes);
        if (decoded != null) {
          final rgbaImg = decoded.numChannels == 4
              ? decoded
              : decoded.convert(numChannels: 4);
          return (
            rgbaImg.getBytes(order: img.ChannelOrder.rgba),
            rgbaImg.width,
            rgbaImg.height,
          );
        }
      }
    } catch (_) {}
    return null;
  }

  Future<ExportResult> export({
    required PhotoAsset asset,
    required EditConfig config,
    required ExportOptions options,
    required void Function(double progress, String statusStage) onProgress,
    bool saveToGallery = true,
    String saveAlbumName = 'Frem',
    WatermarkExportSpec? watermark,
    SubjectMatte? precomputedSubjectMatte,
  }) async {
    _cancelled = false;
    return BackgroundExport.run(
      () => _render(
        asset: asset,
        config: config,
        options: options,
        onProgress: onProgress,
        saveToGallery: saveToGallery,
        saveAlbumName: saveAlbumName,
        watermark: watermark,
        precomputedSubjectMatte: precomputedSubjectMatte,
      ),
      enabled: saveToGallery,
    );
  }

  Future<ExportResult> _render({
    required PhotoAsset asset,
    required EditConfig config,
    required ExportOptions options,
    required void Function(double, String) onProgress,
    required bool saveToGallery,
    required String saveAlbumName,
    WatermarkExportSpec? watermark,
    SubjectMatte? precomputedSubjectMatte,
  }) async {
    if (_cancelled) throw StateError('Export cancelled');
    onProgress(0.04, 'Memuat berkas resolusi penuh...');

    final rawSourceBytes = asset.isAsset
        ? (await rootBundle.load(asset.filePath)).buffer.asUint8List()
        : await File(asset.filePath).readAsBytes();
    final sourceBytes = DngRawDecoder.extractDisplayableBytes(rawSourceBytes);
    final originalExif = options.includeExif
        ? FremExifReader.extractJpegExifPayload(sourceBytes)
        : null;

    Uint8List? wmRgba;
    var wmW = 0;
    var wmH = 0;
    if (watermark != null && watermark.hasImage) {
      final decodedWm = await _decodeWatermarkRgba(watermark.imagePath!);
      if (decodedWm != null) {
        wmRgba = decodedWm.$1;
        wmW = decodedWm.$2;
        wmH = decodedWm.$3;
      }
    }

    if (_cancelled) throw StateError('Export cancelled');
    onProgress(0.08, 'Mendekode piksel sumber...');

    final cachedMatte = precomputedSubjectMatte ?? FremSubjectMatteCache.get(asset.id);
    final encoded = await _runStreamingIsolate(
      payload: _ExportWorkerPayload(
        bytes: sourceBytes,
        configJson: config.toJson(),
        format: options.format,
        includeExif: options.includeExif,
        colorSpace: options.colorSpace,
        resolution: options.resolution,
        quality: options.compressionQuality,
        keepTransparency: options.keepTransparency,
        watermarkText: (wmRgba == null) ? watermark?.text : null,
        watermarkRgba: wmRgba,
        watermarkWidth: wmW,
        watermarkHeight: wmH,
        watermarkX: watermark?.x ?? 0.82,
        watermarkY: watermark?.y ?? 0.90,
        watermarkScale: watermark?.scale ?? 0.24,
        watermarkOpacity: watermark?.opacity ?? 0.78,
        precomputedMatteBytes: cachedMatte?.data,
        precomputedMatteWidth: cachedMatte?.width ?? 0,
        precomputedMatteHeight: cachedMatte?.height ?? 0,
      ),
      onProgress: onProgress,
    );

    if (_cancelled) throw StateError('Export cancelled');
    onProgress(
      0.88,
      options.colorSpace == ExportColorSpace.displayP3
          ? 'Menyematkan profil warna Display P3 & EXIF...'
          : 'Menyematkan profil warna sRGB & EXIF...',
    );

    final Uint8List finalBytes = switch (options.format) {
      ExportFormat.pngTransparent || ExportFormat.dngRaw =>
        IccExifWriter.injectIntoPng(
          pngBytes: encoded.bytes,
          colorSpace: options.colorSpace,
          exifPayload: originalExif,
        ),
      ExportFormat.webp => encoded.bytes,
      ExportFormat.jpeg => IccExifWriter.injectIntoJpeg(
          jpegBytes: encoded.bytes,
          colorSpace: options.colorSpace,
          exifPayload: originalExif,
        ),
    };

    final baseName = asset.fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
    final ext = extensionForFormat(options.format);
    final uniqueStamp = DateTime.now().millisecondsSinceEpoch % 1000000;
    final fileName = '${baseName}_frem_$uniqueStamp.$ext';

    String outputPath;
    try {
      Directory baseDir;
      try {
        baseDir = await getTemporaryDirectory();
      } catch (_) {
        baseDir = Directory.systemTemp;
      }
      final outDir =
          Directory('${baseDir.path}${Platform.pathSeparator}frem_exports');
      if (!await outDir.exists()) {
        await outDir.create(recursive: true);
      }
      outputPath = '${outDir.path}${Platform.pathSeparator}$fileName';
      await File(outputPath).writeAsBytes(finalBytes, flush: true);

      if (options.format == ExportFormat.dngRaw || asset.isRaw) {
        final xmpPath =
            '${outDir.path}${Platform.pathSeparator}${baseName}_frem_$uniqueStamp.xmp';
        await File(xmpPath).writeAsString(
          DngRawDecoder.buildXmpSidecar(config),
          flush: true,
        );
      }
    } catch (_) {
      outputPath = fileName;
    }

    var savedToDevice = false;
    String? galleryError;
    if (saveToGallery) {
      onProgress(0.94, 'Menyimpan ke Galeri...');
      final outcome = await FremGallerySaver.saveImageBytes(
        bytes: finalBytes,
        fileName: fileName,
        album: saveAlbumName.trim().isEmpty ? 'Frem' : saveAlbumName.trim(),
      );
      savedToDevice = outcome.saved;
      galleryError = outcome.errorMessage;
      if (outcome.localPath != fileName) {
        outputPath = outcome.localPath;
      }
    }

    onProgress(1.0, 'Selesai');
    return ExportResult(
      outputPath: outputPath,
      fileName: '$baseName.${displayExtensionForFormat(options.format)}',
      fileSizeBytes: finalBytes.length,
      width: encoded.width,
      height: encoded.height,
      savedToDeviceGallery: savedToDevice,
      errorMessage: galleryError,
    );
  }

  Future<_ExportWorkerOutput> _runStreamingIsolate({
    required _ExportWorkerPayload payload,
    required void Function(double progress, String stage) onProgress,
  }) async {
    final receivePort = ReceivePort();
    final errorPort = ReceivePort();
    final completer = Completer<_ExportWorkerOutput>();

    final isolate = await Isolate.spawn(
      _exportIsolateEntry,
      _IsolateEnvelope(payload: payload, sendPort: receivePort.sendPort),
      onError: errorPort.sendPort,
      onExit: receivePort.sendPort,
    );
    _activeIsolate = isolate;
    if (_cancelled) isolate.kill(priority: Isolate.immediate);

    final errSub = errorPort.listen((err) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('Export isolate error: $err'));
      }
    });

    final layers = EditConfig.fromJson(payload.configJson).layers;
    final sub = receivePort.listen((msg) async {
      if (msg is _TileRequest) {
        try {
          final tile = await creativeTile(layers, ui.Size(msg.width.toDouble(),msg.height.toDouble()),
            msg.x,msg.y,msg.w,msg.h);
          try {
            final data = await tile.toByteData(format:ui.ImageByteFormat.rawStraightRgba);
            if(data==null) throw StateError('Empty layer tile');
            msg.reply.send(TransferableTypedData.fromList([data.buffer.asUint8List()]));
          } finally {
            tile.dispose();
          }
        } catch(error) {
          msg.reply.send(error.toString());
        }
        return;
      }
      if (msg == null && !completer.isCompleted) {
        completer.completeError(StateError(
          _cancelled ? 'Export cancelled' : 'Export worker stopped',
        ));
      } else if (msg is _WorkerProgressMsg) {
        if (!_cancelled) {
          onProgress(msg.progress, msg.stage);
        }
      } else if (msg is _ExportWorkerOutput) {
        if (!completer.isCompleted) {
          completer.complete(msg);
        }
      }
    });

    try {
      return await completer.future;
    } finally {
      await sub.cancel();
      await errSub.cancel();
      receivePort.close();
      errorPort.close();
      _activeIsolate = null;
    }
  }

  /// Exports multiple photos sequentially (1 at a time) to prevent OOM on entry-level phones.
  Future<List<ExportResult>> batchExport({
    required List<PhotoAsset> assets,
    required EditConfig Function(String photoId) configFor,
    required ExportOptions options,
    required void Function(int currentIndex, int total, double itemProgress)
        onProgress,
    String saveAlbumName = 'Frem',
    WatermarkExportSpec? watermark,
  }) async {
    _cancelled = false;
    return BackgroundExport.run(() async {
      final results = <ExportResult>[];
      for (var i = 0; i < assets.length; i++) {
        if (_cancelled) break;
        final item = assets[i];
        final res = await _render(
          asset: item,
          config: configFor(item.id),
          options: options,
          saveToGallery: true,
          saveAlbumName: saveAlbumName,
          watermark: watermark,
          onProgress: (p, _) => onProgress(i + 1, assets.length, p),
        );
        results.add(res);
      }
      return results;
    }, enabled: assets.isNotEmpty);
  }

  Future<bool> shareFile(String path, {String? text}) async {
    try {
      final file = File(path);
      if (!await file.exists()) return false;
      await Share.shareXFiles([XFile(path)], text: text ?? 'Edited with Frem');
      return true;
    } catch (_) {
      return false;
    }
  }
}

class _IsolateEnvelope {
  const _IsolateEnvelope({required this.payload, required this.sendPort});
  final _ExportWorkerPayload payload;
  final SendPort sendPort;
}

class _WorkerProgressMsg {
  const _WorkerProgressMsg(this.progress, this.stage);
  final double progress;
  final String stage;
}

class _ExportWorkerPayload {
  const _ExportWorkerPayload({
    required this.bytes,
    required this.configJson,
    required this.includeExif,
    required this.colorSpace,
    required this.format,
    required this.resolution,
    required this.quality,
    required this.keepTransparency,
    this.watermarkText,
    this.watermarkRgba,
    this.watermarkWidth = 0,
    this.watermarkHeight = 0,
    this.watermarkX = 0.82,
    this.watermarkY = 0.90,
    this.watermarkScale = 0.24,
    this.watermarkOpacity = 0.78,
    this.precomputedMatteBytes,
    this.precomputedMatteWidth = 0,
    this.precomputedMatteHeight = 0,
  });

  final Uint8List bytes;
  final Map<String, dynamic> configJson;
  final bool includeExif;
  final ExportColorSpace colorSpace;
  final ExportFormat format;
  final ExportResolution resolution;
  final int quality;
  final bool keepTransparency;
  final String? watermarkText;
  final Uint8List? watermarkRgba;
  final int watermarkWidth;
  final int watermarkHeight;
  final double watermarkX;
  final double watermarkY;
  final double watermarkScale;
  final double watermarkOpacity;
  final Uint8List? precomputedMatteBytes;
  final int precomputedMatteWidth;
  final int precomputedMatteHeight;
}

class _ExportWorkerOutput {
  const _ExportWorkerOutput({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}

class _TileRequest {
  const _TileRequest(this.reply,this.width,this.height,this.x,this.y,this.w,this.h);
  final SendPort reply;
  final int width,height,x,y,w,h;
}

Future<void> _compositeLayers(img.Image frame,SendPort port) async {
  const edge=1024;
  for(int y=0;y<frame.height;y+=edge){
    for(int x=0;x<frame.width;x+=edge){
      final w=math.min(edge,frame.width-x), h=math.min(edge,frame.height-y);
      final reply=ReceivePort();
      port.send(_TileRequest(reply.sendPort,frame.width,frame.height,x,y,w,h));
      final data=await reply.first;
      if(data is! TransferableTypedData) throw StateError('Layer render failed: $data');
      final rgba=data.materialize().asUint8List();
      for(int i=0;i<rgba.length;i+=4){
        if(rgba[i+3]==0) continue;
        final pixel=i~/4;
        final dst=frame.getPixel(x+pixel%w,y+pixel~/w);
        final srcA=rgba[i+3]/255;
        final remain=(1-srcA)*dst.aNormalized;
        final alpha=srcA+remain;
        dst.rNormalized=(rgba[i]/255*srcA+dst.rNormalized*remain)/alpha;
        dst.gNormalized=(rgba[i+1]/255*srcA+dst.gNormalized*remain)/alpha;
        dst.bNormalized=(rgba[i+2]/255*srcA+dst.bNormalized*remain)/alpha;
        if(frame.numChannels>=4) dst.aNormalized=alpha;
      }
    }
  }
}

Future<void> _exportIsolateEntry(_IsolateEnvelope env) async {
  final out = await _runExportWorker(env.payload, env.sendPort);
  env.sendPort.send(out);
}

Future<_ExportWorkerOutput> _runExportWorker(
  _ExportWorkerPayload payload,
  SendPort sendPort,
) async {
  final decoded = img.decodeImage(payload.bytes);
  if (decoded == null) {
    throw const FormatException('Unsupported or corrupt image');
  }

  sendPort.send(const _WorkerProgressMsg(0.14, 'Menyesuaikan crop & geometri...'));
  final config = EditConfig.fromJson(payload.configJson);

  // 1. Resolution cap
  final maxEdge = switch (payload.resolution) {
    ExportResolution.original => 0,
    ExportResolution.uhd4k => 3840,
    ExportResolution.qhd2k => 2560,
    ExportResolution.web => 1600,
  };

  img.Image working = decoded;
  if (maxEdge > 0 && (working.width > maxEdge || working.height > maxEdge)) {
    working = working.width >= working.height
        ? img.copyResize(working,
            width: maxEdge, interpolation: img.Interpolation.linear)
        : img.copyResize(working,
            height: maxEdge, interpolation: img.Interpolation.linear);
  }

  // 2. Crop, Quarter-turn Rotate, Flip
  final crop = config.crop;
  if (crop.quarterTurns % 4 != 0) {
    working = img.copyRotate(working, angle: (crop.quarterTurns % 4) * 90.0);
  }
  if (crop.flipHorizontal) {
    working = img.flipHorizontal(working);
  }
  if (crop.flipVertical) {
    working = img.flipVertical(working);
  }
  if (crop.isCropped) {
    final cx = (crop.left * working.width).round().clamp(0, working.width - 2);
    final cy = (crop.top * working.height).round().clamp(0, working.height - 2);
    final cw = (crop.widthFraction * working.width)
        .round()
        .clamp(2, working.width - cx);
    final ch = (crop.heightFraction * working.height)
        .round()
        .clamp(2, working.height - cy);
    working = img.copyCrop(working, x: cx, y: cy, width: cw, height: ch);
  }

  // 3. Aspect-Preserving Horizon rotation, Perspective & Phase 2 Lens Optics
  final double horizonRad = config.lens.horizonDegrees * math.pi / 180.0;
  final double distortionK1 = config.lens.lensDistortionEnabled
      ? (config.lens.distortionStrength / 100.0).clamp(-0.5, 0.5)
      : 0.0;
  final double caShift = config.lens.chromaticAberrationFix ? 0.0055 : 0.0;
  final double vigGain =
      (config.lens.vignetteCorrection / 100.0).clamp(-1.0, 1.0);
  final double perspV =
      (config.lens.verticalPerspective / 125.0).clamp(-0.4, 0.4);
  final double perspH =
      (config.lens.horizontalPerspective / 125.0).clamp(-0.4, 0.4);
  if (horizonRad.abs() > 0.0005 ||
      distortionK1.abs() > 0.001 ||
      caShift > 0.0001 ||
      vigGain.abs() > 0.001 ||
      perspV.abs() > 0.001 ||
      perspH.abs() > 0.001) {
    sendPort.send(const _WorkerProgressMsg(0.20, 'Menerapkan rotasi, optika & perspektif...'));
    working = _applyOpticsInWorker(
      working,
      horizonRad,
      distortionK1,
      caShift,
      vigGain,
      perspV,
      perspH,
    );
  }

  if (payload.format == ExportFormat.pngTransparent &&
      working.numChannels < 4) {
    working = working.convert(numChannels: 4);
  }

  final bgMode = config.backgroundRemoval.mode;
  final bgArgb = config.backgroundRemoval.resolvedBgColorValue;
  final bgR = ((bgArgb >> 16) & 0xFF) / 255.0;
  final bgG = ((bgArgb >> 8) & 0xFF) / 255.0;
  final bgB = (bgArgb & 0xFF) / 255.0;
  final retouch = config.retouch;

  SubjectMatte? subjectMatte;
  img.Image? blurredCopy;
  final needsBokeh = config.lensBlur.isActive;
  if (bgMode != BackgroundReplacementMode.none || needsBokeh) {
    sendPort.send(const _WorkerProgressMsg(0.26, 'Memproses segmentasi subjek HD...'));
    final SubjectMatte baseMatte;
    if (payload.precomputedMatteBytes != null &&
        payload.precomputedMatteWidth > 16 &&
        payload.precomputedMatteHeight > 16) {
      baseMatte = SubjectMatte(
        width: payload.precomputedMatteWidth,
        height: payload.precomputedMatteHeight,
        data: payload.precomputedMatteBytes!,
      );
    } else {
      final (mw, mh) = SubjectMaskEngine.computeMatteDimensions(
        working.width,
        working.height,
        maxEdge: SubjectMaskEngine.maxMaskEdge,
      );
      final small = img.copyResize(
        working,
        width: mw,
        height: mh,
        interpolation: img.Interpolation.linear,
      );
      final rgbaMask = Uint8List(mw * mh * 4);
      var k = 0;
      for (var y = 0; y < mh; y++) {
        for (var x = 0; x < mw; x++) {
          final px = small.getPixel(x, y);
          rgbaMask[k++] = px.r.toInt();
          rgbaMask[k++] = px.g.toInt();
          rgbaMask[k++] = px.b.toInt();
          rgbaMask[k++] = 255;
        }
      }
      baseMatte = SubjectMaskEngine.computeBaseMatteWithSize(rgbaMask, mw, mh);
    }
    subjectMatte = SubjectMaskEngine.applyBrushStrokesToMatte(
      baseMatte,
      config.backgroundRemoval.brushStrokes,
    );

    if (bgMode == BackgroundReplacementMode.blur || needsBokeh) {
      final blurRadius = needsBokeh
          ? (2 + (config.lensBlur.amount / 100.0) * 6).round().clamp(2, 8)
          : 5;
      final down = img.copyResize(
        working,
        width: math.max(120, working.width ~/ 5),
        interpolation: img.Interpolation.linear,
      );
      final soft = img.gaussianBlur(down, radius: blurRadius);
      blurredCopy = img.copyResize(
        soft,
        width: working.width,
        height: working.height,
        interpolation: img.Interpolation.linear,
      );
    }
  }

  final expMul = math.pow(2.0, config.light.exposureEv).toDouble();
  final tempNorm =
      ((config.color.temperatureK - 5400) / 3600.0).clamp(-1.0, 1.0);
  final tintNorm = (config.color.tint / 100.0).clamp(-1.0, 1.0);
  final contrastFactor = 1.0 + (config.light.contrast / 100.0) * 0.65;
  final shadows = config.light.shadows / 100.0;
  final highlights = config.light.highlights / 100.0;
  final sat = config.color.saturation / 100.0;
  final vib = config.color.vibrance / 100.0;

  final masterLut = ToneCurveLut.buildLut256(config.light.curvePoints);
  final redBias = ToneCurveLut.sampleChannelBias4(config.light.redCurvePoints);
  final greenBias =
      ToneCurveLut.sampleChannelBias4(config.light.greenCurvePoints);
  final blueBias =
      ToneCurveLut.sampleChannelBias4(config.light.blueCurvePoints);

  final hasHslEdits = config.color.hsl.values.any(
    (c) => c.hue != 0 || c.saturation != 0 || c.luminance != 0,
  );
  final hslVecs = HslColorBand.values.map((b) {
    final c = config.color.channelFor(b);
    return (c.hue / 100.0, c.saturation / 100.0, c.luminance / 100.0);
  }).toList(growable: false);

  final presetIdx = config.preset.resolvedShaderIndex;
  final presetInt = config.preset.intensity.clamp(0.0, 1.0);
  final bgFeatherHalf = 0.055 + config.backgroundRemoval.edgeSmoothness * 0.11;
  final bgCenter = config.backgroundRemoval.edgeRefineEnabled ? 0.54 : 0.49;

  final fx = config.effects;
  final det = config.detail;
  final fxTexture = (fx.texture / 100.0).clamp(-1.0, 1.0);
  final fxClarity = (fx.clarity / 100.0).clamp(-1.0, 1.0);
  final fxDehaze = (fx.dehaze / 100.0).clamp(-1.0, 1.0);
  final fxVignette = (fx.vignette / 100.0).clamp(-1.0, 1.0);
  final fxGrain = (fx.grain / 100.0).clamp(0.0, 1.0);
  final fxGlow = (fx.glow / 100.0).clamp(0.0, 1.0);
  final detSharpen = (det.sharpen / 100.0).clamp(0.0, 1.0);
  final detNr = (det.noiseReduction / 100.0).clamp(0.0, 1.0);
  final detColorNr = (det.colorNoiseReduction / 100.0).clamp(0.0, 1.0);

  final cg = config.colorGrading;
  final cgActive = cg.isActive;
  final cgBal = (cg.balance / 100.0).clamp(-1.0, 1.0);
  final (rgb: cgShRgb, saturation: cgShSat) = gradingTint(
    cg.shadowHue, cg.shadowSat, active: cgActive,
  );
  final (rgb: cgMidRgb, saturation: cgMidSat) = gradingTint(
    cg.midtoneHue, cg.midtoneSat, active: cgActive,
  );
  final (rgb: cgHiRgb, saturation: cgHiSat) = gradingTint(
    cg.highlightHue, cg.highlightSat, active: cgActive,
  );
  final lensBlurAmt = (config.lensBlur.amount / 100.0).clamp(0.0, 1.0);
  final lensBlurInvert = config.lensBlur.invertFocus;

  img.Image? skinBlurCopy;
  if (retouch.skinSmooth > 0.01) {
    final down = img.copyResize(
      working,
      width: math.max(180, working.width ~/ 3),
      interpolation: img.Interpolation.linear,
    );
    skinBlurCopy = img.copyResize(
      img.gaussianBlur(down, radius: 2),
      width: working.width,
      height: working.height,
      interpolation: img.Interpolation.linear,
    );
  }

  // Optional fast blurred copies for Pro Effects (Clarity, Glow) & Detail (Texture/Sharpen/NR)
  DetailBlur? fineBlurCopy;
  if (fxTexture.abs() > 0.004 ||
      detSharpen > 0.004 ||
      detNr > 0.004 ||
      detColorNr > 0.004) {
    fineBlurCopy = DetailBlur(working);
  }

  img.Image? wideBlurCopy;
  if (fxClarity.abs() > 0.004 || fxGlow > 0.004) {
    final down = img.copyResize(
      working,
      width: math.max(160, working.width ~/ 4),
      interpolation: img.Interpolation.linear,
    );
    wideBlurCopy = img.copyResize(
      img.gaussianBlur(down, radius: 3),
      width: working.width,
      height: working.height,
      interpolation: img.Interpolation.linear,
    );
  }

  final w = working.width;
  final h = working.height;
  final reportInterval = math.max(1, h ~/ 28); // ~28 smooth real-time updates across scanlines

  // Keep the original effect order for edits the native pass cannot express.
  final compatible = bgMode == BackgroundReplacementMode.none &&
      !needsBokeh && !retouch.isActive && !fx.isActive && !det.isActive &&
      !hasHslEdits && !cgActive && !config.masks.any((m) => m.enabled) &&
      (presetIdx <= 1 || presetInt == 0);
  final nativeRendered = compatible &&
      (NativeColorExport.instance?.apply(
        working,
        [
          expMul * (1.0 + tempNorm * 0.18),
          expMul * (1.0 - tintNorm * 0.10),
          expMul * (1.0 - tempNorm * 0.18),
          shadows, highlights, contrastFactor, sat, vib,
          ...redBias, ...greenBias, ...blueBias,
          ...masterLut.map((v) => v.toDouble()),
          presetIdx == 1 ? presetInt : 0.0,
        ],
        (fraction) => sendPort.send(_WorkerProgressMsg(
          0.28 + fraction * 0.48, 'Merender cahaya dan warna...',
        )),
      ) ?? false);

  for (var y = 0; !nativeRendered && y < h; y++) {
    fineBlurCopy?.beginRow(y);
    if (y % reportInterval == 0) {
      final frac = y / math.max(1, h);
      final p = 0.28 + frac * 0.48; // 28% -> 76% real-time scanline render
      sendPort.send(
        _WorkerProgressMsg(
          p,
          frac < 0.5
              ? 'Merender kurva cahaya & HSL...'
              : 'Menerapkan preset & detail akhir...',
        ),
      );
    }

    final vNorm = y / math.max(1, h - 1);
    for (var x = 0; x < w; x++) {
      final p = working.getPixel(x, y);
      final uNorm = x / math.max(1, w - 1);
      var r = p.rNormalized.toDouble();
      var g = p.gNormalized.toDouble();
      var b = p.bNormalized.toDouble();
      var a = p.aNormalized.toDouble();

      // Pre-grade crisp subject mask & inward foreground color decontamination
      // (matches live GLSL shader pixel-for-pixel with zero tone seam or halo!)
      double preSubjectMask = 1.0;
      if (subjectMatte != null && bgMode != BackgroundReplacementMode.none) {
        final rawMask = subjectMatte.sampleSmooth(uNorm, vNorm);
        final lo = bgCenter - bgFeatherHalf;
        final hi = bgCenter + bgFeatherHalf;
        final t = ((rawMask - lo) / math.max(0.001, hi - lo)).clamp(0.0, 1.0);
        preSubjectMask = t * t * (3.0 - 2.0 * t);

        if (preSubjectMask > 0.005 && preSubjectMask < 0.992) {
          final step1X = math.max(2, (w * 0.0025).round());
          final step1Y = math.max(2, (h * 0.0025).round());
          final step2X = math.max(4, (w * 0.0055).round());
          final step2Y = math.max(4, (h * 0.0055).round());
          double fR = 0, fG = 0, fB = 0, fW = 0;
          for (final off in [
            (step1X, 0, 1.6), (-step1X, 0, 1.6),
            (0, step1Y, 1.6), (0, -step1Y, 1.6),
            (step2X, (step2Y * 0.7).round(), 1.0),
            (-step2X, -(step2Y * 0.7).round(), 1.0),
            ((step2X * 0.7).round(), -step2Y, 1.0),
            (-(step2X * 0.7).round(), step2Y, 1.0),
          ]) {
            final nx = (x + off.$1).clamp(0, w - 1);
            final ny = (y + off.$2).clamp(0, h - 1);
            final nm = subjectMatte.sampleSmooth(
              nx / math.max(1, w - 1),
              ny / math.max(1, h - 1),
            );
            if (nm > 0.76) {
              final nt = ((nm - 0.76) / 0.21).clamp(0.0, 1.0);
              final wt = nt * nt * (3.0 - 2.0 * nt) * off.$3;
              final np = working.getPixel(nx, ny);
              fR += np.rNormalized * wt;
              fG += np.gNormalized * wt;
              fB += np.bNormalized * wt;
              fW += wt;
            }
          }
          if (fW > 0.04) {
            final refineBoost =
                config.backgroundRemoval.edgeRefineEnabled ? 0.08 : 0.0;
            final despill =
                ((1.0 - preSubjectMask) * 0.92 + refineBoost).clamp(0.0, 0.95);
            r = r + ((fR / fW) - r) * despill;
            g = g + ((fG / fW) - g) * despill;
            b = b + ((fB / fW) - b) * despill;
          }
        }
      }

      if (retouch.isActive) {
        final cb = -0.168736 * r - 0.331264 * g + 0.5 * b + 0.5;
        final cr = 0.5 * r - 0.418688 * g - 0.081312 * b + 0.5;
        final cbW = ((cb - 0.26) / 0.10).clamp(0.0, 1.0) *
            (1.0 - ((cb - 0.47) / 0.07).clamp(0.0, 1.0));
        final crW = ((cr - 0.51) / 0.05).clamp(0.0, 1.0) *
            (1.0 - ((cr - 0.69) / 0.07).clamp(0.0, 1.0));
        final skinW = (cbW * crW).clamp(0.0, 1.0);
        if (skinW > 0.01) {
          if (skinBlurCopy != null && retouch.skinSmooth > 0.01) {
            final sp = skinBlurCopy.getPixel(x, y);
            final sr = sp.rNormalized.toDouble();
            final sg = sp.gNormalized.toDouble();
            final sb = sp.bNormalized.toDouble();
            final diff2 = (sr - r) * (sr - r) +
                (sg - g) * (sg - g) +
                (sb - b) * (sb - b);
            final edgePres = math.exp(-diff2 * 24.0);
            final mixAmt = skinW * retouch.skinSmooth * 0.80 * edgePres;
            r = r + (sr - r) * mixAmt;
            g = g + (sg - g) * mixAmt;
            b = b + (sb - b) * mixAmt;
          }
          r += r * (retouch.faceBrighten * 0.22 * skinW);
          g += g * (retouch.faceBrighten * 0.22 * skinW);
          b += b * (retouch.faceBrighten * 0.22 * skinW);
          final sLum = (0.2126 * r + 0.7152 * g + 0.0722 * b).clamp(0.0, 1.0);
          final darkLift = math.pow(1.0 - sLum, 1.8).toDouble() *
              skinW *
              0.16 *
              retouch.softenShadows;
          r = (r + darkLift + 0.06 * retouch.warmGlow * skinW).clamp(0.0, 1.0);
          g = (g + darkLift + 0.02 * retouch.warmGlow * skinW).clamp(0.0, 1.0);
          b = (b + darkLift).clamp(0.0, 1.0);
        }
      }

      if (fineBlurCopy != null) {
        final fp = fineBlurCopy.getPixel(x, y);
        final fr = fp.rNormalized.toDouble();
        final fg = fp.gNormalized.toDouble();
        final fb = fp.bNormalized.toDouble();

        if (detColorNr > 0.004) {
          final yC = 0.2126 * r + 0.7152 * g + 0.0722 * b;
          final yA = 0.2126 * fr + 0.7152 * fg + 0.0722 * fb;
          final mixC = detColorNr * 0.92;
          r = (yC + (r - yC) * (1.0 - mixC) + (fr - yA) * mixC).clamp(0.0, 1.0);
          g = (yC + (g - yC) * (1.0 - mixC) + (fg - yA) * mixC).clamp(0.0, 1.0);
          b = (yC + (b - yC) * (1.0 - mixC) + (fb - yA) * mixC).clamp(0.0, 1.0);
        }
        if (detNr > 0.004) {
          final diff2 =
              (fr - r) * (fr - r) + (fg - g) * (fg - g) + (fb - b) * (fb - b);
          final sigma = 0.05 + 0.17 * detNr;
          final wEdge = math.exp(-diff2 / (2.0 * sigma * sigma + 0.0005));
          final amt = detNr * 0.85 * wEdge;
          r = (r + (fr - r) * amt).clamp(0.0, 1.0);
          g = (g + (fg - g) * amt).clamp(0.0, 1.0);
          b = (b + (fb - b) * amt).clamp(0.0, 1.0);
        }
        if (fxTexture.abs() > 0.004) {
          final tLum = (0.2126 * r + 0.7152 * g + 0.0722 * b).clamp(0.0, 1.0);
          final midProt = 0.35 + 0.65 * (4.0 * tLum * (1.0 - tLum));
          final gain = fxTexture * 1.15 * midProt;
          r = (r + (r - fr) * gain).clamp(0.0, 1.0);
          g = (g + (g - fg) * gain).clamp(0.0, 1.0);
          b = (b + (b - fb) * gain).clamp(0.0, 1.0);
        }
        if (detSharpen > 0.004) {
          final dr = r - fr;
          final dg = g - fg;
          final db = b - fb;
          final edgeMag = math.sqrt(dr * dr + dg * dg + db * db);
          final em = ((edgeMag - 0.012) / 0.043).clamp(0.0, 1.0);
          final gain = detSharpen * 1.90 * em;
          r = (r + dr * gain).clamp(0.0, 1.0);
          g = (g + dg * gain).clamp(0.0, 1.0);
          b = (b + db * gain).clamp(0.0, 1.0);
        }
      }

      var bloomR = 0.0;
      var bloomG = 0.0;
      var bloomB = 0.0;
      if (wideBlurCopy != null) {
        final wp = wideBlurCopy.getPixel(x, y);
        final wr = wp.rNormalized.toDouble();
        final wg = wp.gNormalized.toDouble();
        final wb = wp.bNormalized.toDouble();
        if (fxClarity.abs() > 0.004) {
          final cL = (0.2126 * r + 0.7152 * g + 0.0722 * b).clamp(0.0, 1.0);
          final midBell = 4.0 * cL * (1.0 - cL);
          final gain = fxClarity * 0.90 * midBell;
          r = (r + (r - wr) * gain).clamp(0.0, 1.0);
          g = (g + (g - wg) * gain).clamp(0.0, 1.0);
          b = (b + (b - wb) * gain).clamp(0.0, 1.0);
        }
        if (fxGlow > 0.004) {
          bloomR = (math.max(0.0, wr - 0.52) * 2.15 * 1.04 * fxGlow * 0.92)
              .clamp(0.0, 0.85);
          bloomG = (math.max(0.0, wg - 0.52) * 2.15 * 1.01 * fxGlow * 0.92)
              .clamp(0.0, 0.85);
          bloomB = (math.max(0.0, wb - 0.52) * 2.15 * 0.96 * fxGlow * 0.92)
              .clamp(0.0, 0.85);
        }
      }

      r *= expMul * (1.0 + tempNorm * 0.18);
      g *= expMul * (1.0 - tintNorm * 0.10);
      b *= expMul * (1.0 - tempNorm * 0.18);

      final cLum = (0.2126 * r + 0.7152 * g + 0.0722 * b).clamp(0.0, 1.0);
      final shW = (1.0 - cLum) * (1.0 - cLum);
      final hiW = cLum * cLum;
      r += r * (shadows * 0.55 * shW) + (1.0 - r) * (highlights * 0.40 * hiW);
      g += g * (shadows * 0.55 * shW) + (1.0 - g) * (highlights * 0.40 * hiW);
      b += b * (shadows * 0.55 * shW) + (1.0 - b) * (highlights * 0.40 * hiW);

      r = ((r - 0.5) * contrastFactor + 0.5).clamp(0.0, 1.0);
      g = ((g - 0.5) * contrastFactor + 0.5).clamp(0.0, 1.0);
      b = ((b - 0.5) * contrastFactor + 0.5).clamp(0.0, 1.0);

      if (fxDehaze.abs() > 0.004) {
        if (fxDehaze > 0.0) {
          final amt = fxDehaze * 0.55;
          final minCh = math.min(r, math.min(g, b));
          final denom = math.max(0.45, 1.0 - amt * 0.34);
          r = ((r - amt * 0.24 * minCh) / denom).clamp(0.0, 1.0);
          g = ((g - amt * 0.24 * minCh) / denom).clamp(0.0, 1.0);
          b = ((b - amt * 0.24 * minCh) / denom).clamp(0.0, 1.0);
          final lD = 0.2126 * r + 0.7152 * g + 0.0722 * b;
          final satBoost = 1.0 + fxDehaze * 0.25;
          r = (lD + (r - lD) * satBoost).clamp(0.0, 1.0);
          g = (lD + (g - lD) * satBoost).clamp(0.0, 1.0);
          b = (lD + (b - lD) * satBoost).clamp(0.0, 1.0);
        } else {
          final fog = -fxDehaze * 0.48;
          final fL = 0.2126 * r + 0.7152 * g + 0.0722 * b;
          final blend = (fog * (0.45 + 0.55 * (1.0 - fL))).clamp(0.0, 1.0);
          r = r + (0.84 - r) * blend;
          g = g + (0.87 - g) * blend;
          b = b + (0.91 - b) * blend;
        }
      }

      r = (masterLut[(r * 255).round()] / 255.0 + _sampleBias(r, redBias))
          .clamp(0.0, 1.0);
      g = (masterLut[(g * 255).round()] / 255.0 + _sampleBias(g, greenBias))
          .clamp(0.0, 1.0);
      b = (masterLut[(b * 255).round()] / 255.0 + _sampleBias(b, blueBias))
          .clamp(0.0, 1.0);

      if (hasHslEdits) {
        final hslOut = _applyHslBands(r, g, b, hslVecs);
        r = hslOut.$1;
        g = hslOut.$2;
        b = hslOut.$3;
      }

      final lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
      final maxC = math.max(r, math.max(g, b));
      final minC = math.min(r, math.min(g, b));
      final satFactor = math.max(0.0, 1.0 + sat + vib * (1.0 - (maxC - minC)));
      r = (lum + (r - lum) * satFactor).clamp(0.0, 1.0);
      g = (lum + (g - lum) * satFactor).clamp(0.0, 1.0);
      b = (lum + (b - lum) * satFactor).clamp(0.0, 1.0);

      if (cgActive) {
        final gL = (0.2126 * r + 0.7152 * g + 0.0722 * b + cgBal * 0.22)
            .clamp(0.0, 1.0);
        final wSh = (1.0 - gL) * (1.0 - gL);
        final wHi = gL * gL;
        final wMid = (4.0 * gL * (1.0 - gL)).clamp(0.0, 1.0);
        r = (r +
                (cgShRgb.$1 - 0.5) * (cgShSat * 0.55 * wSh) +
                (cgMidRgb.$1 - 0.5) * (cgMidSat * 0.42 * wMid) +
                (cgHiRgb.$1 - 0.5) * (cgHiSat * 0.50 * wHi))
            .clamp(0.0, 1.0);
        g = (g +
                (cgShRgb.$2 - 0.5) * (cgShSat * 0.55 * wSh) +
                (cgMidRgb.$2 - 0.5) * (cgMidSat * 0.42 * wMid) +
                (cgHiRgb.$2 - 0.5) * (cgHiSat * 0.50 * wHi))
            .clamp(0.0, 1.0);
        b = (b +
                (cgShRgb.$3 - 0.5) * (cgShSat * 0.55 * wSh) +
                (cgMidRgb.$3 - 0.5) * (cgMidSat * 0.42 * wMid) +
                (cgHiRgb.$3 - 0.5) * (cgHiSat * 0.50 * wHi))
            .clamp(0.0, 1.0);
      }

      for (final m in config.masks) {
        if (!m.enabled) continue;
        if (m.type == MaskLayerType.skyAi) {
          final skyY = ((0.55 - vNorm) / 0.43).clamp(0.0, 1.0);
          final skyL = ((lum - 0.28) / 0.44).clamp(0.0, 1.0);
          final mul = math.pow(2.0, m.localExposureEv * skyY * skyL).toDouble();
          r = (r * mul).clamp(0.0, 1.0);
          g = (g * mul).clamp(0.0, 1.0);
          b = (b * mul).clamp(0.0, 1.0);
        } else if (m.type == MaskLayerType.linearGradient) {
          final bm = ((vNorm - 0.45) / 0.50).clamp(0.0, 1.0);
          final cf = 1.0 + (m.localContrast / 100.0) * 0.65 * bm;
          r = ((r - 0.5) * cf + 0.5).clamp(0.0, 1.0);
          g = ((g - 0.5) * cf + 0.5).clamp(0.0, 1.0);
          b = ((b - 0.5) * cf + 0.5).clamp(0.0, 1.0);
        } else if (m.type == MaskLayerType.radialGradient) {
          final rdx = (uNorm - 0.5) * 1.15;
          final rdy = vNorm - 0.5;
          final dist = math.sqrt(rdx * rdx + rdy * rdy);
          final radMask = 1.0 - ((dist - 0.18) / 0.44).clamp(0.0, 1.0);
          final mul = math.pow(2.0, m.localExposureEv * radMask).toDouble();
          r = (r * mul).clamp(0.0, 1.0);
          g = (g * mul).clamp(0.0, 1.0);
          b = (b * mul).clamp(0.0, 1.0);
        }
      }

      if (presetIdx > 0 && presetInt > 0.0) {
        final (pr, pg, pb) = _applyPresetInWorker(r, g, b, presetIdx);
        r = (r + (pr.clamp(0.0, 1.0) - r) * presetInt).clamp(0.0, 1.0);
        g = (g + (pg.clamp(0.0, 1.0) - g) * presetInt).clamp(0.0, 1.0);
        b = (b + (pb.clamp(0.0, 1.0) - b) * presetInt).clamp(0.0, 1.0);
      }

      if (needsBokeh && subjectMatte != null && blurredCopy != null) {
        final rawF = subjectMatte.sampleSmooth(uNorm, vNorm);
        final ft = ((rawF - 0.32) / 0.36).clamp(0.0, 1.0);
        final focusM = ft * ft * (3.0 - 2.0 * ft);
        final blurW = (lensBlurInvert ? focusM : (1.0 - focusM)) *
            (lensBlurAmt * 1.15).clamp(0.0, 1.0);
        if (blurW > 0.01) {
          final bp = blurredCopy.getPixel(x, y);
          final br = (bp.rNormalized * expMul).clamp(0.0, 1.0);
          final bgC = (bp.gNormalized * expMul).clamp(0.0, 1.0);
          final bb = (bp.bNormalized * expMul).clamp(0.0, 1.0);
          r = r * (1.0 - blurW) + br * blurW;
          g = g * (1.0 - blurW) + bgC * blurW;
          b = b * (1.0 - blurW) + bb * blurW;
        }
      }

      if (fxGlow > 0.004) {
        r = (1.0 - (1.0 - r) * (1.0 - bloomR)).clamp(0.0, 1.0);
        g = (1.0 - (1.0 - g) * (1.0 - bloomG)).clamp(0.0, 1.0);
        b = (1.0 - (1.0 - b) * (1.0 - bloomB)).clamp(0.0, 1.0);
      }

      if (fxVignette.abs() > 0.004) {
        final vdx = (uNorm - 0.5) * 1.15;
        final vdy = vNorm - 0.5;
        final vDist = math.sqrt(vdx * vdx + vdy * vdy);
        final vt = ((vDist - 0.20) / 0.62).clamp(0.0, 1.0);
        final vr = vt * vt * (3.0 - 2.0 * vt);
        if (fxVignette < 0.0) {
          final dark = math.max(0.08, 1.0 + fxVignette * 0.92);
          final mul = 1.0 + (dark - 1.0) * vr;
          r = (r * mul).clamp(0.0, 1.0);
          g = (g * mul).clamp(0.0, 1.0);
          b = (b * mul).clamp(0.0, 1.0);
        } else {
          final mixW = (vr * fxVignette * 0.70).clamp(0.0, 1.0);
          r = r + (1.0 - r) * mixW;
          g = g + (1.0 - g) * mixW;
          b = b + (1.0 - b) * mixW;
        }
      }

      if (fxGrain > 0.004) {
        final s1 = math.sin(x * 12.9898 + y * 78.233) * 43758.5453;
        final s2 = math.sin((x + 19.31) * 39.346 + (y + 7.17) * 11.135) * 24634.6345;
        final h1 = s1 - s1.floorToDouble();
        final h2 = s2 - s2.floorToDouble();
        final n = (h1 + h2) - 1.0;
        final gLum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        final midW = 0.25 + 0.75 * (1.0 - (gLum * 2.0 - 1.0).abs());
        final delta = n * fxGrain * 0.16 * midW;
        r = (r + delta).clamp(0.0, 1.0);
        g = (g + delta).clamp(0.0, 1.0);
        b = (b + delta).clamp(0.0, 1.0);
      }

      if (subjectMatte != null && bgMode != BackgroundReplacementMode.none) {
        final mask = preSubjectMask;

        if (bgMode == BackgroundReplacementMode.transparent &&
            payload.keepTransparency) {
          a = mask;
        } else if (bgMode == BackgroundReplacementMode.color ||
            bgMode == BackgroundReplacementMode.black ||
            bgMode == BackgroundReplacementMode.white) {
          r = bgR * (1.0 - mask) + r * mask;
          g = bgG * (1.0 - mask) + g * mask;
          b = bgB * (1.0 - mask) + b * mask;
        } else if (bgMode == BackgroundReplacementMode.blur &&
            blurredCopy != null) {
          final bp = blurredCopy.getPixel(x, y);
          r = bp.rNormalized * (1.0 - mask) + r * mask;
          g = bp.gNormalized * (1.0 - mask) + g * mask;
          b = bp.bNormalized * (1.0 - mask) + b * mask;
        }
      }

      p.rNormalized = r;
      p.gNormalized = g;
      p.bNormalized = b;
      if (working.numChannels >= 4) {
        p.aNormalized = a;
      }
    }
  }

  if (config.layers.isNotEmpty) await _compositeLayers(working, sendPort);

  if (payload.watermarkRgba != null &&
      payload.watermarkWidth > 0 &&
      payload.watermarkHeight > 0) {
    _drawImageWatermarkInWorker(
      working,
      rgba: payload.watermarkRgba!,
      srcW: payload.watermarkWidth,
      srcH: payload.watermarkHeight,
      normX: payload.watermarkX,
      normY: payload.watermarkY,
      scale: payload.watermarkScale,
      opacity: payload.watermarkOpacity,
    );
  } else if (payload.watermarkText != null &&
      payload.watermarkText!.trim().isNotEmpty) {
    _drawTextWatermarkInWorker(
      working,
      text: payload.watermarkText!.trim(),
      normX: payload.watermarkX,
      normY: payload.watermarkY,
      scale: payload.watermarkScale,
      opacity: payload.watermarkOpacity,
    );
  }

  sendPort.send(const _WorkerProgressMsg(0.80, 'Mengompresi berkas output...'));
  // JPEG and PNG are tagged once in the caller. WebP carries its own chunks.
  final webp = payload.format == ExportFormat.webp;
  working.exif = webp && payload.includeExif ? decoded.exif.clone() : img.ExifData();
  working.iccProfile = webp
      ? img.IccProfile(payload.colorSpace.name, img.IccProfileCompression.none,
          IccExifWriter.buildIccProfile(payload.colorSpace))
      : null;
  final Uint8List outBytes = switch (payload.format) {
    ExportFormat.pngTransparent || ExportFormat.dngRaw =>
      img.encodePng(working, level: 4),
    ExportFormat.jpeg => img.encodeJpg(working, quality: payload.quality),
    ExportFormat.webp => img.encodeWebP(working, lossless: false, quality: payload.quality),
  };

  sendPort.send(const _WorkerProgressMsg(0.86, 'Menyiapkan metadata & profil warna...'));
  return _ExportWorkerOutput(
    bytes: outBytes,
    width: working.width,
    height: working.height,
  );
}

void _drawImageWatermarkInWorker(
  img.Image target, {
  required Uint8List rgba,
  required int srcW,
  required int srcH,
  required double normX,
  required double normY,
  required double scale,
  required double opacity,
}) {
  final wmImg = img.Image.fromBytes(
    width: srcW,
    height: srcH,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  final desiredW =
      (target.width * scale.clamp(0.08, 0.70)).round().clamp(16, target.width);
  final desiredH = (desiredW * srcH / math.max(1, srcW))
      .round()
      .clamp(12, target.height);
  final resized = img.copyResize(
    wmImg,
    width: desiredW,
    height: desiredH,
    interpolation: img.Interpolation.linear,
  );

  final dstX = (target.width * normX - desiredW * 0.5)
      .round()
      .clamp(0, math.max(0, target.width - desiredW))
      .toInt();
  final dstY = (target.height * normY - desiredH * 0.5)
      .round()
      .clamp(0, math.max(0, target.height - desiredH))
      .toInt();

  final op = opacity.clamp(0.15, 1.0);
  for (var y = 0; y < resized.height; y++) {
    final ty = dstY + y;
    if (ty < 0 || ty >= target.height) continue;
    for (var x = 0; x < resized.width; x++) {
      final tx = dstX + x;
      if (tx < 0 || tx >= target.width) continue;
      final sp = resized.getPixel(x, y);
      final sa = (sp.aNormalized * op).clamp(0.0, 1.0);
      if (sa <= 0.004) continue;
      final dp = target.getPixel(tx, ty);
      dp.rNormalized = dp.rNormalized * (1.0 - sa) + sp.rNormalized * sa;
      dp.gNormalized = dp.gNormalized * (1.0 - sa) + sp.gNormalized * sa;
      dp.bNormalized = dp.bNormalized * (1.0 - sa) + sp.bNormalized * sa;
    }
  }
}

void _drawTextWatermarkInWorker(
  img.Image target, {
  required String text,
  required double normX,
  required double normY,
  required double scale,
  required double opacity,
}) {
  // Render crisp text onto a tight RGBA stamp, then scale to exact requested width
  final font = img.arial48;
  final rawW = math.max(48, text.length * 28 + 20);
  const rawH = 64;
  final stamp = img.Image(width: rawW, height: rawH, numChannels: 4);
  img.drawString(
    stamp,
    text,
    font: font,
    x: 10,
    y: 10,
    color: img.ColorRgba8(0, 0, 0, 150),
  );
  img.drawString(
    stamp,
    text,
    font: font,
    x: 8,
    y: 8,
    color: img.ColorRgba8(255, 255, 255, 255),
  );

  final desiredW =
      (target.width * scale.clamp(0.10, 0.70)).round().clamp(32, target.width);
  final desiredH =
      (desiredW * rawH / rawW).round().clamp(12, target.height);
  final resized = img.copyResize(
    stamp,
    width: desiredW,
    height: desiredH,
    interpolation: img.Interpolation.linear,
  );

  final dstX = (target.width * normX - desiredW * 0.5)
      .round()
      .clamp(0, math.max(0, target.width - desiredW))
      .toInt();
  final dstY = (target.height * normY - desiredH * 0.5)
      .round()
      .clamp(0, math.max(0, target.height - desiredH))
      .toInt();

  final op = opacity.clamp(0.15, 1.0);
  for (var y = 0; y < resized.height; y++) {
    final ty = dstY + y;
    if (ty < 0 || ty >= target.height) continue;
    for (var x = 0; x < resized.width; x++) {
      final tx = dstX + x;
      if (tx < 0 || tx >= target.width) continue;
      final sp = resized.getPixel(x, y);
      final sa = (sp.aNormalized * op).clamp(0.0, 1.0);
      if (sa <= 0.004) continue;
      final dp = target.getPixel(tx, ty);
      dp.rNormalized = dp.rNormalized * (1.0 - sa) + sp.rNormalized * sa;
      dp.gNormalized = dp.gNormalized * (1.0 - sa) + sp.gNormalized * sa;
      dp.bNormalized = dp.bNormalized * (1.0 - sa) + sp.bNormalized * sa;
    }
  }
}

(double, double, double) _applyPresetInWorker(
  double r,
  double g,
  double b,
  int idx,
) {
  final l = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  switch (idx) {
    case 1: // Filmic
      var pr = ((r * 1.06 + 0.015) - 0.5) * 1.12 + 0.5;
      var pg = ((g * 1.01) - 0.5) * 1.12 + 0.5;
      var pb = ((b * 0.91 + 0.025) - 0.5) * 1.12 + 0.5;
      final pl = 0.2126 * pr + 0.7152 * pg + 0.0722 * pb;
      return (pl + (pr - pl) * 0.94, pl + (pg - pl) * 0.94, pl + (pb - pl) * 0.94);
    case 2: // Noir
      final m = ((0.32 * r + 0.56 * g + 0.12 * b) - 0.48) * 1.38 + 0.48;
      return (m, m, m);
    case 3: // Nordic
      var pr = r * 0.94 + 0.02;
      var pg = g * 0.98 + 0.02;
      var pb = b * 1.06 + 0.03;
      final pl = 0.2126 * pr + 0.7152 * pg + 0.0722 * pb;
      pr = (pl + (pr - pl) * 0.80) * 0.96 + 0.03;
      pg = (pl + (pg - pl) * 0.80) * 0.96 + 0.03;
      pb = (pl + (pb - pl) * 0.80) * 0.96 + 0.03;
      return (pr, pg, pb);
    case 4: // Cobalt
      return (
        (r * 0.96 - 0.5) * 1.16 + 0.5,
        (g * 0.99 - 0.5) * 1.16 + 0.5,
        ((b * 1.10 + 0.015) - 0.5) * 1.16 + 0.5,
      );
    case 5: // Kodak Gold
      return (
        ((r * 1.10 + 0.025) - 0.48) * 1.10 + 0.50,
        ((g * 1.04 + 0.01) - 0.48) * 1.10 + 0.50,
        ((b * 0.84 + 0.01) - 0.48) * 1.10 + 0.50,
      );
    case 6: // Fuji Velvet
      var pr = r * 0.97 + 0.01;
      var pg = g * 1.06 + 0.015;
      var pb = b * 1.03 + 0.02;
      final pl = 0.2126 * pr + 0.7152 * pg + 0.0722 * pb;
      return (
        ((pl + (pr - pl) * 1.12) - 0.5) * 1.06 + 0.5,
        ((pl + (pg - pl) * 1.12) - 0.5) * 1.06 + 0.5,
        ((pl + (pb - pl) * 1.12) - 0.5) * 1.06 + 0.5,
      );
    case 7: // Matte Fade
      final pr = r * 0.84 + 0.085;
      final pg = g * 0.84 + 0.080;
      final pb = b * 0.84 + 0.095;
      final pl = 0.2126 * pr + 0.7152 * pg + 0.0722 * pb;
      return (pl + (pr - pl) * 0.86, pl + (pg - pl) * 0.86, pl + (pb - pl) * 0.86);
    case 8: // Golden Hour
      final pr = r * 1.14 + 0.03;
      final pg = g * 1.02 + 0.01;
      final pb = b * 0.82;
      final pl = 0.2126 * pr + 0.7152 * pg + 0.0722 * pb;
      return (pl + (pr - pl) * 1.08, pl + (pg - pl) * 1.08, pl + (pb - pl) * 1.08);
    case 9: // Soft Peach
      return (
        ((r * 1.06 + 0.035) - 0.5) * 0.94 + 0.52,
        ((g * 1.01 + 0.02) - 0.5) * 0.94 + 0.52,
        ((b * 0.96 + 0.025) - 0.5) * 0.94 + 0.52,
      );
    case 10: // Creamy Studio
      final pr = r * 1.03 + 0.03;
      final pg = g * 1.02 + 0.028;
      final pb = b * 0.97 + 0.02;
      final pl = 0.2126 * pr + 0.7152 * pg + 0.0722 * pb;
      return (
        ((pl + (pr - pl) * 0.88) - 0.5) * 0.95 + 0.52,
        ((pl + (pg - pl) * 0.88) - 0.5) * 0.95 + 0.52,
        ((pl + (pb - pl) * 0.88) - 0.5) * 0.95 + 0.52,
      );
    case 11: // Teal & Orange
      final pr = (r + 0.12 * l - 0.5) * 1.18 + 0.5;
      final pg = (g + 0.08 * (1.0 - l) + 0.05 * l - 0.5) * 1.18 + 0.5;
      final pb = (b + 0.11 * (1.0 - l) - 0.06 * l - 0.5) * 1.18 + 0.5;
      return (pr, pg, pb);
    case 12: // Cyber Neon
      return (
        ((r * 1.08 + 0.02) - 0.48) * 1.24 + 0.48,
        ((g * 0.90) - 0.48) * 1.24 + 0.48,
        ((b * 1.16 + 0.04) - 0.48) * 1.24 + 0.48,
      );
    case 13: // Moody Forest
      final pr = r * 0.88;
      final pg = g * 0.98 + 0.01;
      final pb = b * 0.86 + 0.015;
      final pl = 0.2126 * pr + 0.7152 * pg + 0.0722 * pb;
      return (
        ((pl + (pr - pl) * 0.82) - 0.5) * 1.18 + 0.46,
        ((pl + (pg - pl) * 0.82) - 0.5) * 1.18 + 0.46,
        ((pl + (pb - pl) * 0.82) - 0.5) * 1.18 + 0.46,
      );
    case 14: // Vintage Sepia
      return (
        r + ((l * 1.08 + 0.05) - r) * 0.82,
        g + ((l * 0.94 + 0.025) - g) * 0.82,
        b + ((l * 0.74) - b) * 0.82,
      );
    case 15: // Silver B&W
      final m = ((0.25 * r + 0.62 * g + 0.13 * b - 0.5) * 1.12 + 0.52)
          .clamp(0.0, 1.0);
      return (m * 0.98, m * 0.99, m * 1.02);
    case 16: // High-Key Mono
      final m = ((0.30 * r + 0.58 * g + 0.12 * b - 0.42) * 1.20 + 0.56)
          .clamp(0.0, 1.0);
      return (m, m, m);
    case 17: // Vivid Pop
      return (
        ((l + (r - l) * 1.32) - 0.5) * 1.12 + 0.51,
        ((l + (g - l) * 1.32) - 0.5) * 1.12 + 0.51,
        ((l + (b - l) * 1.32) - 0.5) * 1.12 + 0.51,
      );
    default:
      return (r, g, b);
  }
}

double _sampleBias(double x, List<double> b) {
  final t = x.clamp(0.0, 1.0) * 3.0;
  if (t < 1.0) return b[0] + (b[1] - b[0]) * t;
  if (t < 2.0) return b[1] + (b[2] - b[1]) * (t - 1.0);
  return b[2] + (b[3] - b[2]) * (t - 2.0);
}

double _hueWeight(double h, double center, double width) {
  var dist = (h - center).abs();
  if (dist > 0.5) dist = 1.0 - dist;
  final t = ((width - dist) / width).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

(double, double, double) _applyHslBands(
  double r,
  double g,
  double b,
  List<(double, double, double)> bands,
) {
  final maxC = math.max(r, math.max(g, b));
  final minC = math.min(r, math.min(g, b));
  var l = 0.5 * (maxC + minC);
  final d = maxC - minC;
  if (d <= 0.0001) return (r, g, b);
  var s = l > 0.5 ? d / (2.0 - maxC - minC) : d / (maxC + minC);
  if (s < 0.02) return (r, g, b);

  double h;
  if (maxC == r) {
    h = (g - b) / d + (g < b ? 6.0 : 0.0);
  } else if (maxC == g) {
    h = (b - r) / d + 2.0;
  } else {
    h = (r - g) / d + 4.0;
  }
  h /= 6.0;

  const centers = [0.00, 0.08, 0.16, 0.33, 0.50, 0.62, 0.77, 0.89];
  const widths = [0.085, 0.085, 0.085, 0.13, 0.10, 0.12, 0.10, 0.10];

  var dh = 0.0;
  var ds = 0.0;
  var dl = 0.0;
  for (var i = 0; i < 8; i++) {
    final w = _hueWeight(h, centers[i], widths[i]);
    if (w > 0) {
      dh += bands[i].$1 * w;
      ds += bands[i].$2 * w;
      dl += bands[i].$3 * w;
    }
  }

  h = (h + dh * 0.12) % 1.0;
  if (h < 0) h += 1.0;
  s = (s * (1.0 + ds * 0.85)).clamp(0.0, 1.0);
  l = (l + dl * 0.25 * s).clamp(0.0, 1.0);

  if (s <= 0.0001) return (l, l, l);
  final q = l < 0.5 ? l * (1.0 + s) : l + s - l * s;
  final p = 2.0 * l - q;
  return (
    _hueToRgb(p, q, h + 1.0 / 3.0),
    _hueToRgb(p, q, h),
    _hueToRgb(p, q, h - 1.0 / 3.0),
  );
}

double _hueToRgb(double p, double q, double t) {
  var tt = t;
  if (tt < 0) tt += 1.0;
  if (tt > 1) tt -= 1.0;
  if (tt < 1.0 / 6.0) return p + (q - p) * 6.0 * tt;
  if (tt < 0.5) return q;
  if (tt < 2.0 / 3.0) return p + (q - p) * (2.0 / 3.0 - tt) * 6.0;
  return p;
}

img.Image _applyOpticsInWorker(
  img.Image src,
  double horizonRad,
  double k1,
  double caStrength,
  double vigGain,
  double perspV,
  double perspH,
) {
  final w = src.width;
  final h = src.height;
  final dst = img.Image(width: w, height: h, numChannels: src.numChannels);
  final invW = 1.0 / math.max(1, w - 1);
  final invH = 1.0 / math.max(1, h - 1);
  final aspect = w / math.max(1.0, h.toDouble());
  final safeAspect = math.max(0.2, aspect);
  final hasRot = horizonRad.abs() > 0.0005;
  final cA = hasRot ? math.cos(horizonRad) : 1.0;
  final sA = hasRot ? math.sin(horizonRad) : 0.0;
  final zoomRot = hasRot
      ? math.max(
          cA.abs() + sA.abs() / safeAspect,
          cA.abs() + sA.abs() * aspect,
        )
      : 1.0;
  final hasPersp = perspV.abs() > 0.001 || perspH.abs() > 0.001;
  final zoomP = 1.0 + (perspV.abs() + perspH.abs()) * 0.54;

  // Bilinear channel sampler so rotated/keystone output stays razor smooth
  double sampleCh(double u, double v, int ch) {
    final fx = u.clamp(0.0, 1.0) * (w - 1);
    final fy = v.clamp(0.0, 1.0) * (h - 1);
    final x0 = fx.floor().clamp(0, w - 1);
    final y0 = fy.floor().clamp(0, h - 1);
    final x1 = math.min(w - 1, x0 + 1);
    final y1 = math.min(h - 1, y0 + 1);
    final tx = fx - x0;
    final ty = fy - y0;
    double getC(int sx, int sy) {
      final p = src.getPixel(sx, sy);
      return switch (ch) {
        0 => p.rNormalized.toDouble(),
        1 => p.gNormalized.toDouble(),
        2 => p.bNormalized.toDouble(),
        _ => p.aNormalized.toDouble(),
      };
    }

    final top = getC(x0, y0) * (1.0 - tx) + getC(x1, y0) * tx;
    final bot = getC(x0, y1) * (1.0 - tx) + getC(x1, y1) * tx;
    return top * (1.0 - ty) + bot * ty;
  }

  for (var y = 0; y < h; y++) {
    final v = y * invH;
    for (var x = 0; x < w; x++) {
      final u = x * invW;
      var cx = u - 0.5;
      var cy = v - 0.5;
      if (hasRot) {
        final px = (cx * aspect) / zoomRot;
        final py = cy / zoomRot;
        final rx = px * cA - py * sA;
        final ry = px * sA + py * cA;
        cx = rx / safeAspect;
        cy = ry;
      }
      if (hasPersp) {
        cx /= zoomP;
        cy /= zoomP;
        final denom = math.max(0.35, 1.0 + perspV * cy + perspH * cx);
        cx /= denom;
        cy /= denom;
      }
      final acx = cx * aspect;
      final r2 = (acx * acx + cy * cy) / math.max(1.0, aspect);
      final radial = 1.0 + k1 * r2;
      final bu = cx * radial + 0.5;
      final bv = cy * radial + 0.5;

      var r = caStrength > 0
          ? sampleCh(bu - cx * caStrength, bv - cy * caStrength, 0)
          : sampleCh(bu, bv, 0);
      var g = sampleCh(bu, bv, 1);
      var b = caStrength > 0
          ? sampleCh(bu + cx * caStrength, bv + cy * caStrength, 2)
          : sampleCh(bu, bv, 2);
      final a = sampleCh(bu, bv, 3);

      if (vigGain.abs() > 0.001) {
        final gain = (1.0 + vigGain * r2 * 2.2).clamp(0.25, 2.2);
        r = (r * gain).clamp(0.0, 1.0);
        g = (g * gain).clamp(0.0, 1.0);
        b = (b * gain).clamp(0.0, 1.0);
      }

      final dp = dst.getPixel(x, y);
      dp.rNormalized = r;
      dp.gNormalized = g;
      dp.bNormalized = b;
      if (dst.numChannels >= 4) dp.aNormalized = a;
    }
  }
  return dst;
}
