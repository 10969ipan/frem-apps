import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../models/photo_asset.dart';
import 'dng_raw_decoder.dart';
import 'subject_mask_engine.dart';

class DecodedPhotoProxy {
  const DecodedPhotoProxy({
    required this.previewImage,
    required this.histogramRgba,
    required this.maskProxyRgba,
    required this.maskWidth,
    required this.maskHeight,
  });

  /// Downsampled GPU-ready image (max 1080px edge) to prevent OOM on entry-level phones.
  final ui.Image previewImage;

  /// Tiny 96x96 RGBA proxy (~36 KB) for instant `< 1.5 ms` Live RGB Histogram & Auto-Light.
  final Uint8List histogramRgba;

  /// Aspect-preserving high-res RGBA proxy (up to `640px` long edge) for crisp
  /// Color-Guided Filter subject segmentation with zero squishing or pixelation.
  final Uint8List maskProxyRgba;
  final int maskWidth;
  final int maskHeight;

  // Independent image handles share the same underlying pixels. Evicting a
  // cache entry must not invalidate an editor or export preview still on screen.
  DecodedPhotoProxy retain() => DecodedPhotoProxy(
    previewImage: previewImage.clone(),
    histogramRgba: histogramRgba,
    maskProxyRgba: maskProxyRgba,
    maskWidth: maskWidth,
    maskHeight: maskHeight,
  );

  void dispose() => previewImage.dispose();
}

class PhotoProxyLoader {
  PhotoProxyLoader({this.maxPreviewEdgePx = 1080, this.maxCachedProxies = 1})
    : assert(maxCachedProxies > 0),
      assert(maxPreviewEdgePx > 0);

  final int maxPreviewEdgePx;
  final int maxCachedProxies;
  final Map<String, DecodedPhotoProxy> _lru = {};
  Future<void> _pending = Future.value();
  int _epoch = 0;
  int _limit = 1080;
  int get previewEdge => math.min(maxPreviewEdgePx, _limit);

  void setPreviewLimit(int limit) {
    assert(limit > 0);
    final previous = previewEdge;
    _limit = limit;
    if (previous != previewEdge) clear();
  }

  /// Serializing decodes bounds peak memory when swiping rapidly.
  /// Each caller owns one handle and must dispose it.
  Future<DecodedPhotoProxy> load(PhotoAsset asset) {
    final epoch = _epoch;
    final result = _pending.then((_) => _load(asset, epoch));
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<DecodedPhotoProxy> _load(PhotoAsset asset, int epoch) async {
    final existing = _lru.remove(asset.id);
    if (existing != null) {
      _lru[asset.id] = existing;
      return existing.retain();
    }

    final buffer = await _open(asset);
    ui.ImageDescriptor? descriptor;
    ui.Image? preview;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final edge = previewEdge;
      final scale = math.min(
        1.0,
        edge / math.max(descriptor.width, descriptor.height),
      );
      final width = math.max(1, (descriptor.width * scale).round());
      final height = math.max(1, (descriptor.height * scale).round());
      preview = await _decode(descriptor, width, height);
      final (mw, mh) = SubjectMaskEngine.computeMatteDimensions(
        width,
        height,
        maxEdge: edge <= 720 ? 384 : SubjectMaskEngine.maxMaskEdge,
      );
      final hist = await _rgba(descriptor, 96, 96);
      final mask = await _rgba(descriptor, mw, mh);
      final proxy = DecodedPhotoProxy(
        previewImage: preview,
        histogramRgba: hist,
        maskProxyRgba: mask,
        maskWidth: mw,
        maskHeight: mh,
      );
      preview = null;
      if (epoch != _epoch) return proxy;
      while (_lru.length >= maxCachedProxies) {
        _lru.remove(_lru.keys.first)?.dispose();
      }
      _lru[asset.id] = proxy;
      return proxy.retain();
    } finally {
      preview?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
  }

  Future<ui.ImmutableBuffer> _open(PhotoAsset asset) async {
    if (!asset.isRaw &&
        RegExp(
          r'\.(jpe?g|webp|png|heic|heif)$',
          caseSensitive: false,
        ).hasMatch(asset.filePath)) {
      return asset.isAsset
          ? rootBundle.loadBuffer(asset.filePath)
          : ui.ImmutableBuffer.fromFilePath(asset.filePath);
    }
    final bytes = asset.isAsset
        ? Uint8List.sublistView(await rootBundle.load(asset.filePath))
        : await File(asset.filePath).readAsBytes();
    return ui.ImmutableBuffer.fromUint8List(
      DngRawDecoder.extractDisplayableBytes(bytes),
    );
  }

  Future<ui.Image> _decode(ui.ImageDescriptor descriptor, int w, int h) async {
    final codec = await descriptor.instantiateCodec(
      targetWidth: w,
      targetHeight: h,
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  Future<Uint8List> _rgba(ui.ImageDescriptor descriptor, int w, int h) async {
    final image = await _decode(descriptor, w, h);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bytes == null) throw StateError('Could not decode RGBA preview');
      return Uint8List.sublistView(bytes);
    } finally {
      image.dispose();
    }
  }

  void reduceMemory() {
    _limit = math.min(_limit, 720);
    clear();
  }

  void clear() {
    _epoch++;
    for (final item in _lru.values) {
      item.dispose();
    }
    _lru.clear();
  }
}
