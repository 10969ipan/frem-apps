import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'android_gallery.dart';

final startupProvider = Provider((ref) => const AppStartup());

class AppStartup {
  const AppStartup({
    this.completed = false,
    this.locale = const Locale('id'),
    this.lowMemory = false,
    this.compactPreview = false,
  });

  static const completionKey = 'frem_onboarding_complete';
  final bool completed;
  final Locale locale;
  final bool lowMemory;
  final bool compactPreview;

  static Future<AppStartup> load() async {
    final low = Platform.isAndroid && await AndroidGallery().initialize();
    try {
      final prefs = await SharedPreferences.getInstance();
      final language = prefs.getString('frem_locale');
      final flag = prefs.getBool(completionKey);
      // Older builds never stored a completion marker.
      final done =
          flag ??
          (language != null ||
              prefs.containsKey('frem_imported_photos') ||
              prefs.containsKey('frem_saved_configs') ||
              prefs.containsKey('frem_theme_mode'));
      if (flag == null) await prefs.setBool(completionKey, done);
      return AppStartup(
        completed: done,
        locale: Locale(language ?? 'id'),
        lowMemory: low,
        compactPreview: prefs.getBool('frem_low_ram_mode') ?? low,
      );
    } catch (error) {
      debugPrint('Startup preferences unavailable: $error');
      return AppStartup(lowMemory: low, compactPreview: low);
    }
  }
}
