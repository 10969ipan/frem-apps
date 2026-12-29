/// Manages bounded Disk LRU Cache for DNG half-size proxies and gallery thumbnails.
///
/// Default cap is 150 MB to stay friendly on entry-level devices with limited storage.
class PreviewCacheService {
  PreviewCacheService({this.maxCacheBytes = 150 * 1024 * 1024});

  final int maxCacheBytes;
  int _usedBytes = 0;

  Future<int> getUsedCacheBytes() async => _usedBytes;

  Future<void> clearCache() async {
    _usedBytes = 0;
    // TODO(Phase 1): Delete files in temporary preview cache directory.
  }
}
