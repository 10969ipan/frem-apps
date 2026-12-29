import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/dng_raw_decoder.dart';
import '../engine/exif_reader.dart';
import '../engine/export_pipeline.dart';
import '../engine/photo_proxy_loader.dart';
import '../models/edit_config.dart';
import '../models/export_options.dart';
import '../models/photo_asset.dart';
import 'app_preferences_provider.dart';

class PhotoLibraryState {
  const PhotoLibraryState({
    required this.photos,
    required this.configs,
    required this.customPresets,
    this.recentPresets = const <RecentPresetUsage>[],
    this.copiedPresetConfig,
    this.copiedPresetName,
    this.lastExportResult,
    this.activeExportOptions = const ExportOptions(),
    this.shareAfterExport = false,
  });

  /// User's real edited/opened studio photos (empty by default — zero dummy templates).
  final List<PhotoAsset> photos;
  final Map<String, EditConfig> configs;
  final List<StudioPreset> customPresets;

  /// Only presets the user has actually applied/used recently (newest-first).
  final List<RecentPresetUsage> recentPresets;

  /// Clipboard preset/edit ready to paste onto multiple selected photos in Gallery.
  final EditConfig? copiedPresetConfig;
  final String? copiedPresetName;

  final ExportResult? lastExportResult;
  final ExportOptions activeExportOptions;
  final bool shareAfterExport;

  bool get hasPhotos => photos.isNotEmpty;
  bool get hasCopiedPreset => copiedPresetConfig != null;

  PhotoAsset? photoById(String id) {
    for (final p in photos) {
      if (p.id == id) return p;
    }
    return null;
  }

  EditConfig configFor(String photoId) =>
      configs[photoId] ??
      const EditConfig(
        preset: PresetAdjustment(presetId: 'natural', intensity: 1.0),
      );

  List<StudioPreset> get allPresets => [
        ...StudioPreset.builtIn,
        ...customPresets,
      ];

  PhotoLibraryState copyWith({
    List<PhotoAsset>? photos,
    Map<String, EditConfig>? configs,
    List<StudioPreset>? customPresets,
    List<RecentPresetUsage>? recentPresets,
    EditConfig? copiedPresetConfig,
    String? copiedPresetName,
    bool clearCopiedPreset = false,
    ExportResult? lastExportResult,
    ExportOptions? activeExportOptions,
    bool? shareAfterExport,
  }) {
    return PhotoLibraryState(
      photos: photos ?? this.photos,
      configs: configs ?? this.configs,
      customPresets: customPresets ?? this.customPresets,
      recentPresets: recentPresets ?? this.recentPresets,
      copiedPresetConfig: clearCopiedPreset
          ? null
          : (copiedPresetConfig ?? this.copiedPresetConfig),
      copiedPresetName: clearCopiedPreset
          ? null
          : (copiedPresetName ?? this.copiedPresetName),
      lastExportResult: lastExportResult ?? this.lastExportResult,
      activeExportOptions: activeExportOptions ?? this.activeExportOptions,
      shareAfterExport: shareAfterExport ?? this.shareAfterExport,
    );
  }
}

class PhotoLibraryController extends Notifier<PhotoLibraryState> {
  final ImagePicker _picker = ImagePicker();

  @override
  PhotoLibraryState build() {
    _hydratePersistedData();
    return const PhotoLibraryState(
      photos: <PhotoAsset>[],
      configs: <String, EditConfig>{},
      customPresets: <StudioPreset>[],
    );
  }

  Future<void> _hydratePersistedData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawConfigs = prefs.getString('frem_saved_configs');
      final rawPresets = prefs.getString('frem_custom_presets');
      final rawRecentPresets = prefs.getString('frem_recent_presets');
      final rawImported = prefs.getString('frem_imported_photos');

      final autoClean30d = prefs.getBool('frem_auto_clean_30d') ?? false;
      final cutoff = DateTime.now().subtract(const Duration(days: 30));

