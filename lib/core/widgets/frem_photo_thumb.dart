import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/edit_config.dart';
import '../models/photo_asset.dart';
import '../services/edited_thumb_cache.dart';

/// Monochrome Frem brand logo image that adapts crisply to Dark and Light themes.
class FremLogo extends StatelessWidget {
  const FremLogo({this.height = 22, super.key});

  final double height;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Image.asset(
      'assets/icons/frem_logo.png',
      height: height,
      fit: BoxFit.contain,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Frem',
      errorBuilder: (_, _, _) => SizedBox(height: height, width: height * 2.5),
    );
  }
}

/// Kept as an alias forwarding to [FremLogo] so all headers render the logo only.
class FremWordmark extends StatelessWidget {
  const FremWordmark({this.fontSize = 22, super.key});

  final double fontSize;

  @override
  Widget build(BuildContext context) => FremLogo(height: fontSize);
}

/// Memory-efficient thumbnail widget using `cacheWidth` so gallery grids never
/// decode full-resolution bitmaps on entry-level phones.
///
/// Reflects either an explicit [presetId] preview OR the photo's exact saved
/// after-edit [config] (preferring the pixel-accurate GPU-rendered thumbnail
/// from [FremEditedThumbCache] when available, so background replacement, bokeh,
/// crop, horizon rotation, perspective, and 3-way grading show accurately).
class FremPhotoThumb extends StatefulWidget {
  const FremPhotoThumb({
    required this.asset,
    this.cacheWidth = 420,
    this.fit = BoxFit.cover,
    this.presetId,
    this.config,
    super.key,
  });

  final PhotoAsset asset;
  final int cacheWidth;
  final BoxFit fit;
  final String? presetId;
  final EditConfig? config;

  @override
  State<FremPhotoThumb> createState() => _FremPhotoThumbState();
}

class _FremPhotoThumbState extends State<FremPhotoThumb> {
  @override
  void initState() {
    super.initState();
    _maybeWarmCache();
  }

  @override
  void didUpdateWidget(covariant FremPhotoThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id ||
        oldWidget.config != widget.config ||
        oldWidget.presetId != widget.presetId) {
      _maybeWarmCache();
    }
  }

  void _maybeWarmCache() {
    final cfg = widget.config;
    if (widget.presetId != null || cfg == null) return;
    if (FremEditedThumbCache.getCachedBytes(widget.asset.id, cfg) != null) {
      return;
    }
    FremEditedThumbCache.ensureLoadedOrRendered(
      asset: widget.asset,
      config: cfg,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    if (widget.presetId == null && cfg != null) {
      return ValueListenableBuilder<int>(
        valueListenable: FremEditedThumbCache.revision,
        builder: (context, _, _) {
          final cached = FremEditedThumbCache.getCachedBytes(
            widget.asset.id,
            cfg,
          );
          if (cached != null) {
            return Image.memory(
              cached,
              fit: widget.fit,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
            );
          }
          return _buildFallbackPreview(cfg);
        },
      );
    }
    return _buildFallbackPreview(cfg);
  }

  Widget _buildFallbackPreview(EditConfig? cfg) {
    Widget img = widget.asset.isAsset
        ? Image.asset(
            widget.asset.filePath,
            fit: widget.fit,
            cacheWidth: widget.cacheWidth,
            filterQuality: FilterQuality.medium,
          )
        : Image.file(
            File(widget.asset.filePath),
            fit: widget.fit,
            cacheWidth: widget.cacheWidth,
            filterQuality: FilterQuality.medium,
          );

    // Apply approximate crop/flip/quarter-turns even before cached GPU thumb arrives
    if (cfg != null && widget.presetId == null) {
      final crop = cfg.crop;
      if (crop.quarterTurns % 4 != 0) {
        img = RotatedBox(quarterTurns: crop.quarterTurns % 4, child: img);
      }
      if (crop.flipHorizontal || crop.flipVertical) {
        img = Transform.scale(
          scaleX: crop.flipHorizontal ? -1.0 : 1.0,
          scaleY: crop.flipVertical ? -1.0 : 1.0,
          child: img,
        );
      }
    }

    final filter = cfg != null
        ? _FremPhotoThumbFilters.configPreviewFilter(cfg)
        : _FremPhotoThumbFilters.presetPreviewFilter(
            widget.presetId ?? widget.asset.presetLabel.toLowerCase(),
          );
    if (filter == null) return img;
    return ColorFiltered(colorFilter: filter, child: img);
  }
}

