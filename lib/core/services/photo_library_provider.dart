import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/export_pipeline.dart';
import '../engine/photo_proxy_loader.dart';
import '../models/edit_config.dart';
import '../models/export_options.dart';
import '../models/photo_asset.dart';

class PhotoLibraryState {
  const PhotoLibraryState({
    required this.photos,
    required this.configs,
    required this.customPresets,
    this.lastExportResult,
    this.activeExportOptions = const ExportOptions(),
    this.shareAfterExport = false,
  });

  final List<PhotoAsset> photos;
  final Map<String, EditConfig> configs;
  final List<StudioPreset> customPresets;
  final ExportResult? lastExportResult;
  final ExportOptions activeExportOptions;
  final bool shareAfterExport;

  PhotoAsset photoById(String id) {
    for (final p in photos) {
      if (p.id == id) return p;
    }
    return photos.first;
  }

  EditConfig configFor(String photoId) =>
      configs[photoId] ?? const EditConfig();

  List<StudioPreset> get allPresets => [
        ...StudioPreset.builtIn,
        ...customPresets,
      ];

  PhotoLibraryState copyWith({
    List<PhotoAsset>? photos,
    Map<String, EditConfig>? configs,
    List<StudioPreset>? customPresets,
    ExportResult? lastExportResult,
    ExportOptions? activeExportOptions,
    bool? shareAfterExport,
  }) {
    return PhotoLibraryState(
      photos: photos ?? this.photos,
      configs: configs ?? this.configs,
      customPresets: customPresets ?? this.customPresets,
      lastExportResult: lastExportResult ?? this.lastExportResult,
      activeExportOptions: activeExportOptions ?? this.activeExportOptions,
      shareAfterExport: shareAfterExport ?? this.shareAfterExport,
    );
  }
}

class PhotoLibraryController extends Notifier<PhotoLibraryState> {
  final ImagePicker _picker = ImagePicker();

  static final List<PhotoAsset> _seedPhotos = [
    PhotoAsset(
      id: 'frem-0042',
      title: 'FREM_2026_0042.DNG',
      fileName: 'FREM_2026_0042.DNG',
      filePath: 'assets/samples/mountain_ridge.jpg',
      updatedAt: DateTime(2026, 12, 29, 4, 55),
      isRaw: true,
      isEdited: true,
      presetLabel: 'Filmic',
      exportFormatTag: 'DNG RAW',
      width: 896,
      height: 1200,
      iso: 100,
      aperture: 'f/2.8',
      lensModel: 'FE 35mm f/1.4 GM',
    ),
    PhotoAsset(
      id: 'frem-0041',
      title: 'Studio Portrait',
      fileName: 'FREM_2026_0041.png',
      filePath: 'assets/samples/studio_portrait.jpg',
      updatedAt: DateTime(2026, 12, 29, 2, 10),
      isEdited: true,
      hasTransparentBackground: true,
      presetLabel: 'Natural',
      exportFormatTag: 'PNG Transparan',
      width: 896,
      height: 1200,
      iso: 100,
      aperture: 'f/2.0',
      lensModel: 'FE 50mm f/1.2 GM',
    ),
    PhotoAsset(
      id: 'frem-0039',
      title: 'Volcanic Noir',
      fileName: 'FREM_2026_0039.jpg',
      filePath: 'assets/samples/mountain_ridge.jpg',
      updatedAt: DateTime(2026, 12, 28, 19, 30),
      isEdited: true,
      presetLabel: 'Noir',
      exportFormatTag: 'JPEG',
      width: 896,
      height: 1200,
      iso: 200,
      aperture: 'f/4.0',
      lensModel: 'FE 24mm f/1.4 GM',
    ),
    PhotoAsset(
      id: 'frem-0038',
      title: 'Editorial Mono',
      fileName: 'FREM_2026_0038.webp',
      filePath: 'assets/samples/studio_portrait.jpg',
      updatedAt: DateTime(2026, 12, 27, 16, 45),
      isEdited: true,
      presetLabel: 'Nordic',
      exportFormatTag: 'WebP',
      width: 896,
      height: 1200,
      iso: 160,
      aperture: 'f/2.8',
      lensModel: 'FE 85mm f/1.4 GM',
    ),
    PhotoAsset(
      id: 'frem-0037',
      title: 'Nordic Ridge',
      fileName: 'FREM_2026_0037.DNG',
      filePath: 'assets/samples/mountain_ridge.jpg',
      updatedAt: DateTime(2026, 12, 27, 9, 15),
      isRaw: true,
      isEdited: false,
      presetLabel: 'Nordic',
      exportFormatTag: 'DNG RAW',
      width: 896,
      height: 1200,
      iso: 100,
      aperture: 'f/5.6',
      lensModel: 'FE 35mm f/1.4 GM',
    ),
  ];

  static final Map<String, EditConfig> _seedConfigs = {
    'frem-0042': const EditConfig(
      light: LightAdjustment(
        exposureEv: 0.35,
        contrast: 14,
        highlights: -28,
        shadows: 32,
      ),
      color: ColorAdjustment(temperatureK: 5400, vibrance: 18),
      preset: PresetAdjustment(presetId: 'filmic', intensity: 0.80),
    ),
    'frem-0041': const EditConfig(
      preset: PresetAdjustment(presetId: 'natural', intensity: 1.0),
    ),
    'frem-0039': const EditConfig(
      light: LightAdjustment(contrast: 22),
      preset: PresetAdjustment(presetId: 'noir', intensity: 0.95),
    ),
    'frem-0038': const EditConfig(
      preset: PresetAdjustment(presetId: 'nordic', intensity: 0.85),
    ),
  };