      final nextPhotos = <PhotoAsset>[];
      if (rawImported != null) {
        final list = jsonDecode(rawImported) as List<dynamic>;
        for (final item in list.whereType<Map<String, dynamic>>()) {
          final path = item['filePath'] as String? ?? '';
          final updatedAt =
              DateTime.tryParse(item['updatedAt'] as String? ?? '') ??
                  DateTime.now();
          if (autoClean30d && updatedAt.isBefore(cutoff)) continue;
          if (path.isNotEmpty && await File(path).exists()) {
            nextPhotos.add(
              PhotoAsset(
                id: item['id'] as String? ?? 'import',
                title: item['title'] as String? ?? 'Foto',
                fileName: item['fileName'] as String? ?? 'photo.jpg',
                filePath: path,
                updatedAt: updatedAt,
                isAsset: false,
                isRaw: item['isRaw'] as bool? ?? false,
                isEdited: item['isEdited'] as bool? ?? false,
                hasTransparentBackground:
                    item['hasTransparentBackground'] as bool? ?? false,
                presetLabel: item['presetLabel'] as String? ?? 'Natural',
                exportFormatTag: item['exportFormatTag'] as String? ?? 'JPEG',
                width: (item['width'] as num?)?.toInt() ?? 1080,
                height: (item['height'] as num?)?.toInt() ?? 1440,
                dpi: (item['dpi'] as num?)?.toInt() ?? 300,
                iso: (item['iso'] as num?)?.toInt() ?? 100,
                aperture: item['aperture'] as String? ?? 'f/1.8',
                lensModel: item['lensModel'] as String? ?? 'Camera Lens',
              ),
            );
          }
        }
      }

      final nextConfigs = <String, EditConfig>{};
      if (rawConfigs != null) {
        final decoded = jsonDecode(rawConfigs) as Map<String, dynamic>;
        decoded.forEach((key, value) {
          if (value is Map<String, dynamic>) {
            nextConfigs[key] = EditConfig.fromJson(value);
          }
        });
      }

      var nextPresets = const <StudioPreset>[];
      if (rawPresets != null) {
        final list = jsonDecode(rawPresets) as List<dynamic>;
        nextPresets = list
            .whereType<Map<String, dynamic>>()
            .map(StudioPreset.fromJson)
            .toList();
      }

      var nextRecentPresets = const <RecentPresetUsage>[];
      if (rawRecentPresets != null) {
        final list = jsonDecode(rawRecentPresets) as List<dynamic>;
        nextRecentPresets = list
            .whereType<Map<String, dynamic>>()
            .map(RecentPresetUsage.fromJson)
            .toList();
      }

