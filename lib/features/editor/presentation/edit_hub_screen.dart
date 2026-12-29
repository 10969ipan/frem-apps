import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_photo_thumb.dart';

/// Edit tab hub (`edit_frem`) — displays ONLY recently-used presets (never all
/// unvisited presets) plus 1-tap Copy Preset -> Paste to multiple gallery photos.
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
    final resolved =
        await ref.read(deviceGalleryProvider.notifier).resolveToPhotoAsset(entity);
    if (resolved == null || !context.mounted) return;
    final registered =
        ref.read(photoLibraryProvider.notifier).registerDevicePhoto(resolved);
    if (context.mounted) {
      context.push('/editor/${registered.id}');
    }
  }

  void _copyAndOpenBatchPaste(
    BuildContext context,
    WidgetRef ref,
    EditConfig config,
    String presetName,
  ) {
    ref.read(photoLibraryProvider.notifier).copyPresetToClipboard(
          config,
          label: presetName,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Preset "$presetName" disalin. Pilih foto untuk menempel.',
        ),
      ),
    );
    context.push('/gallery/batch?pasteMode=1');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final deviceGallery = ref.watch(deviceGalleryProvider);
    final latest = library.photos.firstOrNull;
    final recentPresets = library.recentPresets;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: Text(
          l10n.navEdit,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        actions: [
          if (library.hasCopiedPreset)
            TextButton.icon(
              onPressed: () => context.push('/gallery/batch?pasteMode=1'),
              icon: const Icon(Icons.content_paste_rounded, size: 16),
              label: const Text('Tempel'),
            ),
          IconButton(
            tooltip: 'Import Foto',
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
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        children: [
          if (latest != null) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.recentEdits,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                GestureDetector(
                  onTap: () => context.push('/editor/${latest.id}'),
                  child: Text(
                    l10n.tapToEdit,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: FremSpacing.gutterSm),
            GestureDetector(
              onTap: () => context.push('/editor/${latest.id}'),
              child: Container(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(FremRadius.lg),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(
                      aspectRatio: 1.08,
                      child: FremPhotoThumb(
                        asset: latest,
                        cacheWidth: 720,
                        config: library.configFor(latest.id),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(FremSpacing.gutterSm),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  latest.fileName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Preset ${latest.presetLabel} · ${_formatDate(latest.updatedAt)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FremTypography.mono(
                                    fontSize: 11,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(FremRadius.full),
                              ),
                            ),
                            onPressed: () => _copyAndOpenBatchPaste(
                              context,
                              ref,
                              library.configFor(latest.id),
                              latest.presetLabel,
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 14),
                            label: const Text('Salin Preset'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: FremSpacing.gutterLg),
          ] else ...[
            // Clean empty state when user has not edited any photo yet
            Container(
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
                    'Studio Editor Siap',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pilih foto dari galeri perangkat Anda untuk mulai mengedit cahaya, kurva RGB, HSL, crop, optika lensa, dan RAW.',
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
                    icon: const Icon(Icons.add_photo_alternate_outlined, size: 17),
                    label: const Text('Pilih Foto dari Perangkat'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FremSpacing.gutterLg),
          ],

          // Section: ONLY Recently Used Presets + Copy-Paste to Multiple Photos
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Preset Terakhir Digunakan',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                '${recentPresets.length} Digunakan',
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
                      'Belum ada preset yang baru digunakan. Terapkan preset di Editor agar muncul di sini dan siap disalin ke banyak foto.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            SizedBox(
              height: 152,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recentPresets.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: FremSpacing.gutterXs),
                itemBuilder: (context, i) {
                  final recent = recentPresets[i];
                  final isCopied = library.copiedPresetName == recent.name;
                  return Container(
                    width: 124,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(FremRadius.md),
                      border: Border.all(
                        color:
                            isCopied ? scheme.primary : scheme.outlineVariant,
                        width: isCopied ? 1.5 : 1.0,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              if (latest != null) {
                                ref
                                    .read(photoLibraryProvider.notifier)
                                    .savePhotoConfig(
                                      latest.id,
                                      recent.config.copyWith(
                                        crop: library.configFor(latest.id).crop,
                                      ),
                                    );
                                context.push('/editor/${latest.id}');
                              } else {
                                _copyAndOpenBatchPaste(
                                  context,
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
                                borderRadius:
                                    BorderRadius.circular(FremRadius.full),
                                onTap: () => _copyAndOpenBatchPaste(
                                  context,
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
                                    color: scheme.surfaceContainer,
                                    borderRadius:
                                        BorderRadius.circular(FremRadius.full),
                                    border: Border.all(
                                      color: isCopied
                                          ? scheme.primary
                                          : scheme.outlineVariant,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.copy_rounded,
                                        size: 11,
                                        color: scheme.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Salin & Tempel',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              fontSize: 10,
                                              color: scheme.primary,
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
            const SizedBox(height: FremSpacing.gutterSm),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(FremRadius.full),
                ),
              ),
              onPressed: () {
                final pick = recentPresets.first;
                _copyAndOpenBatchPaste(
                  context,
                  ref,
                  pick.config,
                  pick.name,
                );
              },
              icon: const Icon(Icons.content_paste_go_rounded, size: 17),
              label: Text(
                'Salin "${recentPresets.first.name}" & Tempel ke Banyak Foto',
              ),
            ),
          ],

          if (latest == null && deviceGallery.assets.isNotEmpty) ...[
            const SizedBox(height: FremSpacing.gutterLg),
            Text(
              'Foto Terbaru di Perangkat',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: FremSpacing.gutterSm),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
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
    );
  }
}
