import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cache/preview_cache_service.dart';
import '../models/export_options.dart';

class AppPreferencesState {
  const AppPreferencesState({
    this.themeMode = ThemeMode.dark,
    this.locale = const Locale('id'),
    this.defaultExportFormat = ExportFormat.jpeg,
    this.defaultExportResolution = ExportResolution.original,
    this.defaultCompressionQuality = 92,
    this.defaultColorSpace = ExportColorSpace.displayP3,
    this.defaultIncludeExif = true,
    this.lowRamPreviewMode = false,
    this.saveRawCopy = true,
    this.autoDetectSubject = true,
    this.autoSaveEditHistory = true,
    this.previewCacheBytes = 0,
  });

  final ThemeMode themeMode;
  final Locale locale;
  final ExportFormat defaultExportFormat;
  final ExportResolution defaultExportResolution;
  final int defaultCompressionQuality;
  final ExportColorSpace defaultColorSpace;
  final bool defaultIncludeExif;
  final bool lowRamPreviewMode;
  final bool saveRawCopy;
  final bool autoDetectSubject;
  final bool autoSaveEditHistory;
  final int previewCacheBytes;

  String get formattedCacheSize {
    if (previewCacheBytes <= 0) return '0 MB';
    final mb = previewCacheBytes / (1024 * 1024);
    if (mb < 0.1) {
      return '${(previewCacheBytes / 1024).round()} KB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }

  AppPreferencesState copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    ExportFormat? defaultExportFormat,
    ExportResolution? defaultExportResolution,
    int? defaultCompressionQuality,
    ExportColorSpace? defaultColorSpace,
    bool? defaultIncludeExif,
    bool? lowRamPreviewMode,
    bool? saveRawCopy,
    bool? autoDetectSubject,
    bool? autoSaveEditHistory,
    int? previewCacheBytes,
  }) {
    return AppPreferencesState(
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      defaultExportFormat: defaultExportFormat ?? this.defaultExportFormat,
      defaultExportResolution:
          defaultExportResolution ?? this.defaultExportResolution,
      defaultCompressionQuality:
          defaultCompressionQuality ?? this.defaultCompressionQuality,
      defaultColorSpace: defaultColorSpace ?? this.defaultColorSpace,
      defaultIncludeExif: defaultIncludeExif ?? this.defaultIncludeExif,
      lowRamPreviewMode: lowRamPreviewMode ?? this.lowRamPreviewMode,
      saveRawCopy: saveRawCopy ?? this.saveRawCopy,
      autoDetectSubject: autoDetectSubject ?? this.autoDetectSubject,
      autoSaveEditHistory: autoSaveEditHistory ?? this.autoSaveEditHistory,
      previewCacheBytes: previewCacheBytes ?? this.previewCacheBytes,
    );
  }
}

class AppPreferencesController extends Notifier<AppPreferencesState> {
  final _cacheService = PreviewCacheService();

