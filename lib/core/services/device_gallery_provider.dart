import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';

import '../engine/exif_reader.dart';
import '../models/photo_asset.dart';
import 'android_gallery.dart';

enum GalleryAccessStatus { loading, authorized, denied, unavailable }

class DeviceAlbumInfo {
  const DeviceAlbumInfo({
    required this.entity,
    required this.name,
    required this.count,
    this.coverAsset,
  });

  final AssetPathEntity entity;
  final String name;
  final int count;

  /// Latest photo inside this album used as the album cover thumbnail.
  final AssetEntity? coverAsset;

  String get id => entity.id;
}

class DeviceGalleryState {
  const DeviceGalleryState({
    this.status = GalleryAccessStatus.loading,
    this.albums = const <DeviceAlbumInfo>[],
    this.selectedAlbumId,
    this.assets = const <AssetEntity>[],
    this.hasMore = false,
    this.isLoadingMore = false,
    this.isSwitchingAlbum = false,
  });

  final GalleryAccessStatus status;
  final List<DeviceAlbumInfo> albums;
  final String? selectedAlbumId;
  final List<AssetEntity> assets;
  final bool hasMore;
  final bool isLoadingMore;
  final bool isSwitchingAlbum;

  DeviceAlbumInfo? get selectedAlbum {
    for (final a in albums) {
      if (a.id == selectedAlbumId) return a;
    }
    return albums.firstOrNull;
  }

  DeviceGalleryState copyWith({
    GalleryAccessStatus? status,
    List<DeviceAlbumInfo>? albums,
    String? selectedAlbumId,
    List<AssetEntity>? assets,
    bool? hasMore,
    bool? isLoadingMore,
    bool? isSwitchingAlbum,
  }) {
    return DeviceGalleryState(
      status: status ?? this.status,
      albums: albums ?? this.albums,
      selectedAlbumId: selectedAlbumId ?? this.selectedAlbumId,
      assets: assets ?? this.assets,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isSwitchingAlbum: isSwitchingAlbum ?? this.isSwitchingAlbum,
    );
  }
}

