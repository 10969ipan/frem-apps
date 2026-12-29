import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/models/preset_change_summary.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/copied_preset_banner.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_justified_photo_grid.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import '../../../core/widgets/preset_details_sheet.dart';
import 'editor_workspace_screen.dart';

/// Edit tab hub (`edit_frem`) — hosts the Justified Grid of up to 10 recent edits
/// (with dates + "See More" when > 10), plus ONLY recently-used presets with silent
/// preset copying and change details.
class EditHubScreen extends ConsumerWidget {
  const EditHubScreen({super.key});

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Future<void> _openDeviceAsset(
    BuildContext context,
    WidgetRef ref,
    AssetEntity entity,
  ) async {
    final siblings = ref.read(deviceGalleryProvider).assets;
    final idx = siblings.indexWhere((e) => e.id == entity.id);
    final resolved = await ref
        .read(deviceGalleryProvider.notifier)
        .resolveToPhotoAsset(entity);
    if (resolved == null || !context.mounted) return;
    final studioCopy = await ref
        .read(photoLibraryProvider.notifier)
        .importDevicePhotoAsStudioCopy(resolved);
    if (context.mounted) {
      context.push(
        '/editor/${studioCopy.id}',
        extra: siblings.length > 1 && idx >= 0
            ? EditorSwipePayload(
                deviceEntities: siblings,
                initialDeviceIndex: idx,
              )
            : null,
      );
    }
  }