  @override
  AppPreferencesState build() {
    _hydrate();
    return const AppPreferencesState();
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeIdx = prefs.getInt('frem_theme_mode');
      final langCode = prefs.getString('frem_locale');
      final formatIdx = prefs.getInt('frem_export_format');
      final resIdx = prefs.getInt('frem_export_resolution');
      final quality = prefs.getInt('frem_export_quality');
      final csIdx = prefs.getInt('frem_color_space');
      final cacheBytes = await _cacheService.getUsedCacheBytes();

      state = state.copyWith(
        themeMode: themeIdx != null && themeIdx < ThemeMode.values.length
            ? ThemeMode.values[themeIdx]
            : state.themeMode,
        locale: langCode != null ? Locale(langCode) : state.locale,
        defaultExportFormat:
            formatIdx != null && formatIdx < ExportFormat.values.length
                ? ExportFormat.values[formatIdx]
                : state.defaultExportFormat,
        defaultExportResolution:
            resIdx != null && resIdx < ExportResolution.values.length
                ? ExportResolution.values[resIdx]
                : state.defaultExportResolution,
        defaultCompressionQuality:
            quality != null ? quality.clamp(50, 100) : state.defaultCompressionQuality,
        defaultColorSpace:
            csIdx != null && csIdx < ExportColorSpace.values.length
                ? ExportColorSpace.values[csIdx]
                : state.defaultColorSpace,
        defaultIncludeExif:
            prefs.getBool('frem_include_exif') ?? state.defaultIncludeExif,
        lowRamPreviewMode:
            prefs.getBool('frem_low_ram_mode') ?? state.lowRamPreviewMode,
        saveRawCopy: prefs.getBool('frem_save_raw') ?? state.saveRawCopy,
        autoDetectSubject:
            prefs.getBool('frem_auto_subject') ?? state.autoDetectSubject,
        autoSaveEditHistory:
            prefs.getBool('frem_auto_history') ?? state.autoSaveEditHistory,
        previewCacheBytes: cacheBytes,
      );
    } catch (_) {}
  }

  Future<void> refreshCacheSize() async {
    final bytes = await _cacheService.getUsedCacheBytes();
    state = state.copyWith(previewCacheBytes: bytes);
  }

  Future<void> _save(Future<void> Function(SharedPreferences prefs) fn) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await fn(prefs);
    } catch (_) {}
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    _save((p) => p.setInt('frem_theme_mode', mode.index));
  }

  void setLocale(Locale locale) {
    state = state.copyWith(locale: locale);
    _save((p) => p.setString('frem_locale', locale.languageCode));
  }

  void setDefaultExportFormat(ExportFormat format) {
    state = state.copyWith(defaultExportFormat: format);
    _save((p) => p.setInt('frem_export_format', format.index));
  }

  void setDefaultExportResolution(ExportResolution res) {
    state = state.copyWith(defaultExportResolution: res);
    _save((p) => p.setInt('frem_export_resolution', res.index));
  }

  void setDefaultCompressionQuality(int quality) {
    final q = quality.clamp(50, 100);
    state = state.copyWith(defaultCompressionQuality: q);
    _save((p) => p.setInt('frem_export_quality', q));
  }

  void setDefaultIncludeExif(bool value) {
    state = state.copyWith(defaultIncludeExif: value);
    _save((p) => p.setBool('frem_include_exif', value));
  }

  void setLowRamPreviewMode(bool value) {
    state = state.copyWith(lowRamPreviewMode: value);
    _save((p) => p.setBool('frem_low_ram_mode', value));
  }

  Future<void> resetDefaults() async {
    final cacheBytes = state.previewCacheBytes;
    state = AppPreferencesState(previewCacheBytes: cacheBytes);
    await _save((p) async {
      await p.remove('frem_theme_mode');
      await p.remove('frem_export_format');
      await p.remove('frem_export_resolution');
      await p.remove('frem_export_quality');
      await p.remove('frem_color_space');
      await p.remove('frem_include_exif');
      await p.remove('frem_low_ram_mode');
      await p.remove('frem_save_raw');
      await p.remove('frem_auto_subject');
      await p.remove('frem_auto_history');
    });
  }

  void setDefaultColorSpace(ExportColorSpace colorSpace) {
    state = state.copyWith(defaultColorSpace: colorSpace);
    _save((p) => p.setInt('frem_color_space', colorSpace.index));
  }

  void setSaveRawCopy(bool value) {
    state = state.copyWith(saveRawCopy: value);
    _save((p) => p.setBool('frem_save_raw', value));
  }

  void setAutoDetectSubject(bool value) {
    state = state.copyWith(autoDetectSubject: value);
    _save((p) => p.setBool('frem_auto_subject', value));
  }

  void setAutoSaveEditHistory(bool value) {
    state = state.copyWith(autoSaveEditHistory: value);
    _save((p) => p.setBool('frem_auto_history', value));
  }

  Future<void> clearPreviewCache() async {
    await _cacheService.clearCache();
    state = state.copyWith(previewCacheBytes: 0);
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesController, AppPreferencesState>(
  AppPreferencesController.new,
);