abstract final class _FremPhotoThumbFilters {
  static ColorFilter configPreviewFilter(EditConfig c) {
    final exp = math.pow(2.0, c.light.exposureEv * 0.65).toDouble();
    final contrast = 1.0 + (c.light.contrast / 100.0) * 0.45;
    final temp = ((c.color.temperatureK - 5400) / 3600.0).clamp(-1.0, 1.0);
    final sat = (1.0 + (c.color.saturation + c.color.vibrance * 0.6) / 100.0)
        .clamp(0.0, 2.0);

    var rScale = exp * contrast * (1.0 + temp * 0.14);
    var gScale = exp * contrast;
    var bScale = exp * contrast * (1.0 - temp * 0.14);
    var offset = 128.0 * (1.0 - contrast);

    final idx = c.preset.resolvedShaderIndex;
    final pInt = c.preset.intensity.clamp(0.0, 1.0);

    if ((idx == 2 || idx == 15 || idx == 16) && pInt > 0.1) {
      // Monochrome presets (Noir / Silver B&W / High-Key)
      final monoSat = sat * (1.0 - pInt);
      final sr = (1 - monoSat) * 0.30;
      final sg = (1 - monoSat) * 0.59;
      final sb = (1 - monoSat) * 0.11;
      final boost = idx == 16 ? 18.0 : (idx == 15 ? 4.0 : -8.0);
      return ColorFilter.matrix(<double>[
        (sr + monoSat) * rScale, sg * gScale, sb * bScale, 0, offset + boost,
        sr * rScale, (sg + monoSat) * gScale, sb * bScale, 0, offset + boost,
        sr * rScale, sg * gScale, (sb + monoSat) * bScale, 0, offset + boost,
        0, 0, 0, 1, 0,
      ]);
    }

    if (idx == 1 || idx == 5 || idx == 8) {
      rScale *= 1.0 + 0.09 * pInt;
      bScale *= 1.0 - 0.10 * pInt;
    } else if (idx == 3 || idx == 4) {
      rScale *= 1.0 - 0.05 * pInt;
      bScale *= 1.0 + 0.09 * pInt;
    } else if (idx == 6 || idx == 13) {
      gScale *= 1.0 + 0.07 * pInt;
    } else if (idx == 7) {
      offset += 18.0 * pInt;
    } else if (idx == 9 || idx == 10) {
      rScale *= 1.0 + 0.05 * pInt;
      offset += 10.0 * pInt;
    } else if (idx == 11) {
      rScale *= 1.0 + 0.08 * pInt;
      bScale *= 1.0 + 0.04 * pInt;
    } else if (idx == 12) {
      rScale *= 1.0 + 0.08 * pInt;
      gScale *= 1.0 - 0.08 * pInt;
      bScale *= 1.0 + 0.14 * pInt;
    } else if (idx == 14) {
      rScale *= 1.0 + 0.10 * pInt;
      gScale *= 1.0 + 0.02 * pInt;
      bScale *= 1.0 - 0.18 * pInt;
    } else if (idx == 17) {
      rScale *= 1.0 + 0.05 * pInt;
      gScale *= 1.0 + 0.05 * pInt;
      bScale *= 1.0 + 0.05 * pInt;
    }

    final sr = (1 - sat) * 0.2126;
    final sg = (1 - sat) * 0.7152;
    final sb = (1 - sat) * 0.0722;

    return ColorFilter.matrix(<double>[
      (sr + sat) * rScale, sg * gScale, sb * bScale, 0, offset,
      sr * rScale, (sg + sat) * gScale, sb * bScale, 0, offset,
      sr * rScale, sg * gScale, (sb + sat) * bScale, 0, offset,
      0, 0, 0, 1, 0,
    ]);
  }

