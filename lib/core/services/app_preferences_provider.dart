import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cache/preview_cache_service.dart';
import '../models/export_options.dart';

enum WatermarkType { text, image }

enum WatermarkPosition { bottomRight, bottomLeft, bottomCenter, topRight }

enum EditorGridMode { off, ruleOfThirds, goldenRatio, diagonal }

class AppPreferencesState {
  static const String _compiledWorkerUrl = String.fromEnvironment(
    'FREM_AI_WORKER_URL',
    defaultValue: '',
  );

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
    this.watermarkType = WatermarkType.text,
    this.watermarkText = 'Shot with Frem',
    this.watermarkImagePath,
    this.watermarkPosition = WatermarkPosition.bottomRight,
    this.watermarkX = 0.82,
    this.watermarkY = 0.90,
    this.watermarkScale = 0.24,
    this.watermarkOpacity = 0.78,
    this.saveAlbumName = 'Frem',
    this.defaultGridMode = EditorGridMode.off,
    this.autoCleanHistory30Days = false,
    this.cloudflareWorkerUrl = _compiledWorkerUrl,
    this.geminiApiKey = '',
    this.clipDropApiKey = '',
    this.removeBgApiKey = '',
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

  // Flexible Watermark (Text OR any Image/Logo + free X/Y position + custom scale)
  final bool watermarkEnabled;
  final WatermarkType watermarkType;
  final String watermarkText;
  final String? watermarkImagePath;
  final WatermarkPosition watermarkPosition;

  /// Normalized center X (`0.05..0.95`) where the watermark is placed.
  final double watermarkX;

  /// Normalized center Y (`0.05..0.95`) where the watermark is placed.
  final double watermarkY;

  /// Relative width/size scale (`0.08..0.60` of image width).
  final double watermarkScale;
  final double watermarkOpacity;

  final String saveAlbumName;
  final EditorGridMode defaultGridMode;
  final bool autoCleanHistory30Days;

  /// Optional Cloudflare Workers AI URL (free 10k Neurons/day inpainting & AI text).
  final String cloudflareWorkerUrl;

  /// Optional user Gemini API key for Cloud AI Text-to-Edit (empty = offline AI engine).
  final String geminiApiKey;

  /// Optional user ClipDrop API key for Cloud AI LaMa Object Removal & Remove Background.
  final String clipDropApiKey;

  /// Optional user Remove.bg API key for Studio hair-strand Cloud Background Removal.
  final String removeBgApiKey;

  final int previewCacheBytes;

  bool get hasCloudflareWorkerUrl =>
      cloudflareWorkerUrl.trim().startsWith('http://') ||
      cloudflareWorkerUrl.trim().startsWith('https://');
  bool get hasGeminiApiKey => geminiApiKey.trim().isNotEmpty;
  bool get hasClipDropApiKey => clipDropApiKey.trim().isNotEmpty;
  bool get hasRemoveBgApiKey => removeBgApiKey.trim().isNotEmpty;
  bool get hasCloudBgRemovalKey => hasRemoveBgApiKey || hasClipDropApiKey;
  bool get hasAnyCloudAiKey =>
      hasCloudflareWorkerUrl ||
      hasGeminiApiKey ||
      hasClipDropApiKey ||
      hasRemoveBgApiKey;

  bool get hasWatermarkImage =>
      watermarkImagePath != null &&
      watermarkImagePath!.isNotEmpty &&
      File(watermarkImagePath!).existsSync();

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
    WatermarkType? watermarkType,
    String? watermarkText,
    String? watermarkImagePath,
    bool clearWatermarkImage = false,
    WatermarkPosition? watermarkPosition,
    double? watermarkX,
    double? watermarkY,
    double? watermarkScale,
    double? watermarkOpacity,
    String? saveAlbumName,
    EditorGridMode? defaultGridMode,
    bool? autoCleanHistory30Days,
    String? cloudflareWorkerUrl,
    String? geminiApiKey,
    String? clipDropApiKey,
    String? removeBgApiKey,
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
      watermarkType: watermarkType ?? this.watermarkType,
      watermarkText: watermarkText ?? this.watermarkText,
      watermarkImagePath: clearWatermarkImage
          ? null
          : (watermarkImagePath ?? this.watermarkImagePath),
      watermarkPosition: watermarkPosition ?? this.watermarkPosition,
      watermarkX: watermarkX ?? this.watermarkX,
      watermarkY: watermarkY ?? this.watermarkY,
      watermarkScale: watermarkScale ?? this.watermarkScale,
      watermarkOpacity: watermarkOpacity ?? this.watermarkOpacity,
      saveAlbumName: saveAlbumName ?? this.saveAlbumName,
      defaultGridMode: defaultGridMode ?? this.defaultGridMode,
      autoCleanHistory30Days:
          autoCleanHistory30Days ?? this.autoCleanHistory30Days,
      cloudflareWorkerUrl: cloudflareWorkerUrl ?? this.cloudflareWorkerUrl,
      geminiApiKey: geminiApiKey ?? this.geminiApiKey,
      clipDropApiKey: clipDropApiKey ?? this.clipDropApiKey,
      removeBgApiKey: removeBgApiKey ?? this.removeBgApiKey,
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
      final wmTypeIdx = prefs.getInt('frem_wm_type');
      final wmPosIdx = prefs.getInt('frem_wm_pos');
      final wmImg = prefs.getString('frem_wm_image_path');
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
        watermarkType:
            wmTypeIdx != null && wmTypeIdx < WatermarkType.values.length
                ? WatermarkType.values[wmTypeIdx]
                : state.watermarkType,
        watermarkText:
            prefs.getString('frem_wm_text') ?? state.watermarkText,
        watermarkImagePath: (wmImg != null && File(wmImg).existsSync())
            ? wmImg
            : state.watermarkImagePath,
        watermarkPosition:
            wmPosIdx != null && wmPosIdx < WatermarkPosition.values.length
                ? WatermarkPosition.values[wmPosIdx]
                : state.watermarkPosition,
        watermarkX: (prefs.getDouble('frem_wm_x') ?? state.watermarkX)
            .clamp(0.05, 0.95),
        watermarkY: (prefs.getDouble('frem_wm_y') ?? state.watermarkY)
            .clamp(0.05, 0.95),
        watermarkScale: (prefs.getDouble('frem_wm_scale') ?? state.watermarkScale)
            .clamp(0.08, 0.60),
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
        cloudflareWorkerUrl:
            prefs.getString('frem_cf_worker_url') ?? state.cloudflareWorkerUrl,
        geminiApiKey: prefs.getString('frem_gemini_api_key') ?? state.geminiApiKey,
        clipDropApiKey:
            prefs.getString('frem_clipdrop_api_key') ?? state.clipDropApiKey,
        removeBgApiKey:
            prefs.getString('frem_removebg_api_key') ?? state.removeBgApiKey,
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

