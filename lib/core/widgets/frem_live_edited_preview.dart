import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/gpu_shader_renderer.dart';
import '../engine/photo_proxy_loader.dart';
import '../engine/subject_mask_engine.dart';
import '../models/edit_config.dart';
import '../models/photo_asset.dart';
import '../services/photo_library_provider.dart';
import 'frem_photo_thumb.dart';

/// Displays the true GPU-shaded edited preview of [asset] with [config]
/// (including Crop, Rotation/Flip, Curves, HSL, Retouch, Preset, Masks, and Background Removal).
///
/// Reuses [photoProxyLoaderProvider] so opening Export right after Editor is instantaneous
/// and uses zero extra RAM on entry-level phones.
class FremLiveEditedPreview extends ConsumerStatefulWidget {
  const FremLiveEditedPreview({
    required this.asset,
    required this.config,
    this.borderRadius = 12,
    super.key,
  });

  final PhotoAsset asset;
  final EditConfig config;
  final double borderRadius;

  @override
  ConsumerState<FremLiveEditedPreview> createState() =>
      _FremLiveEditedPreviewState();
}

class _FremLiveEditedPreviewState extends ConsumerState<FremLiveEditedPreview> {
  int _generation = 0;
  DecodedPhotoProxy? _proxy;
  ui.Image? _subjectMaskImage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FremLiveEditedPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id ||
        oldWidget.config.backgroundRemoval != widget.config.backgroundRemoval) {
      _load();
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    DecodedPhotoProxy? pending;
    ui.Image? nextMask;
    try {
      final proxy = await ref.read(photoProxyLoaderProvider).load(widget.asset);
      pending = proxy;
      if (!mounted || generation != _generation) return;
      final bg = widget.config.backgroundRemoval;
      if (bg.mode != BackgroundReplacementMode.none) {
        final base = SubjectMaskEngine.computeBaseMatteWithSize(
          proxy.maskProxyRgba,
          proxy.maskWidth,
          proxy.maskHeight,
        );
        final composed = SubjectMaskEngine.applyBrushStrokesToMatte(
          base,
          bg.brushStrokes,
        );
        nextMask = await SubjectMaskEngine.matteObjToUiImage(composed);
      }
      if (!mounted || generation != _generation) return;
      _proxy?.dispose();
      _subjectMaskImage?.dispose();
      setState(() {
        _proxy = proxy;
        _subjectMaskImage = nextMask;
      });
      pending = null;
      nextMask = null;
    } catch (_) {
      // Keep the fallback thumbnail if the source cannot be decoded.
    } finally {
      pending?.dispose();
      nextMask?.dispose();
    }
  }

  @override
  void dispose() {
    _proxy?.dispose();
    _subjectMaskImage?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final proxy = _proxy;
    if (proxy == null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: FremPhotoThumb(
          asset: widget.asset,
          config: widget.config,
          fit: BoxFit.contain,
          cacheWidth: 480,
        ),
      );
    }

    return FremGpuPhotoView(
      image: proxy.previewImage,
      subjectMaskImage: _subjectMaskImage,
      config: widget.config,
      borderRadius: widget.borderRadius,
      applyCrop: true,
    );
  }
}
