import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/export_pipeline.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/export_options.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/frem_photo_thumb.dart';

/// Export completion screen (`ekspor_selesai_frem`).
class ExportDoneScreen extends ConsumerWidget {
  const ExportDoneScreen({required this.photoId, super.key});

  final String photoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final photo = library.photoById(photoId);
    final result = library.lastExportResult;
    final options = library.activeExportOptions;

    final fileName = result?.fileName ??
        '${photo.fileName.replaceAll(RegExp(r'\.[^.]+$'), '')}.${FremExportPipeline.displayExtensionForFormat(options.format)}';
    final sizeText = result?.formattedSizeMb ??
        '${FremExportPipeline.estimateFileSizeMb(photo, options).toStringAsFixed(1)} MB';
    final colorSpaceText = options.colorSpace == ExportColorSpace.displayP3
        ? 'Display P3'
        : 'sRGB';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          onPressed: () => context.go('/home'),
        ),
        centerTitle: true,
        title: Text(
          l10n.exportDoneTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: FremSpacing.pageMargin),
            child: Center(
              child: Text(
                '100%',
                style: FremTypography.mono(
                  fontSize: 12,
                  color: scheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(FremSpacing.pageMargin),
          child: Column(
            children: [
              const Spacer(),
              ClipRRect(
                borderRadius: BorderRadius.circular(FremRadius.lg),
                child: SizedBox(
                  width: 196,
                  height: 248,
                  child: FremPhotoThumb(asset: photo, cacheWidth: 480),
                ),
              ),
              const SizedBox(height: FremSpacing.gutterLg),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle_outline_rounded,
                  size: 24,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: FremSpacing.gutterSm),
              Text(
                l10n.savedToGallery,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: FremSpacing.gutterXs),
              Text(
                '$fileName · $sizeText · $colorSpaceText',
                textAlign: TextAlign.center,
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(FremRadius.full),
                      ),
                    ),
                    onPressed: () {
                      if (result != null) {
                        FremExportPipeline().shareFile(result.outputPath);
                      }
                    },
                    icon: const Icon(Icons.upload_rounded, size: 17),
                    label: Text(l10n.share),
                  ),
                  const SizedBox(width: FremSpacing.gutterSm),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(FremRadius.full),
                        ),
                      ),
                      onPressed: () => context.go('/gallery'),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(l10n.viewInGallery),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
