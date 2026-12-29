import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../app/theme/frem_typography.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/engine/gpu_shader_renderer.dart';
import '../../../../core/engine/on_device_ai_engine.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/l10n/frem_l10n_ext.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/models/photo_asset.dart';
import 'crop_overlay.dart';

/// Precision Crop Panel supporting manual free-form crop, AI Smart Crop
/// (face/saliency Rule-of-Thirds framing), 90° rotation, flip, and templates.
class CropPanel extends ConsumerWidget {
  const CropPanel({
    required this.photo,
    required this.imageWidth,
    required this.imageHeight,
    this.detectedFaces = const <Rect>[],
    this.histogramRgba96,
    super.key,
  });

  final PhotoAsset photo;
  final int imageWidth;
  final int imageHeight;
  final List<Rect> detectedFaces;
  final Uint8List? histogramRgba96;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final crop = config.crop;

    final oddTurn = (crop.quarterTurns % 2) == 1;
    final rotW = oddTurn ? imageHeight : imageWidth;
    final rotH = oddTurn ? imageWidth : imageHeight;
    final rotAspect = rotW / math.max(1, rotH);

    final (outW, outH) = FremGpuPhotoView.croppedDimensions(
      photo.width,
      photo.height,
      crop,
    );

    void applyCrop(CropAdjustment next) {
      ctrl.update(config.copyWith(crop: next));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Live output dimensions + quick rotate/flip/reset row
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(FremRadius.full),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text(
                '$outW × $outH px',
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(FremRadius.full),
              onTap: () {
                final targetPreset =
                    crop.aspectPresetId == 'free' || crop.aspectPresetId == 'original'
                        ? 'ig_feed'
                        : crop.aspectPresetId;
                final targetRatio =
                    CropTemplate.lockedAspectFor(targetPreset, rotAspect) ?? 0.8;
                applyCrop(
                  FremOnDeviceAiEngine.computeSmartCrop(
                    current: crop,
                    imageAspect: rotAspect,
                    targetAspect: targetRatio,
                    presetId: targetPreset,
                    detectedFaces: detectedFaces,
                    histogramRgba96: histogramRgba96,
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Symbols.auto_fix_high_rounded,
                      size: 13,
                      color: scheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l10n.trAiSmartCrop,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            color: scheme.onPrimaryContainer,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            _CropQuickBtn(
              icon: Symbols.rotate_right_rounded,
              tooltip: 'Putar 90°',
              onTap: () {
                final nextTurns = (crop.quarterTurns + 1) % 4;
                final nextOdd = (nextTurns % 2) == 1;
                final nextRotW = nextOdd ? imageHeight : imageWidth;
                final nextRotH = nextOdd ? imageWidth : imageHeight;
                final nextAspect = nextRotW / math.max(1, nextRotH);
                final locked = CropTemplate.lockedAspectFor(
                  crop.aspectPresetId,
                  nextAspect,
                );
                if (locked != null) {
                  applyCrop(
                    CropTemplate.centeredForAspect(
                      crop.copyWith(quarterTurns: nextTurns),
                      presetId: crop.aspectPresetId,
                      imageAspect: nextAspect,
                      targetAspect: locked,
                    ),
                  );
                } else {
                  applyCrop(crop.copyWith(quarterTurns: nextTurns));
                }
              },
            ),
            const SizedBox(width: 6),
            _CropQuickBtn(
              icon: Symbols.flip_rounded,
              tooltip: 'Balik Horizontal',
              active: crop.flipHorizontal,
              onTap: () => applyCrop(
                crop.copyWith(flipHorizontal: !crop.flipHorizontal),
              ),
            ),
            const SizedBox(width: 6),
            _CropQuickBtn(
              icon: Symbols.swap_vert_rounded,
              tooltip: 'Balik Vertikal',
              active: crop.flipVertical,
              onTap: () => applyCrop(
                crop.copyWith(flipVertical: !crop.flipVertical),
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(FremRadius.full),
              onTap: crop.isModified
                  ? () => applyCrop(const CropAdjustment())
                  : null,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  l10n.trReset,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: crop.isModified
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                      ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: FremSpacing.gutterSm),

        // Hint line
        Text(
          l10n.trCropHint,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
        const SizedBox(height: FremSpacing.gutterXs),

        // Platform & Standard Ratio Template Strip
        SizedBox(
          height: 68,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: CropTemplate.all.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final tpl = CropTemplate.all[index];
              final selected = crop.aspectPresetId == tpl.id;
              return GestureDetector(
                onTap: () {
                  if (tpl.id == 'free') {
                    applyCrop(crop.copyWith(aspectPresetId: 'free'));
                    return;
                  }
                  final target = tpl.id == 'original'
                      ? rotAspect
                      : (tpl.aspectRatio ?? rotAspect);
                  applyCrop(
                    CropTemplate.centeredForAspect(
                      crop,
                      presetId: tpl.id,
                      imageAspect: rotAspect,
                      targetAspect: target,
                    ),
                  );
                },
                child: AnimatedContainer(
                  duration: FremMotion.stateChange,
                  width: 88,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? scheme.primaryContainer
                        : scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(FremRadius.base),
                    border: Border.all(
                      color: selected
                          ? scheme.primary
                          : scheme.outlineVariant,
                      width: selected ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _AspectMiniIcon(
                        ratio: tpl.aspectRatio,
                        isFree: tpl.id == 'free',
                        color: selected
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        tpl.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontSize: 11,
                              color: selected
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurface,
                            ),
                      ),
                      Text(
                        tpl.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FremTypography.mono(
                          fontSize: 9,
                          color: selected
                              ? scheme.onPrimaryContainer
                                  .withValues(alpha: 0.78)
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CropQuickBtn extends StatelessWidget {
  const _CropQuickBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(FremRadius.full),
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: active ? scheme.primaryContainer : scheme.surfaceContainer,
            shape: BoxShape.circle,
            border: Border.all(
              color: active ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: Icon(
            icon,
            size: 16,
            color:
                active ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _AspectMiniIcon extends StatelessWidget {
  const _AspectMiniIcon({
    required this.ratio,
    required this.isFree,
    required this.color,
  });

  final double? ratio;
  final bool isFree;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (isFree) {
      return Icon(Symbols.crop_free_rounded, size: 16, color: color);
    }
    final r = (ratio ?? 1.0).clamp(0.45, 2.4);
    double w;
    double h;
    if (r >= 1.0) {
      w = 18;
      h = (18 / r).clamp(7.0, 15.0);
    } else {
      h = 15;
      w = (15 * r).clamp(7.0, 18.0);
    }
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(2.5),
        border: Border.all(color: color, width: 1.4),
      ),
    );
  }
}
