import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/services/app_startup.dart';
import 'core/services/edited_thumb_cache.dart';

class _CacheObserver with WidgetsBindingObserver {
  @override
  void didHaveMemoryPressure() {
    final cache = PaintingBinding.instance.imageCache;
    cache.maximumSize = 20;
    cache.maximumSizeBytes = 12 * 1024 * 1024;
    cache.clear();
    FremEditedThumbCache.reduceMemory();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final startup = await AppStartup.load();
  WidgetsBinding.instance.addObserver(_CacheObserver());
  if (startup.lowMemory) FremEditedThumbCache.reduceMemory();
  PaintingBinding.instance.imageCache.maximumSize = startup.lowMemory ? 20 : 40;
  PaintingBinding.instance.imageCache.maximumSizeBytes =
      (startup.lowMemory ? 12 : 32) * 1024 * 1024;
  runApp(
    ProviderScope(
      overrides: [startupProvider.overrideWithValue(startup)],
      child: const FremApp(),
    ),
  );
}
