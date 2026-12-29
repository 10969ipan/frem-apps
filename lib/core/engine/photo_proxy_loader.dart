import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../models/photo_asset.dart';
import 'dng_raw_decoder.dart';

class DecodedPhotoProxy {
  const DecodedPhotoProxy({
    required this.previewImage,
    required this.histogramRgba,
    required this.sourceBytes,
  });

  /// Downsampled GPU-ready image (max 1280px edge) to prevent OOM on entry-level phones.
  final ui.Image previewImage;

  /// Tiny 96x96 RGBA proxy (~36 KB) for instant `< 1.5 ms` Live RGB Histogram & Auto-Light.
  final Uint8List histogramRgba;

  /// Original encoded bytes kept lazily for export.
  final Uint8List sourceBytes;
}

/// Entry-level memory-safe image loader with bounded LRU eviction.
class PhotoProxyLoader {
  PhotoProxyLoader({this.maxPreviewEdgePx = 1080, this.maxCachedProxies = 1});

  final int maxPreviewEdgePx;
  final int maxCachedProxies;
  final Map<String, DecodedPhotoProxy> _lru = {};

  Future<DecodedPhotoProxy> load(PhotoAsset asset) async {
    final existing = _lru.remove(asset.id);
    if (existing != null) {
      _lru[asset.id] = existing;
      return existing;
    }

    final rawBytes = await _readBytes(asset);
    // For DNG RAW files, extract embedded JPEG preview instantly (entry-level safe!)
    final bytes = DngRawDecoder.extractDisplayableBytes(rawBytes);

    // 1. Decode downsampled preview image directly via engine codec
    final previewCodec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: maxPreviewEdgePx,
    );
    final previewFrame = await previewCodec.getNextFrame();
    final previewImage = previewFrame.image;
    previewCodec.dispose();

    // 2. Decode tiny 96x96 RGBA proxy for sub-millisecond histogram & Auto-Light
    final histCodec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: 96,
      targetHeight: 96,
    );
    final histFrame = await histCodec.getNextFrame();
    final histByteData = await histFrame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    histFrame.image.dispose();
    histCodec.dispose();

    final proxy = DecodedPhotoProxy(
      previewImage: previewImage,
      histogramRgba: histByteData?.buffer.asUint8List() ?? Uint8List(0),
      sourceBytes: bytes,
    );

    // Evict oldest decoded GPU image if over entry-level memory cap
    while (_lru.length >= maxCachedProxies) {
      final oldestKey = _lru.keys.first;
      final evicted = _lru.remove(oldestKey);
      evicted?.previewImage.dispose();
    }

    _lru[asset.id] = proxy;
    return proxy;
  }

  Future<Uint8List> _readBytes(PhotoAsset asset) async {
    if (asset.isAsset) {
      final data = await rootBundle.load(asset.filePath);
      return data.buffer.asUint8List();
    }
    return File(asset.filePath).readAsBytes();
  }

  void clear() {
    for (final item in _lru.values) {
      item.previewImage.dispose();
    }
    _lru.clear();
  }
}