  void setWatermarkType(WatermarkType type) {
    state = state.copyWith(watermarkType: type);
    _save((p) => p.setInt('frem_wm_type', type.index));
  }

  void setWatermarkText(String text) {
    final clean = text.trim().isEmpty ? 'Shot with Frem' : text.trim();
    state = state.copyWith(watermarkText: clean);
    _save((p) => p.setString('frem_wm_text', clean));
  }

  /// Copies any user-picked image/logo/design file (PNG/JPG/WebP/HEIC/etc.)
  /// into Frem's persistent storage and activates Image Watermark mode.
  Future<String?> setWatermarkImageFile(String sourcePath) async {
    try {
      final src = File(sourcePath);
      if (!await src.exists()) return null;
      String savedPath = sourcePath;
      try {
        final docDir = await getApplicationDocumentsDirectory();
        final wmDir =
            Directory('${docDir.path}${Platform.pathSeparator}frem_watermark');
        if (!await wmDir.exists()) await wmDir.create(recursive: true);
        final ext = sourcePath.contains('.')
            ? sourcePath.split('.').last.toLowerCase()
            : 'png';
        savedPath =
            '${wmDir.path}${Platform.pathSeparator}wm_${DateTime.now().millisecondsSinceEpoch}.$ext';
        await src.copy(savedPath);
      } catch (_) {}

      state = state.copyWith(
        watermarkEnabled: true,
        watermarkType: WatermarkType.image,
        watermarkImagePath: savedPath,
      );
      await _save((p) async {
        await p.setBool('frem_wm_enabled', true);
        await p.setInt('frem_wm_type', WatermarkType.image.index);
        await p.setString('frem_wm_image_path', savedPath);
      });
      return savedPath;
    } catch (_) {
      return null;
    }
  }

  void clearWatermarkImage() {
    state = state.copyWith(
      clearWatermarkImage: true,
      watermarkType: WatermarkType.text,
    );
    _save((p) async {
      await p.remove('frem_wm_image_path');
      await p.setInt('frem_wm_type', WatermarkType.text.index);
    });
  }

  void setWatermarkOffset(double x, double y) {
    final cx = x.clamp(0.06, 0.94);
    final cy = y.clamp(0.06, 0.94);
    state = state.copyWith(watermarkX: cx, watermarkY: cy);
    _save((p) async {
      await p.setDouble('frem_wm_x', cx);
      await p.setDouble('frem_wm_y', cy);
    });
  }

  void setWatermarkScale(double scale) {
    final s = scale.clamp(0.08, 0.60);
    state = state.copyWith(watermarkScale: s);
    _save((p) => p.setDouble('frem_wm_scale', s));
  }

  void setWatermarkPosition(WatermarkPosition pos) {
    final (x, y) = switch (pos) {
      WatermarkPosition.bottomRight => (0.82, 0.90),
      WatermarkPosition.bottomLeft => (0.18, 0.90),
      WatermarkPosition.bottomCenter => (0.50, 0.90),
      WatermarkPosition.topRight => (0.82, 0.12),
    };
    state = state.copyWith(
      watermarkPosition: pos,
      watermarkX: x,
      watermarkY: y,
    );
    _save((p) async {
      await p.setInt('frem_wm_pos', pos.index);
      await p.setDouble('frem_wm_x', x);
      await p.setDouble('frem_wm_y', y);
    });
  }

  void setWatermarkOpacity(double value) {
    final clamped = value.clamp(0.15, 1.0);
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

  void setCloudflareWorkerUrl(String url) {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    state = state.copyWith(cloudflareWorkerUrl: normalized);
    _save((p) => p.setString('frem_cf_worker_url', normalized));
  }

  void setGeminiApiKey(String key) {
    final trimmed = key.trim();
    state = state.copyWith(geminiApiKey: trimmed);
    _save((p) => p.setString('frem_gemini_api_key', trimmed));
  }

  void setClipDropApiKey(String key) {
    final trimmed = key.trim();
    state = state.copyWith(clipDropApiKey: trimmed);
    _save((p) => p.setString('frem_clipdrop_api_key', trimmed));
  }

  void setRemoveBgApiKey(String key) {
    final trimmed = key.trim();
    state = state.copyWith(removeBgApiKey: trimmed);
    _save((p) => p.setString('frem_removebg_api_key', trimmed));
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
        'frem_wm_type',
        'frem_wm_text',
        'frem_wm_image_path',
        'frem_wm_pos',
        'frem_wm_x',
        'frem_wm_y',
        'frem_wm_scale',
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
