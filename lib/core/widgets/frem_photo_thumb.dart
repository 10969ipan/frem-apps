import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/edit_config.dart';
import '../models/photo_asset.dart';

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
/// Reflects either an explicit [presetId] preview or the photo's saved [config].
class FremPhotoThumb extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final Widget img = asset.isAsset
        ? Image.asset(
            asset.filePath,
            fit: fit,
            cacheWidth: cacheWidth,
            filterQuality: FilterQuality.medium,
          )
        : Image.file(
            File(asset.filePath),
            fit: fit,
            cacheWidth: cacheWidth,
            filterQuality: FilterQuality.medium,
          );

    final filter = config != null
        ? _configPreviewFilter(config!)
        : _presetPreviewFilter(presetId ?? asset.presetLabel.toLowerCase());
    if (filter == null) return img;
    return ColorFiltered(colorFilter: filter, child: img);
  }

  static ColorFilter _configPreviewFilter(EditConfig c) {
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

    if (idx == 2 && pInt > 0.1) {
      // Noir monochrome blend
      final monoSat = sat * (1.0 - pInt);
      final sr = (1 - monoSat) * 0.30;
      final sg = (1 - monoSat) * 0.59;
      final sb = (1 - monoSat) * 0.11;
      return ColorFilter.matrix(<double>[
        (sr + monoSat) * rScale, sg * gScale, sb * bScale, 0, offset,
        sr * rScale, (sg + monoSat) * gScale, sb * bScale, 0, offset,
        sr * rScale, sg * gScale, (sb + monoSat) * bScale, 0, offset,
        0, 0, 0, 1, 0,
      ]);
    }

    if (idx == 1) {
      rScale *= 1.0 + 0.06 * pInt;
      bScale *= 1.0 - 0.08 * pInt;
    } else if (idx == 3) {
      rScale *= 1.0 - 0.05 * pInt;
      bScale *= 1.0 + 0.06 * pInt;
    } else if (idx == 4) {
      bScale *= 1.0 + 0.10 * pInt;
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

  static ColorFilter? _presetPreviewFilter(String id) {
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
      _ => null,
    };
  }
}
