import '../../editor/creative/canvas_studio.dart';
import '../../../core/services/collage_projects.dart';
import '../../tools/presentation/collage_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/services/app_startup.dart';
import '../../../core/widgets/workspace_picker.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/copied_preset_banner.dart';
import '../../../core/widgets/camera_button.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import 'studio_feature_preview.dart';

/// Home screen — clean focus showing ONLY the single most recent edit hero card
/// (full recent edits grid lives on the Edit tab) plus 6 Studio Quick Tools.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _formatDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Future<PhotoAsset?> _pickOrUseLatest(
    BuildContext context,
    WidgetRef ref, {
    bool alwaysPick = false,
  }) async {
    final l10n = AppLocalizations.of(context);
    final library = ref.read(photoLibraryProvider);
    if (!alwaysPick && library.photos.isNotEmpty) {
      final choice = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Symbols.history_rounded),
                title: Text(l10n.trUseLatestPhoto),
                subtitle: Text(library.photos.first.fileName),
                onTap: () => Navigator.of(ctx).pop('latest'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Symbols.add_photo_alternate_rounded),
                title: Text(l10n.trPickNewPhoto),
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
    final featured = library.photos.firstOrNull;
    final project = ref.watch(collageProjectsProvider).firstOrNull;
    final showProject =
        project != null &&
        (featured == null || project.updatedAt.isAfter(featured.updatedAt));

    final basic = ref.watch(workspaceProvider) == WorkspaceMode.basic;
    final studioFeatures = [
      (
        kind: StudioFeatureSampleKind.collage,
        title: l10n.trToolCollage,
        subtitle: l10n.trToolCollageSub,
        icon: Symbols.grid_view_rounded,
        onTap: () => context.push('/tools/collage'),
      ),
      (
        kind: StudioFeatureSampleKind.autoLight,
        title: l10n.trToolAutoLight,
        subtitle: l10n.trToolAutoLightSub,
        icon: Symbols.auto_fix_high_rounded,
        onTap: () =>
            _openToolOnPhoto(context, ref, tab: 'light', autoLight: true),
      ),
      (
        kind: StudioFeatureSampleKind.colorGrade,
        title: l10n.trToolColor,
        subtitle: basic ? l10n.temperatureLabel : l10n.trToolColorSub,
        icon: Symbols.palette_rounded,
        onTap: () => _openToolOnPhoto(context, ref, tab: 'color'),
      ),
      (
        kind: StudioFeatureSampleKind.retouch,
        title: l10n.trToolRetouch,
        subtitle: l10n.trToolRetouchSub,
        icon: Symbols.face_retouching_natural_rounded,
        onTap: () => _openToolOnPhoto(context, ref, tab: 'retouch'),
      ),
      if (!basic)
        (
          kind: StudioFeatureSampleKind.presets,
          title: l10n.trToolPresets,
          subtitle: '${library.allPresets.length} ${l10n.trToolPresetsSub}',
          icon: Symbols.style_rounded,
          onTap: () => context.push('/tools/presets'),
        ),
      (
        kind: StudioFeatureSampleKind.backgroundRemoval,
        title: l10n.trToolBgRemoval,
        subtitle: l10n.trToolBgRemovalSub,
        icon: Symbols.content_cut_rounded,
        onTap: () => _openToolOnPhoto(context, ref, tab: 'bg'),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: Row(
          children: [
            const FremLogo(height: 22),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                ref.watch(workspaceProvider).label,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
        actions: [
          if (!basic)
            IconButton(
              tooltip: 'Studio Canvas',
              onPressed: () => openCanvas(context),
              icon: const Icon(Icons.dashboard_customize_outlined),
            ),
          const CameraButton(),
          IconButton(
            tooltip: l10n.trImport,
            icon: const Icon(Symbols.add_photo_alternate_rounded, size: 22),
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
          const CopiedPresetBanner(margin: EdgeInsets.only(bottom: 10)),

          // Section 1: Single Latest Edit Hero Card ONLY (full list lives on Edit tab)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.recentEdits,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (showProject || featured != null)
                Text(
                  _formatDate(
                    showProject ? project.updatedAt : featured!.updatedAt,
                  ),
                  style: FremTypography.mono(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: FremSpacing.gutterSm),
          if (showProject)
            CollageCard(project, hero: true)
          else if (featured != null)
            _HeroRecentCard(
              photo: featured,
              config: library.configFor(featured.id),
              dateText: _formatDate(featured.updatedAt),
              editLabel: l10n.navEdit,
              onOpenEditor: () => context.push('/editor/${featured.id}'),
            )
          else
            _EmptyHeroCard(
              title: l10n.trNoRecentEdits,
              subtitle: basic
                  ? l10n.trChooseDevicePhoto
                  : l10n.trNoRecentEditsDesc,
              buttonLabel: l10n.trChoosePhoto,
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

          // Section 2: Studio Quick Features
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                basic ? l10n.trQuickTools : l10n.trStudioFeatures,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                basic ? '${studioFeatures.length}' : l10n.trSevenTools,
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: FremSpacing.gutterSm),
          if (!basic) ...[
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(Icons.dashboard_customize_outlined,color:Theme.of(context).brightness==Brightness.dark?Colors.white:Theme.of(context).colorScheme.onSurface),
                title: const Text('Studio Canvas'),
                subtitle: Text(l10n.trCanvasHint),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openCanvas(context),
              ),
            ),
            const SizedBox(height: FremSpacing.gutterSm),
          ],
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: FremSpacing.gutterSm,
              crossAxisSpacing: FremSpacing.gutterSm,
              childAspectRatio: 0.96,
            ),
            itemCount: studioFeatures.length,
            itemBuilder: (context, index) {
              final f = studioFeatures[index];
              return StudioFeatureSampleCard(
                kind: f.kind,
                icon: f.icon,
                title: f.title,
                subtitle: f.subtitle,
                beforeLabel: l10n.trBeforeShort,
                afterLabel: l10n.trAfterShort,
                onTap: f.onTap,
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
                          '${photo.presetLabel} · $dateText',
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
                    icon: const Icon(Symbols.tune_rounded, size: 16),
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

class _EmptyHeroCard extends StatelessWidget {
  const _EmptyHeroCard({
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onPickPhoto,
  });

  final String title;
  final String subtitle;
  final String buttonLabel;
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
              Symbols.add_photo_alternate_rounded,
              size: 22,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: FremSpacing.gutterSm),
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            subtitle,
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
            icon: const Icon(Symbols.photo_rounded, size: 17),
            label: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}
