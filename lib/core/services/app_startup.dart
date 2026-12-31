import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'android_gallery.dart';

enum WorkspaceMode { basic, studio }

final workspaceProvider = NotifierProvider<WorkspaceController, WorkspaceMode>(
  WorkspaceController.new,
);

class WorkspaceController extends Notifier<WorkspaceMode> {
  static const key = 'frem_workspace';
  bool _saving = false;

  @override
  WorkspaceMode build() => ref.read(startupProvider).workspace;

  Future<bool> select(WorkspaceMode mode, {String? onboardingLanguage}) async {
    if (_saving) return false;
    _saving = true;
    SharedPreferences? store;
    try {
      final prefs = await SharedPreferences.getInstance();
      store = prefs;
      if (!await prefs.setString(key, mode.name) ||
          (onboardingLanguage != null &&
              (!await prefs.setString('frem_locale', onboardingLanguage) ||
                  !await prefs.setBool(AppStartup.completionKey, true)))) {
        throw StateError('Preference write rejected');
      }
      state = mode;
      return true;
    } catch (error) {
      // SharedPreferences updates its cache before platform writes complete.
      try {
        await store?.reload();
      } catch (reloadError) {
        debugPrint('Workspace reload failed: $reloadError');
      }
      debugPrint('Workspace save failed: $error');
      return false;
    } finally {
      _saving = false;
    }
  }
}

final startupProvider = Provider((ref) => const AppStartup());

class AppStartup {
  const AppStartup({
    this.workspace = WorkspaceMode.studio,
    this.completed = false,
    this.locale = const Locale('id'),
    this.lowMemory = false,
    this.compactPreview = false,
  });

  static const completionKey = 'frem_onboarding_complete';
  final bool completed;
  final WorkspaceMode workspace;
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
        workspace: prefs.getString(WorkspaceController.key) == 'basic'
            ? WorkspaceMode.basic
            : WorkspaceMode.studio,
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
