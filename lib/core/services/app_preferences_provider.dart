import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cache/preview_cache_service.dart';
import '../models/export_options.dart';

enum WatermarkPosition { bottomRight, bottomLeft, bottomCenter, topRight }

enum EditorGridMode { off, ruleOfThirds, goldenRatio, diagonal }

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
    this.watermarkEnabled = false,
    this.watermarkText = 'Shot with Frem',
    this.watermarkPosition = WatermarkPosition.bottomRight,
    this.watermarkOpacity = 0.72,
    this.saveAlbumName = 'Frem',
    this.defaultGridMode = EditorGridMode.off,
    this.autoCleanHistory30Days = false,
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

  // Recommended Studio Settings (all wired live into Editor, Export & Collage)
  final bool watermarkEnabled;
  final String watermarkText;
  final WatermarkPosition watermarkPosition;
  final double watermarkOpacity;
  final String saveAlbumName;
  final EditorGridMode defaultGridMode;
  final bool autoCleanHistory30Days;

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
    bool? watermarkEnabled,
    String? watermarkText,
    WatermarkPosition? watermarkPosition,
    double? watermarkOpacity,
    String? saveAlbumName,
    EditorGridMode? defaultGridMode,
    bool? autoCleanHistory30Days,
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
      watermarkEnabled: watermarkEnabled ?? this.watermarkEnabled,
      watermarkText: watermarkText ?? this.watermarkText,
      watermarkPosition: watermarkPosition ?? this.watermarkPosition,
      watermarkOpacity: watermarkOpacity ?? this.watermarkOpacity,
      saveAlbumName: saveAlbumName ?? this.saveAlbumName,
      defaultGridMode: defaultGridMode ?? this.defaultGridMode,
      autoCleanHistory30Days:
          autoCleanHistory30Days ?? this.autoCleanHistory30Days,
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
      final wmPosIdx = prefs.getInt('frem_wm_pos');
      final gridIdx = prefs.getInt('frem_grid_mode');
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
        defaultCompressionQuality: quality != null
            ? quality.clamp(50, 100)
            : state.defaultCompressionQuality,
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
        watermarkEnabled:
            prefs.getBool('frem_wm_enabled') ?? state.watermarkEnabled,
        watermarkText:
            prefs.getString('frem_wm_text') ?? state.watermarkText,
        watermarkPosition:
            wmPosIdx != null && wmPosIdx < WatermarkPosition.values.length
                ? WatermarkPosition.values[wmPosIdx]
                : state.watermarkPosition,
        watermarkOpacity:
            prefs.getDouble('frem_wm_opacity') ?? state.watermarkOpacity,
        saveAlbumName:
            prefs.getString('frem_save_album') ?? state.saveAlbumName,
        defaultGridMode:
            gridIdx != null && gridIdx < EditorGridMode.values.length
                ? EditorGridMode.values[gridIdx]
                : state.defaultGridMode,
        autoCleanHistory30Days: prefs.getBool('frem_auto_clean_30d') ??
            state.autoCleanHistory30Days,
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

  void setDefaultColorSpace(ExportColorSpace colorSpace) {
    state = state.copyWith(defaultColorSpace: colorSpace);
    _save((p) => p.setInt('frem_color_space', colorSpace.index));
  }

  void setDefaultIncludeExif(bool value) {
    state = state.copyWith(defaultIncludeExif: value);
    _save((p) => p.setBool('frem_include_exif', value));
  }

  void setLowRamPreviewMode(bool value) {
    state = state.copyWith(lowRamPreviewMode: value);
    _save((p) => p.setBool('frem_low_ram_mode', value));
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

  void setWatermarkEnabled(bool value) {
    state = state.copyWith(watermarkEnabled: value);
    _save((p) => p.setBool('frem_wm_enabled', value));
  }

  void setWatermarkText(String text) {
    final clean = text.trim().isEmpty ? 'Shot with Frem' : text.trim();
    state = state.copyWith(watermarkText: clean);
    _save((p) => p.setString('frem_wm_text', clean));
  }

  void setWatermarkPosition(WatermarkPosition pos) {
    state = state.copyWith(watermarkPosition: pos);
    _save((p) => p.setInt('frem_wm_pos', pos.index));
  }

  void setWatermarkOpacity(double value) {
    final clamped = value.clamp(0.25, 1.0);
    state = state.copyWith(watermarkOpacity: clamped);
    _save((p) => p.setDouble('frem_wm_opacity', clamped));
  }

  void setSaveAlbumName(String name) {
    final clean = name.trim().isEmpty ? 'Frem' : name.trim();
    state = state.copyWith(saveAlbumName: clean);
    _save((p) => p.setString('frem_save_album', clean));
  }

  void setDefaultGridMode(EditorGridMode mode) {
    state = state.copyWith(defaultGridMode: mode);
    _save((p) => p.setInt('frem_grid_mode', mode.index));
  }

  void setAutoCleanHistory30Days(bool value) {
    state = state.copyWith(autoCleanHistory30Days: value);
    _save((p) => p.setBool('frem_auto_clean_30d', value));
  }

  Future<void> clearPreviewCache() async {
    await _cacheService.clearCache();
    state = state.copyWith(previewCacheBytes: 0);
  }

  Future<void> resetDefaults() async {
    final cacheBytes = state.previewCacheBytes;
    state = AppPreferencesState(previewCacheBytes: cacheBytes);
    await _save((p) async {
      for (final key in [
        'frem_theme_mode',
        'frem_export_format',
        'frem_export_resolution',
        'frem_export_quality',
        'frem_color_space',
        'frem_include_exif',
        'frem_low_ram_mode',
        'frem_save_raw',
        'frem_auto_subject',
        'frem_auto_history',
        'frem_wm_enabled',
        'frem_wm_text',
        'frem_wm_pos',
        'frem_wm_opacity',
        'frem_save_album',
        'frem_grid_mode',
        'frem_auto_clean_30d',
      ]) {
        await p.remove(key);
      }
    });
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesController, AppPreferencesState>(
  AppPreferencesController.new,
);
