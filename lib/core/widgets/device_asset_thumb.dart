import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../app/theme/frem_tokens.dart';
import '../../app/theme/frem_typography.dart';
import '../services/device_gallery_provider.dart';

/// Fast OS-cached thumbnail widget for a real device gallery [AssetEntity].
class DeviceAssetThumb extends ConsumerStatefulWidget {
  const DeviceAssetThumb({
    required this.entity,
    this.thumbSize = 240,
    this.fit = BoxFit.cover,
    this.showRawBadge = true,
    this.showDateLabel = false,
    super.key,
  });

  final AssetEntity entity;
  final int thumbSize;
  final BoxFit fit;
  final bool showRawBadge;
  final bool showDateLabel;

  static String formatShortDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final yr = dt.year % 100;
    return '${dt.day} ${months[dt.month - 1]} ${yr.toString().padLeft(2, '0')}';
  }

  @override
  ConsumerState<DeviceAssetThumb> createState() => _DeviceAssetThumbState();
}

class _DeviceAssetThumbState extends ConsumerState<DeviceAssetThumb> {
  Future<Uint8List?>? _future;

  @override
  void initState() {
    super.initState();
    _future = ref
        .read(deviceGalleryProvider.notifier)
        .getThumbnail(widget.entity, size: widget.thumbSize);
  }

  @override
  void didUpdateWidget(covariant DeviceAssetThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entity.id != widget.entity.id ||
        oldWidget.entity.modifiedDateSecond != widget.entity.modifiedDateSecond ||
        oldWidget.thumbSize != widget.thumbSize) {
      _future = ref
          .read(deviceGalleryProvider.notifier)
          .getThumbnail(widget.entity, size: widget.thumbSize);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = (widget.entity.title ?? '').toLowerCase();
    final isRaw = title.endsWith('.dng') ||
        title.endsWith('.raw') ||
        title.endsWith('.arw') ||
        title.endsWith('.cr2') ||
        title.endsWith('.nef');

    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snap) {
        final bytes = snap.data;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (bytes != null)
              Image.memory(
                bytes,
                fit: widget.fit,
                gaplessPlayback: true,
                filterQuality: FilterQuality.low,
              )
            else
              Container(
                color: scheme.surfaceContainer,
                child: Icon(
                  Symbols.photo_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
                ),
              ),
            if (widget.showRawBadge && isRaw)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0A0A).withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(FremRadius.sm),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    'RAW',
                    style: FremTypography.mono(
                      fontSize: 9,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            if (widget.showDateLabel)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.76),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Text(
                    DeviceAssetThumb.formatShortDate(
                      widget.entity.createDateTime,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FremTypography.mono(
                      fontSize: 9,
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
