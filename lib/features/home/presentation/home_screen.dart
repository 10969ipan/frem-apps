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

  Future<PhotoAsset?> _pickOrUseLatest(
    BuildContext context,
    WidgetRef ref, {
    bool alwaysPick = false,
  }) async {
    final library = ref.read(photoLibraryProvider);
    if (!alwaysPick && library.photos.isNotEmpty) {
      final choice = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.history_rounded),
                title: const Text('Gunakan Foto Terakhir'),
                subtitle: Text(library.photos.first.fileName),
                onTap: () => Navigator.of(ctx).pop('latest'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.add_photo_alternate_outlined),
                title: const Text('Pilih Foto Baru dari Perangkat'),
                onTap: () => Navigator.of(ctx).pop('pick'),
              ),
            ],
          ),
        ),
      );
      if (choice == 'latest') return library.photos.first;
      if (choice != 'pick') return null;
    }
    return ref.read(photoLibraryProvider.notifier).importFromGallery();
  }

  Future<void> _openToolOnPhoto(
    BuildContext context,
    WidgetRef ref, {
    required String tab,
    bool autoLight = false,
  }) async {
    final asset = await _pickOrUseLatest(context, ref);
    if (asset == null || !context.mounted) return;
    final query = autoLight ? '?tab=$tab&autoLight=1' : '?tab=$tab';
    context.push('/editor/${asset.id}$query');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final recentPhotos = library.photos.take(10).toList();
    final featured = recentPhotos.firstOrNull;
    final hasMoreThan10 = library.photos.length > 10;

    final studioFeatures = [
      (
        title: 'Kolase',
        subtitle: 'Gabung 2–4 foto',
        icon: Icons.grid_view_rounded,
        onTap: () => context.push('/tools/collage'),
      ),
      (
        title: 'Cahaya Otomatis',
        subtitle: 'Koreksi EV & nada',
        icon: Icons.auto_fix_high_rounded,
        onTap: () => _openToolOnPhoto(
          context,
          ref,
          tab: 'light',
          autoLight: true,
        ),
      ),
      (
        title: 'Setel Warna',
        subtitle: 'HSL & temperatur',
        icon: Icons.palette_outlined,
        onTap: () => _openToolOnPhoto(context, ref, tab: 'color'),
      ),
      (
        title: 'Poles Wajah',
        subtitle: 'Haluskan & cerahkan',
        icon: Icons.face_retouching_natural_outlined,
        onTap: () => _openToolOnPhoto(context, ref, tab: 'retouch'),
      ),
      (
        title: 'Kelola Preset',
        subtitle: '${library.allPresets.length} preset siap',
        icon: Icons.style_outlined,
        onTap: () => context.push('/tools/presets'),
      ),
      (
        title: 'Hapus Objek',
        subtitle: 'Kuas bersih otomatis',
        icon: Icons.cleaning_services_outlined,
        onTap: () => context.push('/tools/object-removal'),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: const FremLogo(height: 22),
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
          // Section 1: Recent Edits (up to 10 photos with dates + "Lihat Selengkapnya" if > 10)
          Row(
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
                        'Lihat Selengkapnya (${library.photos.length})',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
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
              else if (featured != null)
                Text(
                  '${recentPhotos.length} Foto · ${_formatDate(featured.updatedAt)}',
                  style: FremTypography.mono(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: FremSpacing.gutterSm),
          if (featured != null) ...[
            _HeroRecentCard(
              photo: featured,
              config: library.configFor(featured.id),
              dateText: _formatDate(featured.updatedAt),
              editLabel: l10n.navEdit,
              onOpenEditor: () => context.push('/editor/${featured.id}'),
            ),
            if (recentPhotos.length > 1) ...[
              const SizedBox(height: FremSpacing.gutterSm),
              SizedBox(
                height: 152,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount:
                      (recentPhotos.length - 1) + (hasMoreThan10 ? 1 : 0),
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: FremSpacing.gutterXs),
                  itemBuilder: (context, idx) {
                    if (idx >= recentPhotos.length - 1) {
                      return GestureDetector(
                        onTap: () => context.go('/gallery?tab=saved'),
                        child: Container(
                          width: 112,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(FremRadius.md),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 22,
                                color: scheme.primary,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Lihat Selengkapnya',
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(color: scheme.primary),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '+${library.photos.length - 10} lainnya',
                                style: FremTypography.mono(
                                  fontSize: 10,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    final item = recentPhotos[idx + 1];
                    return GestureDetector(
                      onTap: () => context.push('/editor/${item.id}'),
                      child: Container(
                        width: 112,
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
                                asset: item,
                                cacheWidth: 240,
                                config: library.configFor(item.id),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(7, 5, 7, 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.fileName
                                        .replaceAll(RegExp(r'\.[^.]+$'), ''),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(fontSize: 11),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _formatDate(item.updatedAt),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: FremTypography.mono(
                                      fontSize: 9.5,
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
                ),
              ),
            ],
            if (hasMoreThan10) ...[
              const SizedBox(height: FremSpacing.gutterXs),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => context.go('/gallery?tab=saved'),
                  icon: const Icon(Icons.collections_outlined, size: 16),
                  label: Text(
                    'Lihat Selengkapnya (${library.photos.length} foto)',
                  ),
                ),
              ),
            ],
          ] else
            _EmptyHeroCard(
              onPickPhoto: () async {
                final imported = await ref
                    .read(photoLibraryProvider.notifier)
                    .importFromGallery();
                if (imported != null && context.mounted) {
                  context.push('/editor/${imported.id}');
                }
              },
            ),

          const SizedBox(height: FremSpacing.gutterLg),

          // Section 2: Studio Quick Features (6 tools)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Fitur Studio',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                '6 Alat',
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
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
              childAspectRatio: 1.55,
            ),
            itemCount: studioFeatures.length,
            itemBuilder: (context, index) {
              final f = studioFeatures[index];
              return _StudioFeatureCard(
                icon: f.icon,
                title: f.title,
                subtitle: f.subtitle,
                onTap: f.onTap,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StudioFeatureCard extends StatelessWidget {
  const _StudioFeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.lg),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(FremSpacing.gutterSm + 2),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(FremRadius.lg),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(FremRadius.base),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Icon(icon, size: 18, color: scheme.primary),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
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
            'Pilih foto dari perangkat atau gunakan salah satu fitur studio di bawah untuk memulai.',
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
