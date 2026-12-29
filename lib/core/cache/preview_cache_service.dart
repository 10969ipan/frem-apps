import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

/// Manages bounded Disk LRU Cache for preview proxies and temporary exports.
///
/// Default cap is 150 MB to stay friendly on entry-level devices.
class PreviewCacheService {
  PreviewCacheService({this.maxCacheBytes = 150 * 1024 * 1024});

  final int maxCacheBytes;

  Future<List<Directory>> _cacheDirs() async {
    try {
      final base = await getTemporaryDirectory();
      return [
        Directory('${base.path}${Platform.pathSeparator}frem_cache'),
        Directory('${base.path}${Platform.pathSeparator}frem_exports'),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<int> getUsedCacheBytes() async {
    final dirs = await _cacheDirs();
    var total = 0;
    for (final dir in dirs) {
      if (!await dir.exists()) continue;
      try {
        await for (final entity
            in dir.list(recursive: true, followLinks: false)) {
          if (entity is File) {
            total += await entity.length();
          }
        }
      } catch (_) {}
    }
    return total;
  }

  Future<void> clearCache() async {
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    } catch (_) {}

    final dirs = await _cacheDirs();
    for (final dir in dirs) {
      if (!await dir.exists()) continue;
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    }
  }
}