  @override
  PhotoLibraryState build() {
    _hydratePersistedData();
    return PhotoLibraryState(
      photos: _seedPhotos,
      configs: Map<String, EditConfig>.from(_seedConfigs),
      customPresets: const <StudioPreset>[],
    );
  }

  Future<void> _hydratePersistedData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawConfigs = prefs.getString('frem_saved_configs');
      final rawPresets = prefs.getString('frem_custom_presets');
      final rawImported = prefs.getString('frem_imported_photos');

      final nextPhotos = <PhotoAsset>[];
      if (rawImported != null) {
        final list = jsonDecode(rawImported) as List<dynamic>;
        for (final item in list.whereType<Map<String, dynamic>>()) {
          final path = item['filePath'] as String? ?? '';
          if (path.isNotEmpty && await File(path).exists()) {
            nextPhotos.add(
              PhotoAsset(
                id: item['id'] as String? ?? 'import',
                title: item['title'] as String? ?? 'Foto',
                fileName: item['fileName'] as String? ?? 'photo.jpg',
                filePath: path,
                updatedAt: DateTime.tryParse(item['updatedAt'] as String? ?? '') ??
                    DateTime.now(),
                isAsset: false,
                isRaw: item['isRaw'] as bool? ?? false,
                isEdited: item['isEdited'] as bool? ?? false,
                hasTransparentBackground:
                    item['hasTransparentBackground'] as bool? ?? false,
                presetLabel: item['presetLabel'] as String? ?? 'Natural',
                exportFormatTag: item['exportFormatTag'] as String? ?? 'JPEG',
                width: (item['width'] as num?)?.toInt() ?? 1080,
                height: (item['height'] as num?)?.toInt() ?? 1440,
              ),
            );
          }
        }
      }
      nextPhotos.addAll(_seedPhotos);

      final nextConfigs = Map<String, EditConfig>.from(state.configs);
      if (rawConfigs != null) {
        final decoded = jsonDecode(rawConfigs) as Map<String, dynamic>;
        decoded.forEach((key, value) {
          if (value is Map<String, dynamic>) {
            nextConfigs[key] = EditConfig.fromJson(value);
          }
        });
      }

      var nextPresets = state.customPresets;
      if (rawPresets != null) {
        final list = jsonDecode(rawPresets) as List<dynamic>;
        nextPresets = list
            .whereType<Map<String, dynamic>>()
            .map(StudioPreset.fromJson)
            .toList();
      }

      state = state.copyWith(
        photos: nextPhotos,
        configs: nextConfigs,
        customPresets: nextPresets,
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

  Future<void> _persistImportedPhotos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final imported = state.photos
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
            },
          )
          .toList();
      await prefs.setString('frem_imported_photos', jsonEncode(imported));
    } catch (_) {}
  }

  Future<PhotoAsset?> importFromGallery() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return null;

      var realW = 1080;
      var realH = 1440;
      try {
        final bytes = await picked.readAsBytes();
        final desc = await ui.ImageDescriptor.encoded(
          await ui.ImmutableBuffer.fromUint8List(bytes),
        );
        realW = desc.width;
        realH = desc.height;
        desc.dispose();
      } catch (_) {}

      final id = 'import-${DateTime.now().millisecondsSinceEpoch}';
      final lower = picked.name.toLowerCase();
      final asset = PhotoAsset(
        id: id,
        title: picked.name.replaceAll(RegExp(r'\.[^.]+$'), ''),
        fileName: picked.name,
        filePath: picked.path,
        updatedAt: DateTime.now(),
        isAsset: false,
        isRaw: lower.endsWith('.dng') || lower.endsWith('.raw'),
        exportFormatTag: lower.endsWith('.png') ? 'PNG Transparan' : 'JPEG',
        width: realW,
        height: realH,
      );
      state = state.copyWith(
        photos: [asset, ...state.photos],
        configs: {
          ...state.configs,
          id: const EditConfig(
            preset: PresetAdjustment(presetId: 'natural', intensity: 1.0),
          ),
        },
      );
      await _persistImportedPhotos();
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
    }).toList();

    state = state.copyWith(photos: nextPhotos, configs: nextConfigs);
    if (persist) {
      _persistConfigs();
      _persistImportedPhotos();
    }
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

  void batchApplyConfig(
    Set<String> photoIds,
    EditConfig sourceConfig, {
    bool adaptRawTone = false,
  }) {
    final nextConfigs = Map<String, EditConfig>.from(state.configs);
    for (final id in photoIds) {
      final photo = state.photoById(id);
      var applied = sourceConfig;
      if (adaptRawTone && photo.isRaw) {
        // Gentle RAW highlight protection + exposure normalization
        applied = applied.copyWith(
          light: applied.light.copyWith(
            highlights: applied.light.highlights.clamp(-45.0, -10.0),
          ),
        );
      }
      nextConfigs[id] = applied;
    }
    final nextPhotos = state.photos.map((p) {
      if (!photoIds.contains(p.id)) return p;
      return p.copyWith(isEdited: true, updatedAt: DateTime.now());
    }).toList();
    state = state.copyWith(photos: nextPhotos, configs: nextConfigs);
    _persistConfigs();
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
  final loader = PhotoProxyLoader();
  ref.onDispose(loader.clear);
  return loader;
});