      state = state.copyWith(
        photos: nextPhotos,
        configs: nextConfigs,
        customPresets: nextPresets,
        recentPresets: nextRecentPresets,
      );
    } catch (_) {}
  }

  Future<void> _persistConfigs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serialized = state.configs.map((k, v) => MapEntry(k, v.toJson()));
      await prefs.setString('frem_saved_configs', jsonEncode(serialized));
    } catch (_) {}
  }

  Future<void> _persistCustomPresets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serialized = state.customPresets.map((p) => p.toJson()).toList();
      await prefs.setString('frem_custom_presets', jsonEncode(serialized));
    } catch (_) {}
  }

  Future<void> _persistRecentPresets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serialized = state.recentPresets.map((r) => r.toJson()).toList();
      await prefs.setString('frem_recent_presets', jsonEncode(serialized));
    } catch (_) {}
  }

  Future<void> _persistPhotos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final items = state.photos
          .where((p) => !p.isAsset)
          .map(
            (p) => {
              'id': p.id,
              'title': p.title,
              'fileName': p.fileName,
              'filePath': p.filePath,
              'updatedAt': p.updatedAt.toIso8601String(),
              'isRaw': p.isRaw,
              'isEdited': p.isEdited,
              'hasTransparentBackground': p.hasTransparentBackground,
              'presetLabel': p.presetLabel,
              'exportFormatTag': p.exportFormatTag,
              'width': p.width,
              'height': p.height,
              'dpi': p.dpi,
              'iso': p.iso,
              'aperture': p.aperture,
              'lensModel': p.lensModel,
            },
          )
          .toList();
      await prefs.setString('frem_imported_photos', jsonEncode(items));
    } catch (_) {}
  }

  /// Registers a resolved device gallery photo into the studio library (or moves it to top).
  PhotoAsset registerDevicePhoto(PhotoAsset asset) {
    final existing = state.photoById(asset.id);
    if (existing != null) {
      final reordered = [
        existing,
        ...state.photos.where((p) => p.id != asset.id),
      ];
      state = state.copyWith(photos: reordered);
      return existing;
    }

    final defaultCfg = const EditConfig(
      preset: PresetAdjustment(presetId: 'natural', intensity: 1.0),
    );
    state = state.copyWith(
      photos: [asset, ...state.photos],
      configs: {...state.configs, asset.id: defaultCfg},
    );
    _persistPhotos();
    _persistConfigs();
    return asset;
  }

  Future<PhotoAsset?> importFromGallery() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return null;

      final bytes = await picked.readAsBytes();
      final displayBytes = DngRawDecoder.extractDisplayableBytes(bytes);
      final exif = await FremExifReader.readFromBytes(
        bytes,
        fileName: picked.name,
      );

      var realW = 1080;
      var realH = 1440;
      try {
        final desc = await ui.ImageDescriptor.encoded(
          await ui.ImmutableBuffer.fromUint8List(displayBytes),
        );
        realW = desc.width;
        realH = desc.height;
        desc.dispose();
      } catch (_) {}

      final id = 'import-${DateTime.now().millisecondsSinceEpoch}';
      final lower = picked.name.toLowerCase();
      final isRaw = exif.isDng || lower.endsWith('.dng') || lower.endsWith('.raw');
      final asset = PhotoAsset(
        id: id,
        title: picked.name.replaceAll(RegExp(r'\.[^.]+$'), ''),
        fileName: picked.name,
        filePath: picked.path,
        updatedAt: DateTime.now(),
        isAsset: false,
        isRaw: isRaw,
        exportFormatTag: isRaw
            ? 'DNG RAW'
            : (lower.endsWith('.png') ? 'PNG Transparan' : 'JPEG'),
        width: realW,
        height: realH,
        dpi: exif.dpi,
        iso: exif.iso,
        aperture: exif.aperture,
        lensModel: exif.lensModel,
      );

      final initialConfig = EditConfig(
        color: ColorAdjustment(
          temperatureK: exif.estimatedKelvin ?? 5400,
        ),
        preset: const PresetAdjustment(presetId: 'natural', intensity: 1.0),
      );

      state = state.copyWith(
        photos: [asset, ...state.photos],
        configs: {...state.configs, id: initialConfig},
      );
      await _persistPhotos();
      await _persistConfigs();
      return asset;
    } catch (_) {
      return null;
    }
  }

  void savePhotoConfig(
    String photoId,
    EditConfig config, {
    bool persist = true,
  }) {
    final nextConfigs = {...state.configs, photoId: config};
    final presetName = state.allPresets
        .where((p) => p.id == config.preset.presetId)
        .map((p) => p.name)
        .firstOrNull;
    final nextPhotos = state.photos.map((p) {
      if (p.id != photoId) return p;
      return p.copyWith(
        isEdited: true,
        updatedAt: DateTime.now(),
        presetLabel: presetName ?? p.presetLabel,
        hasTransparentBackground:
            config.backgroundRemoval.mode == BackgroundReplacementMode.transparent,
      );
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    state = state.copyWith(photos: nextPhotos, configs: nextConfigs);
    if (presetName != null && config.preset.presetId != 'natural') {
      recordPresetUsage(
        presetId: config.preset.presetId,
        name: presetName,
        shaderIndex: config.preset.resolvedShaderIndex,
        config: config,
      );
    }
    if (persist) {
      _persistConfigs();
      _persistPhotos();
    }
  }

  /// Tracks a recently-used preset (newest-first, max 10 entries) for the Edit Hub.
  void recordPresetUsage({
    required String presetId,
    required String name,
    required int shaderIndex,
    required EditConfig config,
  }) {
    final entry = RecentPresetUsage(
      presetId: presetId,
      name: name,
      shaderIndex: shaderIndex,
      config: config,
      usedAt: DateTime.now(),
    );
    final deduped = [
      entry,
      ...state.recentPresets.where((r) => r.presetId != presetId),
    ].take(10).toList();
    state = state.copyWith(recentPresets: deduped);
    _persistRecentPresets();
  }

  /// Copies an [EditConfig] (strip photo-specific crop/brush strokes so paste is clean!)
  /// into the global preset clipboard for multi-photo pasting in Gallery/Batch Edit.
  void copyPresetToClipboard(EditConfig source, {required String label}) {
    final portable = source.copyWith(
      crop: const CropAdjustment(),
      showOriginal: false,
      backgroundRemoval: source.backgroundRemoval.copyWith(
        brushStrokes: const <MaskBrushStroke>[],
      ),
    );
    state = state.copyWith(
      copiedPresetConfig: portable,
      copiedPresetName: label,
    );
  }

  void clearCopiedPreset() {
    state = state.copyWith(clearCopiedPreset: true);
  }

  StudioPreset saveCustomPreset(String name, EditConfig config) {
    final id = 'custom-${DateTime.now().millisecondsSinceEpoch}';
    final resolvedShader = config.preset.resolvedShaderIndex;
    final normalizedConfig = config.copyWith(
      preset: config.preset.copyWith(
        presetId: id,
        shaderIndex: resolvedShader,
      ),
    );
    final preset = StudioPreset(
      id: id,
      name: name.trim().isEmpty
          ? 'Kustom ${state.customPresets.length + 1}'
          : name.trim(),
      category: PresetCategory.custom,
      shaderIndex: resolvedShader,
      customConfig: normalizedConfig,
    );
    state = state.copyWith(customPresets: [...state.customPresets, preset]);
    _persistCustomPresets();
    return preset;
  }

  void renameCustomPreset(String presetId, String newName) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final next = state.customPresets.map((p) {
      if (p.id != presetId) return p;
      return StudioPreset(
        id: p.id,
        name: trimmed,
        category: p.category,
        shaderIndex: p.shaderIndex,
        customConfig: p.customConfig,
      );
    }).toList();
    state = state.copyWith(customPresets: next);
    _persistCustomPresets();
  }

  void deleteCustomPreset(String presetId) {
    final removed = state.customPresets
        .where((p) => p.id == presetId)
        .firstOrNull;
    final next = state.customPresets.where((p) => p.id != presetId).toList();
    final nextRecent =
        state.recentPresets.where((r) => r.presetId != presetId).toList();
    final shouldClearClip =
        removed != null && state.copiedPresetName == removed.name;
    state = state.copyWith(
      customPresets: next,
      recentPresets: nextRecent,
      clearCopiedPreset: shouldClearClip,
    );
    _persistCustomPresets();
    _persistRecentPresets();
  }

  /// Exports all custom presets as a portable JSON backup string (`.frempreset.json`).
  String exportCustomPresetsJson() {
    final payload = {
      'format': 'frem_presets_v1',
      'exportedAt': DateTime.now().toIso8601String(),
      'presets': state.customPresets.map((p) => p.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Imports custom presets from a JSON backup string, returning how many were added.
  int importCustomPresetsJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    List<dynamic> rawList;
    if (decoded is Map<String, dynamic> && decoded['presets'] is List) {
      rawList = decoded['presets'] as List<dynamic>;
    } else if (decoded is List) {
      rawList = decoded;
    } else {
      throw const FormatException('Format JSON preset tidak valid.');
    }

    final existingIds = state.customPresets.map((p) => p.id).toSet();
    final existingNames =
        state.customPresets.map((p) => p.name.toLowerCase()).toSet();
    final added = <StudioPreset>[];

    for (final item in rawList.whereType<Map<String, dynamic>>()) {
      final parsed = StudioPreset.fromJson(item);
      if (existingIds.contains(parsed.id) ||
          existingNames.contains(parsed.name.toLowerCase())) {
        continue;
      }
      final normalized = StudioPreset(
        id: parsed.id.startsWith('custom-')
            ? parsed.id
            : 'custom-${DateTime.now().millisecondsSinceEpoch}-${added.length}',
        name: parsed.name,
        category: PresetCategory.custom,
        shaderIndex: parsed.shaderIndex,
        customConfig: parsed.customConfig ??
            EditConfig(
              preset: PresetAdjustment(
                presetId: parsed.id,
                shaderIndex: parsed.shaderIndex,
              ),
            ),
      );
      added.add(normalized);
      existingIds.add(normalized.id);
      existingNames.add(normalized.name.toLowerCase());
    }

    if (added.isNotEmpty) {
      state = state.copyWith(
        customPresets: [...state.customPresets, ...added],
      );
      _persistCustomPresets();
    }
    return added.length;
  }

  /// Purges local edit history & configs older than [days] (or all when `days == 0`).
  Future<int> purgeEditHistory({int olderThanDays = 0}) async {
    final cutoff = olderThanDays > 0
        ? DateTime.now().subtract(Duration(days: olderThanDays))
        : null;
    final kept = cutoff == null
        ? <PhotoAsset>[]
        : state.photos.where((p) => !p.updatedAt.isBefore(cutoff)).toList();
    final removedCount = state.photos.length - kept.length;
    final keptIds = kept.map((p) => p.id).toSet();
    final nextConfigs = Map<String, EditConfig>.fromEntries(
      state.configs.entries.where((e) => keptIds.contains(e.key)),
    );
    state = state.copyWith(
      photos: kept,
      configs: nextConfigs,
    );
    await _persistPhotos();
    await _persistConfigs();
    return removedCount;
  }

  void batchApplyConfig(
    Set<String> photoIds,
    EditConfig sourceConfig, {
    bool adaptRawTone = false,
    String? presetLabel,
  }) {
    final resolvedLabel = presetLabel ??
        state.allPresets
            .where((p) => p.id == sourceConfig.preset.presetId)
            .map((p) => p.name)
            .firstOrNull;
    final nextConfigs = Map<String, EditConfig>.from(state.configs);
    for (final id in photoIds) {
      final photo = state.photoById(id);
      var applied = sourceConfig.copyWith(
        crop: nextConfigs[id]?.crop ?? const CropAdjustment(),
      );
      if (adaptRawTone && photo != null && photo.isRaw) {
        // Phase 2 RAW profile adaptation: protect highlight headroom & align tone
        applied = applied.copyWith(
          light: applied.light.copyWith(
            highlights: applied.light.highlights.clamp(-45.0, -12.0),
            shadows: (applied.light.shadows + 8.0).clamp(-100.0, 100.0),
          ),
        );
      }
      nextConfigs[id] = applied;
    }
    final nextPhotos = state.photos.map((p) {
      if (!photoIds.contains(p.id)) return p;
      return p.copyWith(
        isEdited: true,
        presetLabel: resolvedLabel ?? p.presetLabel,
        updatedAt: DateTime.now(),
      );
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    state = state.copyWith(photos: nextPhotos, configs: nextConfigs);
    _persistConfigs();
    _persistPhotos();
  }

  void batchRemoveBackground(Set<String> photoIds) {
    final nextConfigs = Map<String, EditConfig>.from(state.configs);
    for (final id in photoIds) {
      final current = nextConfigs[id] ?? const EditConfig();
      nextConfigs[id] = current.copyWith(
        backgroundRemoval: current.backgroundRemoval.copyWith(
          mode: BackgroundReplacementMode.transparent,
        ),
      );
    }
    final nextPhotos = state.photos.map((p) {
      if (!photoIds.contains(p.id)) return p;
      return p.copyWith(
        isEdited: true,
        hasTransparentBackground: true,
        exportFormatTag: 'PNG Transparan',
        updatedAt: DateTime.now(),
      );
    }).toList();
    state = state.copyWith(photos: nextPhotos, configs: nextConfigs);
    _persistConfigs();
    _persistPhotos();
  }

  void setActiveExportOptions(
    ExportOptions options, {
    bool shareAfterExport = false,
  }) {
    state = state.copyWith(
      activeExportOptions: options,
      shareAfterExport: shareAfterExport,
    );
  }

  void setLastExportResult(ExportResult result) {
    state = state.copyWith(lastExportResult: result);
  }
}

final photoLibraryProvider =
    NotifierProvider<PhotoLibraryController, PhotoLibraryState>(
  PhotoLibraryController.new,
);

final photoProxyLoaderProvider = Provider<PhotoProxyLoader>((ref) {
  final lowRam = ref.watch(
    appPreferencesProvider.select((p) => p.lowRamPreviewMode),
  );
  final loader = PhotoProxyLoader(
    maxPreviewEdgePx: lowRam ? 720 : 1080,
    maxCachedProxies: 1,
  );
  ref.onDispose(loader.clear);
  return loader;
});
