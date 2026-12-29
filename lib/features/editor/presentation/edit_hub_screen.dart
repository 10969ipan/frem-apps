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

/// Edit tab hub (`edit_frem`) — starts cleanly empty when no edits exist and
/// offers 1-tap access to recent device photos.
class EditHubScreen extends ConsumerWidget {
  const EditHubScreen({super.key});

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final deviceGallery = ref.watch(deviceGalleryProvider);
    final latest = library.photos.firstOrNull;
    final recommended = StudioPreset.builtIn.skip(1).toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: Text(
          l10n.navEdit,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        actions: [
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
                                  '${latest.width} × ${latest.height} · ISO ${latest.iso} · ${latest.aperture}',
                                  style: FremTypography.mono(
                                    fontSize: 11,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.tune_rounded, color: scheme.primary),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: FremSpacing.gutterLg),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.recommendedPresets,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  '${recommended.length} Preset',
                  style: FremTypography.mono(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: FremSpacing.gutterSm),
            SizedBox(
              height: 112,
              child: Row(
                children: [
                  for (var i = 0; i < recommended.length; i++) ...[
                    if (i > 0) const SizedBox(width: FremSpacing.gutterXs),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          final preset = recommended[i];
                          final current = library.configFor(latest.id);
                          ref
                              .read(photoLibraryProvider.notifier)
                              .savePhotoConfig(
                                latest.id,
                                current.copyWith(
                                  preset: PresetAdjustment(
                                    presetId: preset.id,
                                    intensity: current.preset.intensity,
                                    shaderIndex: preset.shaderIndex,
                                  ),
                                ),
                              );
                          context.push('/editor/${latest.id}');
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(FremRadius.md),
                            border: Border.all(
                              color: latest.presetLabel.toLowerCase() ==
                                      recommended[i].id
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              Expanded(
                                child: FremPhotoThumb(
                                  asset: latest,
                                  cacheWidth: 200,
                                  presetId: recommended[i].id,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 5),
                                child: Text(
                                  recommended[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: latest.presetLabel.toLowerCase() ==
                                                recommended[i].id
                                            ? scheme.primary
                                            : scheme.onSurface,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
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
                    'Pilih foto dari galeri perangkat Anda untuk mulai mengedit cahaya, kurva RGB, HSL, optika lensa, dan RAW.',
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
            if (deviceGallery.assets.isNotEmpty) ...[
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
                      child: DeviceAssetThumb(entity: entity, thumbSize: 220),
                    ),
                  );
                },
              ),
            ],
          ],
        ],
      ),
    );
  }
}
