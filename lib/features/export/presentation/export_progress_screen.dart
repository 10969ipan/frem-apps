import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/export_pipeline.dart';
import '../../../core/engine/gpu_shader_renderer.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/export_options.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/frem_live_edited_preview.dart';

/// Export progress screen (`proses_ekspor_frem`) running real Isolate export.
class ExportProgressScreen extends ConsumerStatefulWidget {
  const ExportProgressScreen({required this.photoId, super.key});

  final String photoId;

  @override
  ConsumerState<ExportProgressScreen> createState() =>
      _ExportProgressScreenState();
}

class _ExportProgressScreenState extends ConsumerState<ExportProgressScreen> {
  final _pipeline = FremExportPipeline();
  double _progress = 0.02;
  String _stage = 'Menyiapkan pipeline ekspor...';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runExport());
  }

  Future<void> _runExport() async {
    final library = ref.read(photoLibraryProvider);
    final photo = library.photoById(widget.photoId);
    if (photo == null) {
      if (mounted && context.canPop()) context.pop();
      return;
    }
    final config = library.configFor(photo.id);
    final options = library.activeExportOptions;
    final prefs = ref.read(appPreferencesProvider);

    try {
      final result = await _pipeline.export(
        asset: photo,
        config: config,
        options: options,
        saveAlbumName: prefs.saveAlbumName,
        watermarkText: prefs.watermarkEnabled ? prefs.watermarkText : null,
        watermarkPositionIndex: prefs.watermarkPosition.index,
        watermarkOpacity: prefs.watermarkOpacity,
        onProgress: (p, stage) {
          if (mounted) {
            setState(() {
              _progress = p;
              _stage = stage;
            });
          }
        },
      );
      if (!mounted) return;
      ref.read(photoLibraryProvider.notifier).setLastExportResult(result);
      ref.read(appPreferencesProvider.notifier).refreshCacheSize();
      if (library.shareAfterExport) {
        await _pipeline.shareFile(result.outputPath);
      }
      if (!mounted) return;
      context.go('/export/${widget.photoId}/done');
    } catch (_) {
      if (mounted && context.canPop()) {
        context.pop();
      }
    }
  }

  @override
  void dispose() {
    _pipeline.cancel();
    super.dispose();
  }

  String _formatTag(ExportFormat f) => switch (f) {
        ExportFormat.pngTransparent => 'PNG',
        ExportFormat.jpeg => 'JPEG',
        ExportFormat.dngRaw => 'DNG',
        ExportFormat.webp => 'WEBP',
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final photo = library.photoById(widget.photoId);
    if (photo == null) {
      return Scaffold(appBar: AppBar(title: Text(l10n.exportingTitle)));
    }
    final config = library.configFor(photo.id);
    final options = library.activeExportOptions;
    final (croppedW, croppedH) = FremGpuPhotoView.croppedDimensions(
      photo.width,
      photo.height,
      config.crop,
    );
    final outName =
        '${photo.fileName.replaceAll(RegExp(r'\.[^.]+$'), '')}.${FremExportPipeline.displayExtensionForFormat(options.format)}';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, size: 20),
          onPressed: () {
            _pipeline.cancel();
            context.pop();
          },
        ),
        centerTitle: true,
        title: Text(
          l10n.exportingTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: FremSpacing.pageMargin),
            child: Center(
              child: Text(
                _formatTag(options.format),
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
              Center(
                child: SizedBox(
                  width: 224,
                  height: 260,
                  child: FremLiveEditedPreview(
                    asset: photo,
                    config: config,
                    borderRadius: FremRadius.lg,
                  ),
                ),
              ),
              const SizedBox(height: FremSpacing.gutterXl),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: _progress.clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                builder: (context, animVal, _) {
                  return Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              _stage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${(animVal * 100).round()}%',
                            style: FremTypography.mono(color: scheme.primary),
                          ),
                        ],
                      ),
                      const SizedBox(height: FremSpacing.gutterXs),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(FremRadius.full),
                        child: LinearProgressIndicator(
                          value: animVal,
                          minHeight: 6,
                          backgroundColor: scheme.surfaceContainerHigh,
                          color: scheme.primaryContainer,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: FremSpacing.gutterXs),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      outName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FremTypography.mono(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$croppedW × $croppedH',
                    style: FremTypography.mono(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FremRadius.full),
                  ),
                ),
                onPressed: () {
                  _pipeline.cancel();
                  context.pop();
                },
                child: Text(l10n.cancel),
              ),
              const SizedBox(height: FremSpacing.gutterSm),
            ],
          ),
        ),
      ),
    );
  }
}