  static ColorFilter? presetPreviewFilter(String id) {
    return switch (id) {
      'noir' => const ColorFilter.matrix(<double>[
          0.35, 0.58, 0.12, 0, -18,
          0.35, 0.58, 0.12, 0, -18,
          0.35, 0.58, 0.12, 0, -18,
          0, 0, 0, 1, 0,
        ]),
      'filmic' => const ColorFilter.matrix(<double>[
          1.08, 0.02, 0, 0, 4,
          0, 1.02, 0, 0, 0,
          0, 0.02, 0.90, 0, 6,
          0, 0, 0, 1, 0,
        ]),
      'nordic' => const ColorFilter.matrix(<double>[
          0.90, 0.04, 0.04, 0, 6,
          0.03, 0.94, 0.04, 0, 6,
          0.04, 0.04, 1.04, 0, 8,
          0, 0, 0, 1, 0,
        ]),
      'cobalt' => const ColorFilter.matrix(<double>[
          0.96, 0, 0, 0, -4,
          0, 1.00, 0.02, 0, -2,
          0, 0.04, 1.14, 0, 6,
          0, 0, 0, 1, 0,
        ]),
      'kodak_gold' => const ColorFilter.matrix(<double>[
          1.12, 0.04, 0, 0, 8,
          0, 1.04, 0, 0, 3,
          0, 0, 0.82, 0, 2,
          0, 0, 0, 1, 0,
        ]),
      'fuji_velvet' => const ColorFilter.matrix(<double>[
          0.96, 0.02, 0, 0, 2,
          0, 1.08, 0.02, 0, 5,
          0, 0.02, 1.04, 0, 6,
          0, 0, 0, 1, 0,
        ]),
      'matte_fade' => const ColorFilter.matrix(<double>[
          0.84, 0.04, 0.02, 0, 22,
          0.02, 0.84, 0.02, 0, 20,
          0.02, 0.02, 0.86, 0, 24,
          0, 0, 0, 1, 0,
        ]),
      'golden_hour' => const ColorFilter.matrix(<double>[
          1.16, 0.05, 0, 0, 10,
          0, 1.03, 0, 0, 3,
          0, 0, 0.80, 0, 0,
          0, 0, 0, 1, 0,
        ]),
      'soft_peach' => const ColorFilter.matrix(<double>[
          1.06, 0.02, 0, 0, 12,
          0, 1.00, 0.02, 0, 8,
          0, 0, 0.96, 0, 10,
          0, 0, 0, 1, 0,
        ]),
      'creamy_studio' => const ColorFilter.matrix(<double>[
          1.02, 0.04, 0.02, 0, 10,
          0.02, 1.00, 0.02, 0, 9,
          0.02, 0.02, 0.94, 0, 8,
          0, 0, 0, 1, 0,
        ]),
      'teal_orange' => const ColorFilter.matrix(<double>[
          1.14, 0, -0.06, 0, 4,
          0, 1.04, 0.04, 0, 2,
          -0.06, 0.06, 1.10, 0, 6,
          0, 0, 0, 1, 0,
        ]),
      'cyber_neon' => const ColorFilter.matrix(<double>[
          1.14, -0.04, 0.06, 0, 4,
          -0.02, 0.88, 0.04, 0, -6,
          0.06, 0, 1.22, 0, 10,
          0, 0, 0, 1, 0,
        ]),
      'moody_forest' => const ColorFilter.matrix(<double>[
          0.86, 0.04, 0, 0, -8,
          0, 0.98, 0.02, 0, -4,
          0, 0.04, 0.84, 0, -4,
          0, 0, 0, 1, 0,
        ]),
      'vintage_sepia' => const ColorFilter.matrix(<double>[
          0.42, 0.62, 0.14, 0, 12,
          0.32, 0.56, 0.12, 0, 6,
          0.22, 0.44, 0.10, 0, 0,
          0, 0, 0, 1, 0,
        ]),
      'silver_bw' => const ColorFilter.matrix(<double>[
          0.26, 0.62, 0.12, 0, 4,
          0.26, 0.62, 0.12, 0, 5,
          0.26, 0.62, 0.12, 0, 8,
          0, 0, 0, 1, 0,
        ]),
      'high_key_mono' => const ColorFilter.matrix(<double>[
          0.32, 0.60, 0.12, 0, 22,
          0.32, 0.60, 0.12, 0, 22,
          0.32, 0.60, 0.12, 0, 22,
          0, 0, 0, 1, 0,
        ]),
      'vivid_pop' => const ColorFilter.matrix(<double>[
          1.22, -0.08, -0.04, 0, 2,
          -0.06, 1.22, -0.06, 0, 2,
          -0.04, -0.08, 1.22, 0, 2,
          0, 0, 0, 1, 0,
        ]),
      _ => null,
    };
  }
}
