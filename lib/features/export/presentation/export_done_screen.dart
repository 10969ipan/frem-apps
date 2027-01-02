import 'dart:io';
import '../../../core/services/android_gallery.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/export_pipeline.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/export_options.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/frem_live_edited_preview.dart';

/// Export completion screen (`ekspor_selesai_frem`) displaying the actual
/// exported image file, real gallery save status, and working Share action.
class ExportDoneScreen extends ConsumerWidget {
  const ExportDoneScreen({required this.photoId, super.key});

  final String photoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final photo = library.photoById(photoId);
    if (photo == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.exportDoneTitle)),
        body: Center(
          child: FilledButton(
            onPressed: () => context.go('/home'),
            child: const Text('Kembali ke Beranda'),
          ),
        ),
      );
    }
    final config = library.configFor(photo.id);
    final result = library.lastExportResult;
    final options = library.activeExportOptions;

    final fileName = result?.fileName ??
        '${photo.fileName.replaceAll(RegExp(r'\.[^.]+$'), '')}.${FremExportPipeline.displayExtensionForFormat(options.format)}';
    final sizeText = result?.formattedSizeMb ??
        '${FremExportPipeline.estimateFileSizeMb(photo, options).toStringAsFixed(1)} MB';
    final colorSpaceText = options.colorSpace == ExportColorSpace.displayP3
        ? 'Display P3'
        : 'sRGB';

    final exportedFile =
        result != null && File(result.outputPath).existsSync()
            ? File(result.outputPath)
            : null;
    final savedOk = result?.savedToDeviceGallery ?? true;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Symbols.arrow_back_rounded, size: 20),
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
              SizedBox(
                width: 236,
                height: 268,
                child: exportedFile != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(FremRadius.lg),
                        child: Container(
                          color: scheme.surfaceContainerLowest,
                          child: Image.file(
                            exportedFile,
                            key: ValueKey(result!.outputPath),
                            fit: BoxFit.contain,
                            cacheWidth: 720,
                          ),
                        ),
                      )
                    : FremLiveEditedPreview(
                        asset: photo,
                        config: config,
                        borderRadius: FremRadius.lg,
                      ),
              ),
              const SizedBox(height: FremSpacing.gutterLg),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (savedOk ? scheme.primaryContainer : scheme.error)
                      .withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  savedOk
                      ? Symbols.check_circle_rounded
                      : Symbols.info_rounded,
                  size: 24,
                  color: savedOk ? scheme.primary : scheme.error,
                ),
              ),
              const SizedBox(height: FremSpacing.gutterSm),
              Text(
                savedOk ? l10n.savedToGallery : 'Ekspor Selesai (File Lokal)',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: FremSpacing.gutterXs),
              Text(
                result != null && result.width > 0
                    ? '$fileName · ${result.width}×${result.height} · $sizeText · $colorSpaceText'
                    : '$fileName · $sizeText · $colorSpaceText',
                textAlign: TextAlign.center,
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (!savedOk && result?.errorMessage != null) ...[
                const SizedBox(height: 6),
                Text(
                  result!.errorMessage!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: scheme.error),
                ),
              ],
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
                      FremShareService.showPhotoShareSheet(
                        context: context,
                        photo: photo,
                        config: config,
                        readyFilePath: result?.outputPath,
                        options: options,
                      );
                    },
                    icon: const Icon(Symbols.share_rounded, size: 17),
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
                      onPressed: () async {
                        if (await AndroidGallery.openGallery() ||
                            !context.mounted) {
                          return;
                        }
                        final message = switch (Localizations.localeOf(
                          context,
                        ).languageCode) {
                          'id' => 'Galeri perangkat tidak dapat dibuka.',
                          'ja' => 'ギャラリーを開けません。',
                          'ko' => '갤러리를 열 수 없습니다.',
                          'zh' => '无法打开相册。',
                          _ => 'Unable to open the device gallery.',
                        };
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(message)));
                      },
                      icon: const Icon(Symbols.photo_library_rounded, size: 18),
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
