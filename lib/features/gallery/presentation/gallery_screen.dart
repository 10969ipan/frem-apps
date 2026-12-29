import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/frem_photo_thumb.dart';

/// Saved gallery screen (`galeri_frem`) with quick single export and entry
/// into multi-select Batch Edit mode (`galeri_batch_edit`).
class GalleryScreen extends ConsumerWidget {
  const GalleryScreen({super.key});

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
    final photos = library.photos;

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
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
      body: ListView(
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
      ),
    );
  }
}
