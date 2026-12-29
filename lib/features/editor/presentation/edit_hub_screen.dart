import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/frem_photo_thumb.dart';

/// Edit tab hub (`edit_frem`) with quick resume on latest photo and
/// one-tap recommended presets.
class EditHubScreen extends ConsumerWidget {
  const EditHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final latest = library.photos.first;
    final recommended = StudioPreset.builtIn.skip(1).toList(); // Filmic, Noir, Nordic, Cobalt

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
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Diperbarui ${latest.updatedAt.day} Des ${latest.updatedAt.year} · '
                                '${latest.updatedAt.hour.toString().padLeft(2, '0')}:'
                                '${latest.updatedAt.minute.toString().padLeft(2, '0')}',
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
                        ref.read(photoLibraryProvider.notifier).savePhotoConfig(
                              latest.id,
                              current.copyWith(
                                preset: current.preset
                                    .copyWith(presetId: preset.id),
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
        ],
      ),
    );
  }
}
