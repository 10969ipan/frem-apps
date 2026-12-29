import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_photo_thumb.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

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

  Future<void> _pickPhoto(BuildContext context, WidgetRef ref) async {
    final imported =
        await ref.read(photoLibraryProvider.notifier).importFromGallery();
    if (imported != null && context.mounted) {
      context.push('/editor/${imported.id}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final deviceGallery = ref.watch(deviceGalleryProvider);
    final featured = library.photos.firstOrNull;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: const FremWordmark(fontSize: 22),
        actions: [
          IconButton(
            tooltip: 'Import Foto',
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 22),
            onPressed: () => _pickPhoto(context, ref),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(deviceGalleryProvider.notifier).loadInitial(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            FremSpacing.pageMargin,
            FremSpacing.gutterSm,
            FremSpacing.pageMargin,
            FremSpacing.gutterLg,
          ),
          children: [
            // Section 1: Recent Edit Hero (Empty State by default)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.recentEdits,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (featured != null)
                  Text(
                    _formatDate(featured.updatedAt),
                    style: FremTypography.mono(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: FremSpacing.gutterSm),
            if (featured != null)
              _HeroRecentCard(
                photo: featured,
                config: library.configFor(featured.id),
                dateText: _formatDate(featured.updatedAt),
                editLabel: l10n.navEdit,
                onOpenEditor: () => context.push('/editor/${featured.id}'),
              )
            else
              _EmptyHeroCard(onPickPhoto: () => _pickPhoto(context, ref)),

            const SizedBox(height: FremSpacing.gutterLg),

            // Section 2: Real Latest Photos from Device Gallery
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.recentGalleryPhotos,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                GestureDetector(
                  onTap: () => context.go('/gallery'),
                  child: Text(
                    l10n.viewAll,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: FremSpacing.gutterSm),
            _buildDeviceGallerySection(context, ref, deviceGallery),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceGallerySection(
    BuildContext context,
    WidgetRef ref,
    DeviceGalleryState gallery,
  ) {
    final scheme = Theme.of(context).colorScheme;

    if (gallery.status == GalleryAccessStatus.loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    if (gallery.status == GalleryAccessStatus.denied) {
      return Container(
        padding: const EdgeInsets.all(FremSpacing.gutterMd),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(FremRadius.lg),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 28,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: FremSpacing.gutterXs),
            Text(
              'Izinkan akses galeri untuk menampilkan foto terbaru di perangkat Anda.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: FremSpacing.gutterSm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton(
                  onPressed: () =>
                      ref.read(deviceGalleryProvider.notifier).loadInitial(),
                  child: const Text('Beri Izin Galeri'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => ref
                      .read(deviceGalleryProvider.notifier)
                      .openAppSettings(),
                  child: const Text('Pengaturan'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (gallery.assets.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(FremSpacing.gutterLg),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(FremRadius.lg),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          children: [
            Icon(
              Icons.collections_outlined,
              size: 28,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: FremSpacing.gutterXs),
            Text(
              'Belum ada foto ditemukan di galeri perangkat.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      );
    }

    final previewItems = gallery.assets.take(6).toList();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: FremSpacing.gutterSm,
        crossAxisSpacing: FremSpacing.gutterSm,
        childAspectRatio: 0.80,
      ),
      itemCount: previewItems.length,
      itemBuilder: (context, index) {
        final entity = previewItems[index];
        final title = (entity.title ?? 'Foto').replaceAll(RegExp(r'\.[^.]+$'), '');
        return GestureDetector(
          onTap: () => _openDeviceAsset(context, ref, entity),
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(FremRadius.md),
              border: Border.all(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: DeviceAssetThumb(entity: entity, thumbSize: 320)),
                Padding(
                  padding: const EdgeInsets.all(FremSpacing.gutterXs + 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatDate(entity.createDateTime),
                        style: FremTypography.mono(
                          fontSize: 10,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EmptyHeroCard extends StatelessWidget {
  const _EmptyHeroCard({required this.onPickPhoto});

  final VoidCallback onPickPhoto;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FremSpacing.gutterMd,
        vertical: FremSpacing.gutterLg,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(FremRadius.lg),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              shape: BoxShape.circle,
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Icon(
              Icons.add_photo_alternate_outlined,
              size: 22,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: FremSpacing.gutterSm),
          Text(
            'Belum ada hasil edit',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Pilih foto dari galeri perangkat atau ketuk salah satu foto terbaru di bawah untuk mulai mengedit.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: FremSpacing.gutterMd),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FremRadius.full),
              ),
            ),
            onPressed: onPickPhoto,
            icon: const Icon(Icons.photo_outlined, size: 17),
            label: const Text('Pilih Foto'),
          ),
        ],
      ),
    );
  }
}

class _HeroRecentCard extends StatelessWidget {
  const _HeroRecentCard({
    required this.photo,
    required this.config,
    required this.dateText,
    required this.editLabel,
    required this.onOpenEditor,
  });

  final PhotoAsset photo;
  final EditConfig config;
  final String dateText;
  final String editLabel;
  final VoidCallback onOpenEditor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onOpenEditor,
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
              aspectRatio: 16 / 10,
              child: FremPhotoThumb(
                asset: photo,
                cacheWidth: 720,
                config: config,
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
                          photo.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Preset ${photo.presetLabel} · $dateText',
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
                  const SizedBox(width: FremSpacing.gutterXs),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(FremRadius.full),
                      ),
                    ),
                    onPressed: onOpenEditor,
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: Text(editLabel),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
