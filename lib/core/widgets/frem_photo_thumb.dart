import 'dart:io';

import 'package:flutter/material.dart';

import '../../app/theme/frem_typography.dart';
import '../models/photo_asset.dart';

/// Monochrome Frem wordmark that adapts crisply to Dark and Light themes.
class FremWordmark extends StatelessWidget {
  const FremWordmark({this.fontSize = 22, super.key});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      'frem',
      style: TextStyle(
        fontFamily: FremTypography.displayFamily,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        height: 1.0,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

/// Memory-efficient thumbnail widget using `cacheWidth` so gallery grids never
/// decode full-resolution bitmaps on entry-level phones.
class FremPhotoThumb extends StatelessWidget {
  const FremPhotoThumb({
    required this.asset,
    this.cacheWidth = 420,
    this.fit = BoxFit.cover,
    this.presetId,
    super.key,
  });

  final PhotoAsset asset;
  final int cacheWidth;
  final BoxFit fit;
  final String? presetId;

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

    final filter = _presetPreviewFilter(presetId ?? asset.presetLabel.toLowerCase());
    if (filter == null) return img;
    return ColorFiltered(colorFilter: filter, child: img);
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
