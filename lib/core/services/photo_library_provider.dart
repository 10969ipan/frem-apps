import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/dng_raw_decoder.dart';
import '../engine/exif_reader.dart';
import '../engine/export_pipeline.dart';
import '../engine/lightroom_xmp_codec.dart';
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
    this.snapshots = const <String, List<EditSnapshot>>{},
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

  /// Named non-destructive edit versions / snapshots per photo ID.
  final Map<String, List<EditSnapshot>> snapshots;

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

  List<EditSnapshot> snapshotsFor(String photoId) =>
      snapshots[photoId] ?? const <EditSnapshot>[];

  List<StudioPreset> get allPresets => [
        ...StudioPreset.builtIn,
        ...customPresets,
      ];

  PhotoLibraryState copyWith({
    List<PhotoAsset>? photos,
    Map<String, EditConfig>? configs,
    List<StudioPreset>? customPresets,
    List<RecentPresetUsage>? recentPresets,
    Map<String, List<EditSnapshot>>? snapshots,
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
      snapshots: snapshots ?? this.snapshots,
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
      final rawSnapshots = prefs.getString('frem_edit_snapshots');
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

      final nextSnapshots = <String, List<EditSnapshot>>{};
      if (rawSnapshots != null) {
        final decoded = jsonDecode(rawSnapshots) as Map<String, dynamic>;
        decoded.forEach((key, value) {
          if (value is List) {
            nextSnapshots[key] = value
                .whereType<Map<String, dynamic>>()
                .map(EditSnapshot.fromJson)
                .toList();
          }
        });
      }

      // Imports can finish while the stored files are still being checked.
      final activeIds = state.photos.map((p) => p.id).toSet();
      state = state.copyWith(
        photos: [
          ...state.photos,
          ...nextPhotos.where((p) => !activeIds.contains(p.id)),
        ],
        configs: {...nextConfigs, ...state.configs},
        customPresets: nextPresets,
        recentPresets: nextRecentPresets,
        snapshots: nextSnapshots,
      );
    } catch (_) {}
  }

  Future<void> _persistSnapshots() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serialized = state.snapshots.map(
        (k, list) => MapEntry(k, list.map((s) => s.toJson()).toList()),
      );
      await prefs.setString('frem_edit_snapshots', jsonEncode(serialized));
    } catch (_) {}
  }

  /// Saves a named non-destructive edit version (Snapshot) for [photoId] without duplicating image files.
  EditSnapshot saveEditSnapshot(
    String photoId,
    String name,
    EditConfig config,
  ) {
    final cleanName = name.trim().isEmpty ? 'Versi Baru' : name.trim();
    final snap = EditSnapshot(
      id: 'snap-${DateTime.now().microsecondsSinceEpoch}',
      name: cleanName,
      createdAt: DateTime.now(),
      config: config.copyWith(showOriginal: false),
    );
    final existing = state.snapshotsFor(photoId);
    final nextMap = Map<String, List<EditSnapshot>>.from(state.snapshots);
    nextMap[photoId] = [snap, ...existing].take(20).toList();
    state = state.copyWith(snapshots: nextMap);
    _persistSnapshots();
    return snap;
  }

  void deleteEditSnapshot(String photoId, String snapshotId) {
    final existing = state.snapshotsFor(photoId);
    final nextList = existing.where((s) => s.id != snapshotId).toList();
    final nextMap = Map<String, List<EditSnapshot>>.from(state.snapshots);
    if (nextList.isEmpty) {
      nextMap.remove(photoId);
    } else {
      nextMap[photoId] = nextList;
    }
    state = state.copyWith(snapshots: nextMap);
    _persistSnapshots();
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

  /// Copies [sourcePath] into Frem's private Studio working folder so the edited
  /// Studio copy and the original RAW/Gallery photo are 2 completely separate files.
  /// Deleting the Studio copy NEVER touches the original file in the device gallery.
  Future<String> _copyIntoStudioFolder(String sourcePath, String fileName) async {
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final studioDir =
          Directory('${docDir.path}${Platform.pathSeparator}frem_studio_copies');
      if (!await studioDir.exists()) {
        await studioDir.create(recursive: true);
      }
      final safeName =
          fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final destPath =
          '${studioDir.path}${Platform.pathSeparator}studio_${stamp}_$safeName';
      await File(sourcePath).copy(destPath);
      return destPath;
    } catch (_) {
      return sourcePath;
    }
  }

  /// Imports a device gallery [PhotoAsset] into Frem Studio as an independent copy
  /// (separate from the original RAW/Gallery file) with optional initial [EditConfig].
  Future<PhotoAsset> importDevicePhotoAsStudioCopy(
    PhotoAsset source, {
    EditConfig? initialConfig,
    String? presetLabel,
  }) async {
    final copiedPath =
        await _copyIntoStudioFolder(source.filePath, source.fileName);
    final studioId = 'studio-${DateTime.now().microsecondsSinceEpoch}';
    final cfg = (initialConfig ??
            const EditConfig(
              preset: PresetAdjustment(presetId: 'natural', intensity: 1.0),
            ))
        .copyWith(crop: const CropAdjustment(), showOriginal: false);
    final studioAsset = source.copyWith(
      id: studioId,
      filePath: copiedPath,
      updatedAt: DateTime.now(),
      isEdited: initialConfig != null,
      presetLabel: presetLabel ?? source.presetLabel,
    );

    state = state.copyWith(
      photos: [studioAsset, ...state.photos],
      configs: {...state.configs, studioId: cfg},
    );
    await _persistPhotos();
    await _persistConfigs();
    return studioAsset;
  }

  /// Deletes selected Studio copies from Frem's Edited list & internal copy folder
  /// WITHOUT ever deleting or modifying the original RAW/photo in the device gallery.
  Future<int> deleteStudioPhotos(Set<String> photoIds) async {
    if (photoIds.isEmpty) return 0;
    final toRemove = state.photos.where((p) => photoIds.contains(p.id)).toList();
    for (final p in toRemove) {
      try {
        if (p.filePath.contains('frem_studio_copies')) {
          final f = File(p.filePath);
          if (await f.exists()) {
            await f.delete();
          }
        }
      } catch (_) {}
    }

    final keptPhotos =
        state.photos.where((p) => !photoIds.contains(p.id)).toList();
    final nextConfigs = Map<String, EditConfig>.from(state.configs)
      ..removeWhere((k, _) => photoIds.contains(k));
    state = state.copyWith(photos: keptPhotos, configs: nextConfigs);
    await _persistPhotos();
    await _persistConfigs();
    return toRemove.length;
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
      return await _importFile(picked);
    } catch (_) {
      return null;
    }
  }

  Future<PhotoAsset?> importCameraPhoto(String path) async {
    final photo = await _importFile(XFile(path), camera: true);
    if (photo != null && photo.filePath != path) {
      try {
        await File(path).delete();
      } on FileSystemException {
        // The source is a temporary copy in the Android cache.
      }
    }
    return photo;
  }

  Future<PhotoAsset?> _importFile(XFile picked, {bool camera = false}) async {
    try {
      final bytes = camera ? null : await picked.readAsBytes();
      final exif = bytes == null
          ? await FremExifReader.readFromFile(picked.path)
          : await FremExifReader.readFromBytes(bytes, fileName: picked.name);

      var realW = 1080;
      var realH = 1440;
      try {
        final buffer = bytes == null
            ? await ui.ImmutableBuffer.fromFilePath(picked.path)
            : await ui.ImmutableBuffer.fromUint8List(
                DngRawDecoder.extractDisplayableBytes(bytes),
              );
        try {
          final desc = await ui.ImageDescriptor.encoded(buffer);
          realW = desc.width;
          realH = desc.height;
          desc.dispose();
        } finally {
          buffer.dispose();
        }
      } catch (_) {}

      final id = 'studio-${DateTime.now().millisecondsSinceEpoch}';
      final copiedPath = await _copyIntoStudioFolder(picked.path, picked.name);
      if (camera && copiedPath == picked.path) return null;
      final lower = picked.name.toLowerCase();
      final isRaw = exif.isDng || lower.endsWith('.dng') || lower.endsWith('.raw');
      final asset = PhotoAsset(
        id: id,
        title: picked.name.replaceAll(RegExp(r'\.[^.]+$'), ''),
        fileName: picked.name,
        filePath: copiedPath,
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
      config: config.copyWith(layers: const []),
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
      layers: const [],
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
    final id =
        'custom-${DateTime.now().microsecondsSinceEpoch}-${state.customPresets.length}';
    final resolvedShader = config.preset.resolvedShaderIndex;
    final normalizedConfig = config.copyWith(
      layers: const [],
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

  /// Exports selected (or all) custom presets as a portable JSON backup string.
  String exportCustomPresetsJson({Set<String>? onlyIds}) {
    final chosen = (onlyIds == null || onlyIds.isEmpty)
        ? state.customPresets
        : state.customPresets.where((p) => onlyIds.contains(p.id)).toList();
    final payload = {
      'format': 'frem_presets_v1',
      'exportedAt': DateTime.now().toIso8601String(),
      'presets': chosen.map((p) => p.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Exports a single preset to standard Adobe Lightroom `.xmp` format.
  String exportPresetToLightroomXmp(StudioPreset preset) =>
      LightroomXmpPresetCodec.exportPresetToXmp(preset);

  /// Imports presets from either a Frem `.json` backup OR an Adobe Lightroom `.xmp` file.
  int importPresetFileContent({
    required String content,
    String? fileName,
  }) {
    final trimmed = content.trim();
    final lowerName = (fileName ?? '').toLowerCase();
    if (lowerName.endsWith('.xmp') ||
        trimmed.startsWith('<') ||
        trimmed.contains('x:xmpmeta') ||
        trimmed.contains('crs:Exposure2012')) {
      final parsed = LightroomXmpPresetCodec.parseXmpToPreset(
        trimmed,
        fallbackName: fileName,
      );
      final existingNames =
          state.customPresets.map((p) => p.name.toLowerCase()).toSet();
      if (existingNames.contains(parsed.name.toLowerCase())) {
        return 0;
      }
      state = state.copyWith(customPresets: [...state.customPresets, parsed]);
      _persistCustomPresets();
      return 1;
    }
    return importCustomPresetsJson(trimmed);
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
        layers: nextConfigs[id]?.layers ?? const [],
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

class _PreviewObserver with WidgetsBindingObserver {
  _PreviewObserver(this.loader);
  final PhotoProxyLoader loader;

  @override
  void didHaveMemoryPressure() => loader.reduceMemory();
}

final photoProxyLoaderProvider = Provider<PhotoProxyLoader>((ref) {
  final lowRam = ref.watch(
    appPreferencesProvider.select((p) => p.lowRamPreviewMode),
  );
  final loader = PhotoProxyLoader(
    maxPreviewEdgePx: lowRam ? 720 : 1080,
    maxCachedProxies: 1,
  );
  final observer = _PreviewObserver(loader);
  WidgetsBinding.instance.addObserver(observer);
  ref.onDispose(() {
    WidgetsBinding.instance.removeObserver(observer);
    loader.clear();
  });
  return loader;
});
