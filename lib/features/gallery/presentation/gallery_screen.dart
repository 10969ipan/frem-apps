import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_photo_thumb.dart';

enum _GalleryTab { device, savedEdits }

/// Gallery screen (`galeri_frem`) combining the real latest Device Gallery feed
/// (`Foto Perangkat`) and user's non-destructive studio edits (`Hasil Edit`).
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  _GalleryTab _tab = _GalleryTab.device;

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Future<void> _openDeviceAsset(AssetEntity entity) async {
    final resolved =
        await ref.read(deviceGalleryProvider.notifier).resolveToPhotoAsset(entity);
    if (resolved == null || !mounted) return;
    final registered =
        ref.read(photoLibraryProvider.notifier).registerDevicePhoto(resolved);
    if (mounted) {
      context.push('/editor/${registered.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final deviceGallery = ref.watch(deviceGalleryProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: Row(
          children: [
            Text(
              l10n.navGallery,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(width: FremSpacing.gutterXs),
            if (library.photos.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  l10n.readyToExport,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                      ),
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Batch Edit',
            icon: const Icon(Icons.checklist_rounded, size: 22),
            onPressed: () => context.push('/gallery/batch'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Mode switcher: Device Gallery vs Saved Studio Edits
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FremSpacing.pageMargin,
              FremSpacing.gutterXs,
              FremSpacing.pageMargin,
              FremSpacing.gutterXs,
            ),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(FremRadius.full),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  _TabPill(
                    label: 'Foto Perangkat (${deviceGallery.assets.length})',
                    selected: _tab == _GalleryTab.device,
                    onTap: () => setState(() => _tab = _GalleryTab.device),
                  ),
                  _TabPill(
                    label: '${l10n.savedEdits} (${library.photos.length})',
                    selected: _tab == _GalleryTab.savedEdits,
                    onTap: () => setState(() => _tab = _GalleryTab.savedEdits),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _tab == _GalleryTab.device
                ? _buildDeviceGrid(context, deviceGallery)
                : _buildSavedEditsList(context, l10n, library),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceGrid(BuildContext context, DeviceGalleryState gallery) {
    final scheme = Theme.of(context).colorScheme;

    if (gallery.status == GalleryAccessStatus.loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    if (gallery.status == GalleryAccessStatus.denied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(FremSpacing.gutterLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.photo_library_outlined,
                size: 36,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: FremSpacing.gutterSm),
              const Text(
                'Akses Galeri Diperlukan',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                'Berikan izin foto agar Frem dapat menampilkan galeri terbaru dari perangkat Anda.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: FremSpacing.gutterMd),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton(
                    onPressed: () =>
                        ref.read(deviceGalleryProvider.notifier).loadInitial(),
                    child: const Text('Beri Izin'),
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
        ),
      );
    }

    if (gallery.assets.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(deviceGalleryProvider.notifier).loadInitial(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(FremSpacing.gutterXl),
          children: [
            const SizedBox(height: 48),
            Icon(
              Icons.collections_outlined,
              size: 40,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: FremSpacing.gutterSm),
            Text(
              'Belum ada foto di galeri perangkat.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(deviceGalleryProvider.notifier).loadInitial(),
      child: NotificationListener<ScrollNotification>(
        onNotification: (scroll) {
          if (scroll.metrics.pixels >= scroll.metrics.maxScrollExtent - 280) {
            ref.read(deviceGalleryProvider.notifier).loadMore();
          }
          return false;
        },
        child: GridView.builder(
          padding: const EdgeInsets.all(FremSpacing.pageMargin),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: FremSpacing.gutterXs,
            crossAxisSpacing: FremSpacing.gutterXs,
            childAspectRatio: 0.78,
          ),
          itemCount: gallery.assets.length + (gallery.hasMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index >= gallery.assets.length) {
              return const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              );
            }
            final entity = gallery.assets[index];
            return GestureDetector(
              onTap: () => _openDeviceAsset(entity),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(FremRadius.md),
                child: DeviceAssetThumb(entity: entity, thumbSize: 260),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSavedEditsList(
    BuildContext context,
    AppLocalizations l10n,
    PhotoLibraryState library,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final photos = library.photos;

    if (photos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(FremSpacing.gutterLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.auto_fix_high_outlined,
                size: 36,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: FremSpacing.gutterSm),
              Text(
                'Belum ada hasil edit tersimpan',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Pilih foto di tab Foto Perangkat untuk mulai mengedit dan menyimpannya ke daftar siap ekspor.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: FremSpacing.gutterMd),
              FilledButton(
                onPressed: () => setState(() => _tab = _GalleryTab.device),
                child: const Text('Buka Foto Perangkat'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(FremSpacing.pageMargin),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.savedEdits,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              '${photos.length} Berkas',
              style: FremTypography.mono(
                fontSize: 11,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: FremSpacing.gutterSm),
        for (var i = 0; i < photos.length; i++) ...[
          if (i > 0) const SizedBox(height: FremSpacing.gutterSm),
          InkWell(
            borderRadius: BorderRadius.circular(FremRadius.lg),
            onTap: () => context.push('/editor/${photos[i].id}'),
            child: Container(
              padding: const EdgeInsets.all(FremSpacing.gutterSm),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(FremRadius.lg),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(FremRadius.md),
                    child: SizedBox(
                      width: 60,
                      height: 60,
                      child: FremPhotoThumb(
                        asset: photos[i],
                        cacheWidth: 180,
                        config: library.configFor(photos[i].id),
                      ),
                    ),
                  ),
                  const SizedBox(width: FremSpacing.gutterSm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          photos[i].fileName.replaceAll(RegExp(r'\.[^.]+$'), ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${photos[i].exportFormatTag} · ${l10n.readyToExport}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FremTypography.mono(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Update ${_formatDate(photos[i].updatedAt)}',
                          style: FremTypography.mono(
                            fontSize: 11,
                            color: i == 0
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: FremSpacing.gutterXs),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(FremRadius.full),
                      ),
                    ),
                    onPressed: () => context.push('/export/${photos[i].id}'),
                    icon: const Icon(Icons.upload_rounded, size: 15),
                    label: Text(l10n.exportAction),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: FremMotion.stateChange,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? scheme.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(FremRadius.full),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
          ),
        ),
      ),
    );
  }
}
