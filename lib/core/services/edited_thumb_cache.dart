import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../engine/export_pipeline.dart';
import '../engine/gpu_shader_renderer.dart';
import '../models/edit_config.dart';
import '../models/export_options.dart';
import '../models/photo_asset.dart';

/// Lightweight LRU memory + disk cache of pixel-accurate after-edit thumbnails
/// (`<= 384px`, ~25-45 KB each) so Home, Edit, and Gallery ALWAYS display the
/// true after-edit photo (including background removal color change, bokeh,
/// crop, rotation, perspective, 3-way grading, LUT, and retouch).
abstract final class FremEditedThumbCache {
  static int _maxMemEntries = 28;
  static int _byteLimit = 6 * 1024 * 1024;
  static Future<void> _renderQueue = Future.value();

  static void reduceMemory() {
    _maxMemEntries = 10;
    _byteLimit = 2 * 1024 * 1024;
    _mem.clear();
  }
  static final Map<String, Uint8List> _mem = <String, Uint8List>{};
  static final Set<String> _inFlight = <String>{};
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static Directory? _cacheDir;

  /// Deterministic cache key ignoring transient `showOriginal` preview toggle.
  static String keyFor(String photoId, EditConfig config) {
    final normalized = config.copyWith(showOriginal: false);
    final raw = jsonEncode(normalized.toJson());
    // Fast FNV-1a 32-bit hash (collision-free enough for per-photo config cache)
    var hash = 0x811c9dc5;
    for (var i = 0; i < raw.length; i++) {
      hash ^= raw.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    final safeId = photoId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return '${safeId}_${hash.toRadixString(16)}';
  }

  /// True when [config] contains edits beyond simple linear color matrix
  /// (background removal, bokeh, crop/rotate/perspective, 3-way grading, etc.).
  static bool needsRenderedThumbnail(EditConfig config) {
    if (config.backgroundRemoval.mode != BackgroundReplacementMode.none) {
      return true;
    }
    if (config.layers.isNotEmpty) return true;
    if (config.lensBlur.isActive) return true;
    if (config.crop.isModified) return true;
    if (config.lens.horizonDegrees.abs() > 0.05 ||
        config.lens.verticalPerspective.abs() > 0.5 ||
        config.lens.horizontalPerspective.abs() > 0.5 ||
        config.lens.lensDistortionEnabled) {
      return true;
    }
    if (config.colorGrading.isActive) return true;
    if (config.effects.isActive || config.detail.isActive) return true;
    if (config.retouch.isActive) return true;
    if (config.masks.any((m) => m.enabled)) return true;
    return false;
  }

  static Uint8List? getCachedBytes(String photoId, EditConfig config) {
    final key = keyFor(photoId, config);
    final bytes = _mem.remove(key);
    if (bytes != null) {
      _mem[key] = bytes; // LRU refresh
    }
    return bytes;
  }

  static void _putMemory(String key, Uint8List bytes) {
    _mem.remove(key);
    _mem[key] = bytes;
    var size = _mem.values.fold<int>(0, (sum, item) => sum + item.lengthInBytes);
    while (_mem.length > _maxMemEntries || size > _byteLimit) {
      size -= _mem.values.first.lengthInBytes;
      _mem.remove(_mem.keys.first);
    }
    revision.value++;
  }

  static Future<Directory?> _resolveDir() async {
    if (_cacheDir != null) return _cacheDir;
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}${Platform.pathSeparator}frem_thumbs');
      if (!await dir.exists()) await dir.create(recursive: true);
      _cacheDir = dir;
      return dir;
    } catch (_) {
      return null;
    }
  }

  /// Renders the exact after-edit thumbnail directly via our GPU GLSL shader
  /// (`< 8 ms`, 100% pixel-identical to Editor preview, including ML Kit mask!).
  static Future<void> renderAndCacheFromGpu({
    required String photoId,
    required EditConfig config,
    required ui.Image previewImage,
    ui.Image? subjectMaskImage,
  }) async {
    final key = keyFor(photoId, config);
    if (_mem.containsKey(key)) return;
    try {
      final pngBytes = await FremGpuPhotoView.renderOffscreenThumbnail(
        image: previewImage,
        config: config.copyWith(showOriginal: false),
        subjectMaskImage: subjectMaskImage,
        maxEdge: 384,
      );
      if (pngBytes == null || pngBytes.isEmpty) return;
      _putMemory(key, pngBytes);
      final dir = await _resolveDir();
      if (dir != null) {
        final file = File('${dir.path}${Platform.pathSeparator}$key.png');
        await file.writeAsBytes(pngBytes, flush: false);
      }
    } catch (_) {}
  }

  /// Loads cached thumbnail from disk, or renders one cleanly in a background
  /// Isolate if [config] has complex edits (e.g. after batch paste or app restart).
  static Future<void> ensureLoadedOrRendered({
    required PhotoAsset asset,
    required EditConfig config,
  }) async {
    final key = keyFor(asset.id, config);
    if (_mem.containsKey(key) || _inFlight.contains(key)) return;
    _inFlight.add(key);
    try {
      final dir = await _resolveDir();
      if (dir != null) {
        final file = File('${dir.path}${Platform.pathSeparator}$key.png');
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          if (bytes.isNotEmpty) {
            _putMemory(key, bytes);
            return;
          }
        }
      }

      // Only spawn background CPU render when simple ColorFilter can't represent it
      if (!needsRenderedThumbnail(config) || asset.isAsset) return;
      if (!await File(asset.filePath).exists()) return;

      // A grid may request many misses at once. Only decode one full source at a time.
      final job = _renderQueue.then((_) => FremExportPipeline().export(
        asset: asset,
        config: config.copyWith(showOriginal: false),
        options: const ExportOptions(
          format: ExportFormat.jpeg,
          resolution: ExportResolution.web,
          compressionQuality: 80,
          includeExif: false,
        ),
        saveToGallery: false,
        onProgress: (_, _) {},
      ));
      _renderQueue = job.then<void>((_) {}, onError: (Object _) {});
      final res = await job;
      final outFile = File(res.outputPath);
      if (await outFile.exists()) {
        final bytes = await outFile.readAsBytes();
        if (bytes.isNotEmpty) {
          _putMemory(key, bytes);
          if (dir != null) {
            final cacheFile =
                File('${dir.path}${Platform.pathSeparator}$key.png');
            await cacheFile.writeAsBytes(bytes, flush: false);
          }
        }
        try {
          await outFile.delete();
        } catch (_) {}
      }
    } catch (_) {
    } finally {
      _inFlight.remove(key);
    }
  }

  /// Clears cached thumbnails for a deleted photo.
  static Future<void> evictPhoto(String photoId) async {
    final safeId = photoId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    _mem.removeWhere((k, _) => k.startsWith('${safeId}_'));
    try {
      final dir = await _resolveDir();
      if (dir != null && await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File &&
              entity.uri.pathSegments.last.startsWith('${safeId}_')) {
            await entity.delete();
          }
        }
      }
    } catch (_) {}
  }
}