/// Real Android MediaStore / iOS PhotoKit gallery feed supporting ALL device
/// albums (Recent/All, Camera, Screenshots, WhatsApp, Frem, etc.) sorted newest-first.
class DeviceGalleryController extends Notifier<DeviceGalleryState>
    with WidgetsBindingObserver {
  static const int _pageSize = 30;
  AssetPathEntity? _activeAlbum;
  int _activeAlbumTotal = 0;
  int _currentPage = 0;

  final _android = AndroidGallery();
  int _cacheLimit = 80;
  int _cachedBytes = 0;
  int _generation = 0;
  final Map<String, Uint8List> _thumbCache = {};

  @override
  void didHaveMemoryPressure() {
    _cacheLimit = 16;
    _clearThumbnails();
  }

  void _clearThumbnails() {
    _generation++;
    _cachedBytes = 0;
    _thumbCache.clear();
  }

  @override
  DeviceGalleryState build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    Future.microtask(loadInitial);
    return const DeviceGalleryState();
  }

  Future<void> loadInitial() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      state = const DeviceGalleryState(
        status: GalleryAccessStatus.unavailable,
        albums: <DeviceAlbumInfo>[],
        assets: <AssetEntity>[],
        hasMore: false,
      );
      return;
    }

    _clearThumbnails();
    state = state.copyWith(status: GalleryAccessStatus.loading);
    try {
      final perm = await PhotoManager.requestPermissionExtend();
      if (!perm.isAuth && !perm.hasAccess) {
        state = state.copyWith(
          status: GalleryAccessStatus.denied,
          albums: const <DeviceAlbumInfo>[],
          assets: const <AssetEntity>[],
          hasMore: false,
        );
        return;
      }

      if (Platform.isAndroid) {
        _cacheLimit = await _android.initialize() ? 32 : 80;
      }
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        onlyAll: false,
        filterOption: FilterOptionGroup(
          orders: [
            const OrderOption(
              type: OrderOptionType.createDate,
              asc: false,
            ),
          ],
        ),
      );

      final albumInfos = <DeviceAlbumInfo>[];
      for (final path in paths) {
        final cnt = await path.assetCountAsync;
        if (cnt <= 0) continue;
        final displayName = path.isAll ? 'Foto di perangkat' : path.name;
        AssetEntity? cover;
        if (!path.isAll) {
          try {
            cover = await _android.cover(path.id);
            cover ??= (await path.getAssetListPaged(page: 0, size: 1)).firstOrNull;
          } catch (_) {}
        }
        albumInfos.add(
          DeviceAlbumInfo(
            entity: path,
            name: displayName,
            count: cnt,
            coverAsset: cover,
          ),
        );
      }

      if (albumInfos.isEmpty) {
        state = const DeviceGalleryState(
          status: GalleryAccessStatus.authorized,
          albums: <DeviceAlbumInfo>[],
          assets: <AssetEntity>[],
          hasMore: false,
        );
        return;
      }

      // Preserve currently selected album if refreshing, otherwise use All/Recent
      final chosen = albumInfos.firstWhere(
        (a) => a.id == state.selectedAlbumId,
        orElse: () => albumInfos.first,
      );

      _activeAlbum = chosen.entity;
      _activeAlbumTotal = chosen.count;
      _currentPage = 0;

      final items = await _activeAlbum!.getAssetListPaged(
        page: 0,
        size: _pageSize,
      );

      state = DeviceGalleryState(
        status: GalleryAccessStatus.authorized,
        albums: albumInfos,
        selectedAlbumId: chosen.id,
        assets: items,
        hasMore: items.length < _activeAlbumTotal,
      );
    } catch (_) {
      state = const DeviceGalleryState(
        status: GalleryAccessStatus.unavailable,
        albums: <DeviceAlbumInfo>[],
        assets: <AssetEntity>[],
        hasMore: false,
      );
    }
  }

  /// Switches the active gallery album and loads its latest photos.
  Future<void> selectAlbum(DeviceAlbumInfo album) async {
    if (state.selectedAlbumId == album.id && state.assets.isNotEmpty) return;
    state = state.copyWith(
      selectedAlbumId: album.id,
      isSwitchingAlbum: true,
    );
    try {
      _activeAlbum = album.entity;
      _activeAlbumTotal = album.count;
      _currentPage = 0;
      final items = await album.entity.getAssetListPaged(
        page: 0,
        size: _pageSize,
      );
      state = state.copyWith(
        assets: items,
        hasMore: items.length < _activeAlbumTotal,
        isSwitchingAlbum: false,
      );
    } catch (_) {
      state = state.copyWith(isSwitchingAlbum: false);
    }
  }

  Future<void> loadMore() async {
    if (_activeAlbum == null || !state.hasMore || state.isLoadingMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final nextPage = _currentPage + 1;
      final more = await _activeAlbum!.getAssetListPaged(
        page: nextPage,
        size: _pageSize,
      );
      _currentPage = nextPage;
      final combined = [...state.assets, ...more];
      state = state.copyWith(
        assets: combined,
        hasMore: combined.length < _activeAlbumTotal && more.isNotEmpty,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> openAppSettings() async {
    try {
      await PhotoManager.openSetting();
    } catch (_) {}
  }

  Future<Uint8List?> getThumbnail(AssetEntity entity, {int size = 240}) async {
    final key = '${entity.id}_${entity.modifiedDateSecond}_$size';
    final generation = _generation;
    final cached = _thumbCache.remove(key);
    if (cached != null) {
      _thumbCache[key] = cached;
      return cached;
    }
    try {
      final data = await _android.thumbnail(entity.id, size) ??
          await entity.thumbnailDataWithSize(
            ThumbnailSize.square(size),
            quality: 75,
          );
      if (data != null && generation == _generation) {
        _cachedBytes -= _thumbCache.remove(key)?.lengthInBytes ?? 0;
        _thumbCache[key] = data;
        _cachedBytes += data.lengthInBytes;
        while (_thumbCache.length > _cacheLimit ||
            _cachedBytes > _cacheLimit * 32 * 1024) {
          _cachedBytes -= _thumbCache.remove(_thumbCache.keys.first)!.lengthInBytes;
        }
      }
      return data;
    } catch (_) {
      return null;
    }
  }

  /// Resolves a device gallery [AssetEntity] into a Frem [PhotoAsset] with real EXIF & DNG info.
  Future<PhotoAsset?> resolveToPhotoAsset(AssetEntity entity) async {
    try {
      final file = await entity.originFile ?? await entity.file;
      if (file == null) return null;
      final name = entity.title ?? file.uri.pathSegments.last;
      final lower = name.toLowerCase();
      final exif = await FremExifReader.readFromFile(file.path);
      final isRaw = exif.isDng ||
          lower.endsWith('.dng') ||
          lower.endsWith('.raw') ||
          lower.endsWith('.arw') ||
          lower.endsWith('.cr2') ||
          lower.endsWith('.nef');

      return PhotoAsset(
        id: 'dev-${entity.id}',
        title: name.replaceAll(RegExp(r'\.[^.]+$'), ''),
        fileName: name,
        filePath: file.path,
        updatedAt: entity.modifiedDateTime,
        isAsset: false,
        isRaw: isRaw,
        isEdited: false,
        presetLabel: 'Natural',
        exportFormatTag: isRaw
            ? 'DNG RAW'
            : (lower.endsWith('.png') ? 'PNG Transparan' : 'JPEG'),
        width: entity.width > 0 ? entity.width : 1080,
        height: entity.height > 0 ? entity.height : 1440,
        dpi: exif.dpi,
        iso: exif.iso,
        aperture: exif.aperture,
        lensModel: exif.lensModel,
      );
    } catch (_) {
      return null;
    }
  }
}

final deviceGalleryProvider =
    NotifierProvider<DeviceGalleryController, DeviceGalleryState>(
  DeviceGalleryController.new,
);