  void _copyPresetOnly(
    WidgetRef ref,
    EditConfig config,
    String presetName,
  ) {
    ref.read(photoLibraryProvider.notifier).copyPresetToClipboard(
          config,
          label: presetName,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final deviceGallery = ref.watch(deviceGalleryProvider);
    final recentEdits = library.photos.take(10).toList();
    final hasMoreThan10 = library.photos.length > 10;
    final latest = recentEdits.firstOrNull;
    final recentPresets = library.recentPresets;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: Text(
          l10n.navEdit,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        actions: [
          IconButton(
            tooltip: l10n.trImport,
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 22),
            onPressed: () async {
              final imported = await ref
                  .read(photoLibraryProvider.notifier)
                  .importFromGallery();
              if (imported != null && context.mounted) {
                context.push('/editor/${imported.id}');
              }
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: FremSpacing.gutterLg),
        children: [
          // Slim top banner when preset is copied ("Preset tersalin: ...")
          const CopiedPresetBanner(),

          // Section 1: Recent Edits (up to 10 in Justified Grid + dates + See More)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FremSpacing.pageMargin,
              FremSpacing.gutterSm,
              FremSpacing.pageMargin,
              FremSpacing.gutterXs,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.recentEdits,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (hasMoreThan10)
                  GestureDetector(
                    onTap: () => context.go('/gallery?tab=saved'),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${l10n.trSeeMore} (${library.photos.length})',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: scheme.primary,
                                  ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: scheme.primary,
                        ),
                      ],
                    ),
                  )
                else if (latest != null)
                  Text(
                    '${recentEdits.length} ${l10n.trPhotos}',
                    style: FremTypography.mono(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),

          if (recentEdits.isNotEmpty) ...[
            FremJustifiedPhotoGrid<PhotoAsset>(
              items: recentEdits,
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              targetRowHeight: 152,
              spacing: 3,
              aspectRatioOf: (p) =>
                  p.width > 0 && p.height > 0 ? p.width / p.height : 0.8,
              itemBuilder: (context, item, _) {
                return GestureDetector(
                  onTap: () => context.push('/editor/${item.id}'),
                  onLongPress: () => _copyPresetOnly(
                    ref,
                    library.configFor(item.id),
                    item.presetLabel,
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FremPhotoThumb(
                        asset: item,
                        cacheWidth: 420,
                        config: library.configFor(item.id),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.74),
                                Colors.transparent,
                              ],
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  DeviceAssetThumb.formatShortDate(
                                    item.updatedAt,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FremTypography.mono(
                                    fontSize: 9.5,
                                    color: Colors.white.withValues(alpha: 0.92),
                                  ),
                                ),
                              ),
                              if (item.presetLabel.toLowerCase() != 'natural')
                                Text(
                                  item.presetLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        fontSize: 9.5,
                                        color: Colors.white70,
                                      ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (hasMoreThan10)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  FremSpacing.pageMargin,
                  6,
                  FremSpacing.pageMargin,
                  0,
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => context.go('/gallery?tab=saved'),
                    icon: const Icon(Icons.collections_outlined, size: 16),
                    label: Text('${l10n.trSeeMore} (${library.photos.length})'),
                  ),
                ),
              ),
          ] else
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: FremSpacing.pageMargin,
              ),
              child: Container(
                padding: const EdgeInsets.all(FremSpacing.gutterLg),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(FremRadius.lg),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    Icon(Icons.tune_rounded, size: 32, color: scheme.primary),
                    const SizedBox(height: FremSpacing.gutterSm),
                    Text(
                      l10n.trStudioReady,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.trStudioReadyDesc,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: FremSpacing.gutterMd),
                    FilledButton.icon(
                      onPressed: () async {
                        final imported = await ref
                            .read(photoLibraryProvider.notifier)
                            .importFromGallery();
                        if (imported != null && context.mounted) {
                          context.push('/editor/${imported.id}');
                        }
                      },
                      icon: const Icon(Icons.add_photo_alternate_outlined,
                          size: 17),
                      label: Text(l10n.trChooseDevicePhoto),
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: FremSpacing.gutterLg),

          // Section 2: ONLY Recently Used Presets + Silent Copy + Details Inspector
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FremSpacing.pageMargin,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.trRecentPresetsUsed,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      '${recentPresets.length} ${l10n.trUsedCount}',
                      style: FremTypography.mono(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: FremSpacing.gutterSm),
                if (recentPresets.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(FremSpacing.gutterMd),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(FremRadius.lg),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: FremSpacing.gutterSm),
                        Expanded(
                          child: Text(
                            l10n.trNoRecentPresets,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  SizedBox(
                    height: 152,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: recentPresets.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: FremSpacing.gutterXs),
                      itemBuilder: (context, i) {
                        final recent = recentPresets[i];
                        final isCopied =
                            library.copiedPresetName == recent.name;
                        return Container(
                          width: 120,
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(FremRadius.md),
                            border: Border.all(
                              color: isCopied
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                              width: isCopied ? 1.5 : 1.0,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    GestureDetector(
                                      onTap: () {
                                        if (latest != null) {
                                          ref
                                              .read(
                                                  photoLibraryProvider.notifier)
                                              .savePhotoConfig(
                                                latest.id,
                                                recent.config.copyWith(
                                                  crop: library
                                                      .configFor(latest.id)
                                                      .crop,
                                                ),
                                              );
                                          context.push('/editor/${latest.id}');
                                        } else {
                                          _copyPresetOnly(
                                            ref,
                                            recent.config,
                                            recent.name,
                                          );
                                        }
                                      },
                                      child: latest != null
                                          ? FremPhotoThumb(
                                              asset: latest,
                                              cacheWidth: 220,
                                              config: recent.config,
                                            )
                                          : Container(
                                              color: scheme.surfaceContainer,
                                              alignment: Alignment.center,
                                              child: Icon(
                                                Icons.style_outlined,
                                                color: scheme.primary,
                                              ),
                                            ),
                                    ),
                                    Positioned(
                                      top: 4,
                                      right: 4,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          final matchedPreset = library
                                              .allPresets
                                              .where((p) =>
                                                  p.id == recent.presetId)
                                              .firstOrNull;
                                          final changes =
                                              matchedPreset != null &&
                                                      matchedPreset
                                                              .customConfig ==
                                                          null
                                                  ? [
                                                      ...PresetChangeSummary
                                                          .builtInChangesFor(
                                                        matchedPreset.id,
                                                      ),
                                                      ...PresetChangeSummary
                                                          .fromConfig(
                                                        recent.config,
                                                      ).where((c) =>
                                                          c.category !=
                                                              'Filter' &&
                                                          c.category != 'Umum'),
                                                    ]
                                                  : PresetChangeSummary
                                                      .fromConfig(
                                                      recent.config,
                                                    );
                                          showPresetDetailsSheet(
                                            context: context,
                                            title:
                                                '${l10n.trDetail} · ${recent.name}',
                                            subtitle:
                                                _formatDate(recent.usedAt),
                                            changes: changes,
                                          );
                                        },
                                        child: Container(
                                          width: 22,
                                          height: 22,
                                          decoration: BoxDecoration(
                                            color: Colors.black
                                                .withValues(alpha: 0.65),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.info_outline_rounded,
                                            size: 13,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(7, 5, 7, 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      recent.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(fontSize: 11),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _formatDate(recent.usedAt),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: FremTypography.mono(
                                        fontSize: 9,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(
                                          FremRadius.full),
                                      onTap: () => _copyPresetOnly(
                                        ref,
                                        recent.config,
                                        recent.name,
                                      ),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: isCopied
                                              ? scheme.primaryContainer
                                              : scheme.surfaceContainer,
                                          borderRadius: BorderRadius.circular(
                                              FremRadius.full),
                                          border: Border.all(
                                            color: isCopied
                                                ? scheme.primary
                                                : scheme.outlineVariant,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              isCopied
                                                  ? Icons.check_rounded
                                                  : Icons.copy_rounded,
                                              size: 11,
                                              color: isCopied
                                                  ? scheme.onPrimaryContainer
                                                  : scheme.primary,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              isCopied
                                                  ? l10n.trCopied
                                                  : l10n.trCopy,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(
                                                    fontSize: 10,
                                                    color: isCopied
                                                        ? scheme
                                                            .onPrimaryContainer
                                                        : scheme.primary,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                if (latest == null && deviceGallery.assets.isNotEmpty) ...[
                  const SizedBox(height: FremSpacing.gutterLg),
                  Text(
                    l10n.trLatestDevicePhotos,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: FremSpacing.gutterSm),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: FremSpacing.gutterXs,
                      crossAxisSpacing: FremSpacing.gutterXs,
                    ),
                    itemCount: deviceGallery.assets.take(9).length,
                    itemBuilder: (context, index) {
                      final entity = deviceGallery.assets[index];
                      return GestureDetector(
                        onTap: () => _openDeviceAsset(context, ref, entity),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(FremRadius.md),
                          child: DeviceAssetThumb(
                            entity: entity,
                            thumbSize: 220,
                            showDateLabel: true,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
