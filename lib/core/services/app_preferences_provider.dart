import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cache/preview_cache_service.dart';
import '../models/export_options.dart';

class AppPreferencesState {
  const AppPreferencesState({
    this.themeMode = ThemeMode.dark,
    this.locale = const Locale('id'),
    this.defaultExportFormat = ExportFormat.pngTransparent,
    this.defaultColorSpace = ExportColorSpace.displayP3,
    this.saveRawCopy = true,
    this.autoDetectSubject = true,
    this.autoSaveEditHistory = true,
    this.previewCacheBytes = 0,
  });

  final ThemeMode themeMode;
  final Locale locale;
  final ExportFormat defaultExportFormat;
  final ExportColorSpace defaultColorSpace;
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
    ExportColorSpace? defaultColorSpace,
    bool? saveRawCopy,
    bool? autoDetectSubject,
    bool? autoSaveEditHistory,
    int? previewCacheBytes,
  }) {
    return AppPreferencesState(
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      defaultExportFormat: defaultExportFormat ?? this.defaultExportFormat,
      defaultColorSpace: defaultColorSpace ?? this.defaultColorSpace,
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
        defaultColorSpace:
            csIdx != null && csIdx < ExportColorSpace.values.length
                ? ExportColorSpace.values[csIdx]
                : state.defaultColorSpace,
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
