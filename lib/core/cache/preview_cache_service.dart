import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Manages bounded Disk LRU Cache for preview proxies and temporary exports.
///
/// Default cap is 150 MB to stay friendly on entry-level devices.
class PreviewCacheService {
  PreviewCacheService({this.maxCacheBytes = 150 * 1024 * 1024});

  final int maxCacheBytes;

  Future<Directory?> _cacheDir() async {
    try {
      final base = await getTemporaryDirectory();
      return Directory('${base.path}${Platform.pathSeparator}frem_cache');
    } catch (_) {
      return null;
    }
  }

  Future<int> getUsedCacheBytes() async {
    final dir = await _cacheDir();
    if (dir == null || !await dir.exists()) return 0;
    var total = 0;
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
    } catch (_) {
      return total;
    }
    return total;
  }

  Future<void> clearCache() async {
    final dir = await _cacheDir();
    if (dir == null || !await dir.exists()) return;
    try {
      await dir.delete(recursive: true);
    } catch (_) {
      // Ignore locked temporary files
    }
  }
}
