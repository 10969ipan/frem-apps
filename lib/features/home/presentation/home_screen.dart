import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/services/photo_library_provider.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final featured = library.photos.first;
    final galleryItems = library.photos.skip(1).toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: const FremWordmark(fontSize: 22),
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
        padding: const EdgeInsets.fromLTRB(
          FremSpacing.pageMargin,
          FremSpacing.gutterSm,
          FremSpacing.pageMargin,
          FremSpacing.gutterLg,
        ),
        children: [
          // Section: Recent Edit Hero
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.recentEdits,
                style: Theme.of(context).textTheme.titleSmall,
              ),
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
          _HeroRecentCard(
            photo: featured,
            config: library.configFor(featured.id),
            dateText: _formatDate(featured.updatedAt),
            editLabel: l10n.navEdit,
            onOpenEditor: () => context.push('/editor/${featured.id}'),
          ),
          const SizedBox(height: FremSpacing.gutterLg),

          // Section: Recent Gallery Photos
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
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: FremSpacing.gutterSm,
              crossAxisSpacing: FremSpacing.gutterSm,
              childAspectRatio: 0.78,
            ),
            itemCount: galleryItems.length,
            itemBuilder: (context, index) {
              final item = galleryItems[index];
              return _GalleryGridTile(
                photo: item,
                config: library.configFor(item.id),
                dateText: _formatDate(item.updatedAt),
                onTap: () => context.push('/editor/${item.id}'),
              );
            },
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

class _GalleryGridTile extends StatelessWidget {
  const _GalleryGridTile({
    required this.photo,
    required this.config,
    required this.dateText,
    required this.onTap,
  });

  final PhotoAsset photo;
  final EditConfig config;
  final String dateText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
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
            Expanded(
              child: FremPhotoThumb(
                asset: photo,
                cacheWidth: 360,
                config: config,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(FremSpacing.gutterXs + 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    photo.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    dateText,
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
  }
}
