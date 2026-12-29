import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';

import '../engine/exif_reader.dart';
import '../models/photo_asset.dart';

enum GalleryAccessStatus { loading, authorized, denied, unavailable }

class DeviceGalleryState {
  const DeviceGalleryState({
    this.status = GalleryAccessStatus.loading,
    this.assets = const <AssetEntity>[],
    this.hasMore = false,
    this.isLoadingMore = false,
  });

  final GalleryAccessStatus status;
  final List<AssetEntity> assets;
  final bool hasMore;
  final bool isLoadingMore;

  DeviceGalleryState copyWith({
    GalleryAccessStatus? status,
    List<AssetEntity>? assets,
    bool? hasMore,
    bool? isLoadingMore,
  }) {
    return DeviceGalleryState(
      status: status ?? this.status,
      assets: assets ?? this.assets,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

/// Real Android MediaStore / iOS PhotoKit gallery feed sorted newest-first.
///
/// Paginates 30 items per page and uses OS hardware-cached thumbnails so scrolling
/// stays 60 fps with minimal RAM usage on entry-level phones.
class DeviceGalleryController extends Notifier<DeviceGalleryState> {
  static const int _pageSize = 30;
  AssetPathEntity? _recentAlbum;
  int _currentPage = 0;

  // Bounded in-memory thumbnail cache (evicted above 60 entries ~1.5 MB total)
  final Map<String, Uint8List> _thumbCache = {};

  @override
  DeviceGalleryState build() {
    Future.microtask(loadInitial);
    return const DeviceGalleryState();
  }

  Future<void> loadInitial() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      state = const DeviceGalleryState(
        status: GalleryAccessStatus.unavailable,
        assets: <AssetEntity>[],
        hasMore: false,
      );
      return;
    }
    state = state.copyWith(status: GalleryAccessStatus.loading);
    try {
      final perm = await PhotoManager.requestPermissionExtend();
      if (!perm.isAuth && !perm.hasAccess) {
        state = state.copyWith(
          status: GalleryAccessStatus.denied,
          assets: const <AssetEntity>[],
          hasMore: false,
        );
        return;
      }

      final albums = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        onlyAll: true,
        filterOption: FilterOptionGroup(
          orders: [
            const OrderOption(
              type: OrderOptionType.createDate,
              asc: false,
            ),
          ],
        ),
      );

      if (albums.isEmpty) {
        state = const DeviceGalleryState(
          status: GalleryAccessStatus.authorized,
          assets: <AssetEntity>[],
          hasMore: false,
        );
        return;
      }

      _recentAlbum = albums.first;
      _currentPage = 0;
      final items = await _recentAlbum!.getAssetListPaged(
        page: 0,
        size: _pageSize,
      );
      final total = await _recentAlbum!.assetCountAsync;

      state = DeviceGalleryState(
        status: GalleryAccessStatus.authorized,
        assets: items,
        hasMore: items.length < total,
      );
    } catch (_) {
      // Safe fallback in headless tests / desktop where PhotoManager isn't available
      state = const DeviceGalleryState(
        status: GalleryAccessStatus.unavailable,
        assets: <AssetEntity>[],
        hasMore: false,
      );
    }
  }

  Future<void> loadMore() async {
    if (_recentAlbum == null || !state.hasMore || state.isLoadingMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final nextPage = _currentPage + 1;
      final more = await _recentAlbum!.getAssetListPaged(
        page: nextPage,
        size: _pageSize,
      );
      _currentPage = nextPage;
      final total = await _recentAlbum!.assetCountAsync;
      final combined = [...state.assets, ...more];
      state = state.copyWith(
        assets: combined,
        hasMore: combined.length < total && more.isNotEmpty,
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
    final key = '${entity.id}_$size';
    final cached = _thumbCache[key];
    if (cached != null) return cached;
    try {
      final data = await entity.thumbnailDataWithSize(
        ThumbnailSize.square(size),
        quality: 75,
      );
      if (data != null) {
        if (_thumbCache.length >= 60) {
          _thumbCache.remove(_thumbCache.keys.first);
        }
        _thumbCache[key] = data;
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
