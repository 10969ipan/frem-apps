import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/export_pipeline.dart';
import '../../../core/engine/gpu_shader_renderer.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/export_options.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/app_startup.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/frem_live_edited_preview.dart';
import '../../../core/widgets/frem_slider.dart';

/// Export options screen (`ekspor_foto`).
class ExportOptionsScreen extends ConsumerStatefulWidget {
  const ExportOptionsScreen({required this.photoId, super.key});

  final String photoId;

  @override
  ConsumerState<ExportOptionsScreen> createState() =>
      _ExportOptionsScreenState();
}

class _ExportOptionsScreenState extends ConsumerState<ExportOptionsScreen> {
  late ExportOptions _options;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(appPreferencesProvider);
    _options = ExportOptions(
      format: prefs.defaultExportFormat,
      resolution: prefs.defaultExportResolution,
      compressionQuality: prefs.defaultCompressionQuality,
      colorSpace: prefs.defaultColorSpace,
      includeExif: prefs.defaultIncludeExif,
    );
  }

  String _formatBadge(ExportFormat f) => switch (f) {
        ExportFormat.pngTransparent => 'PNG',
        ExportFormat.jpeg => 'JPEG',
        ExportFormat.dngRaw => 'DNG',
        ExportFormat.webp => 'WEBP',
      };

  @override
  Widget build(BuildContext context) {
    final basic = ref.watch(workspaceProvider) == WorkspaceMode.basic;
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final photo = library.photoById(widget.photoId);
    if (photo == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.exportPhotoTitle)),
        body: Center(
          child: FilledButton(
            onPressed: () => context.go('/home'),
            child: const Text('Kembali ke Beranda'),
          ),
        ),
      );
    }
    final config = library.configFor(photo.id);
    final (croppedW, croppedH) = FremGpuPhotoView.croppedDimensions(
      photo.width,
      photo.height,
      config.crop,
    );
    final estMb = FremExportPipeline.estimateFileSizeMb(
      photo.copyWith(width: croppedW, height: croppedH),
      _options,
    );
    final colorSpaceText = _options.colorSpace == ExportColorSpace.displayP3
        ? 'Display P3'
        : 'sRGB';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.exportPhotoTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: FremSpacing.pageMargin),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  _formatBadge(_options.format),
                  style: FremTypography.mono(
                    fontSize: 11,
                    color: scheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(FremSpacing.pageMargin),
              children: [
                // Live WYSIWYG Edited Preview & File Metadata Card
                Container(
                  padding: const EdgeInsets.all(FremSpacing.gutterSm),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(FremRadius.lg),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      Container(
                        height: 200,
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(FremRadius.md),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final wmW =
                                (constraints.maxWidth * prefs.watermarkScale)
                                    .clamp(24.0, constraints.maxWidth * 0.68);
                            return Stack(
                              fit: StackFit.expand,
                              children: [
                                FremLiveEditedPreview(
                                  asset: photo,
                                  config: config,
                                  borderRadius: FremRadius.sm,
                                ),
                                if (prefs.watermarkEnabled)
                                  IgnorePointer(
                                    child: Align(
                                      alignment: Alignment(
                                        prefs.watermarkX * 2 - 1,
                                        prefs.watermarkY * 2 - 1,
                                      ),
                                      child: Opacity(
                                        opacity: prefs.watermarkOpacity
                                            .clamp(0.15, 1.0),
                                        child: (prefs.watermarkType ==
                                                    WatermarkType.image &&
                                                prefs.hasWatermarkImage)
                                            ? Image.file(
                                                File(prefs.watermarkImagePath!),
                                                width: wmW,
                                                fit: BoxFit.contain,
                                              )
                                            : SizedBox(
                                                width: wmW,
                                                child: FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(
                                                    prefs.watermarkText,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 18,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      shadows: [
                                                        Shadow(
                                                          color: Colors.black54,
                                                          blurRadius: 4,
                                                          offset: Offset(1, 1),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: FremSpacing.gutterSm),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  photo.fileName
                                      .replaceAll(RegExp(r'\.[^.]+$'), ''),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '$croppedW × $croppedH px · Album ${prefs.saveAlbumName}${prefs.watermarkEnabled ? ' · Watermark' : ''}',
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
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '~${estMb.toStringAsFixed(1)} MB',
                                style: FremTypography.mono(
                                  fontSize: 12,
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                colorSpaceText,
                                style: FremTypography.mono(
                                  fontSize: 11,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: FremSpacing.gutterLg),

                // Format File (2x2 Grid)
                Text(
                  l10n.fileFormat,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: FremSpacing.gutterXs),
                Row(
                  children: [
                    Expanded(
                      child: _ChoicePill(
                        label: 'PNG Transparan',
                        selected:
                            _options.format == ExportFormat.pngTransparent,
                        outlinedStyle: true,
                        onTap: () => setState(() => _options = _options.copyWith(
                              format: ExportFormat.pngTransparent,
                            )),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ChoicePill(
                        label: 'JPEG',
                        selected: _options.format == ExportFormat.jpeg,
                        outlinedStyle: true,
                        onTap: () => setState(() => _options =
                            _options.copyWith(format: ExportFormat.jpeg)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _ChoicePill(
                        label: 'DNG RAW',
                        selected: _options.format == ExportFormat.dngRaw,
                        outlinedStyle: true,
                        onTap: () => setState(() => _options =
                            _options.copyWith(format: ExportFormat.dngRaw)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ChoicePill(
                        label: 'WebP',
                        selected: _options.format == ExportFormat.webp,
                        outlinedStyle: true,
                        onTap: () => setState(() => _options =
                            _options.copyWith(format: ExportFormat.webp)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: FremSpacing.gutterLg),

                // Resolusi (4 pills)
                Text(
                  l10n.resolutionLabel,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: FremSpacing.gutterXs),
                Row(
                  children: [
                    Expanded(
                      child: _ChoicePill(
                        label: l10n.originalLabel,
                        selected:
                            _options.resolution == ExportResolution.original,
                        onTap: () => setState(() => _options = _options
                            .copyWith(resolution: ExportResolution.original)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ChoicePill(
                        label: '4K',
                        selected: _options.resolution == ExportResolution.uhd4k,
                        onTap: () => setState(() => _options = _options
                            .copyWith(resolution: ExportResolution.uhd4k)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ChoicePill(
                        label: '2K',
                        selected: _options.resolution == ExportResolution.qhd2k,
                        onTap: () => setState(() => _options = _options
                            .copyWith(resolution: ExportResolution.qhd2k)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ChoicePill(
                        label: 'Web',
                        selected: _options.resolution == ExportResolution.web,
                        onTap: () => setState(() => _options = _options
                            .copyWith(resolution: ExportResolution.web)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: FremSpacing.gutterLg),

                if (!basic) ...[
                  // Kualitas Kompresi
                  FremSlider(
                    label: l10n.compressionQuality,
                    valueText: '${_options.compressionQuality}%',
                    value: _options.compressionQuality.toDouble(),
                    min: 50,
                    max: 100,
                    onChanged: (v) => setState(
                      () => _options =
                          _options.copyWith(compressionQuality: v.round()),
                    ),
                  ),
                  const SizedBox(height: FremSpacing.gutterMd),
                ],
                // Grouped Toggles
                Container(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(FremRadius.lg),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      if (!basic || _options.format == ExportFormat.pngTransparent) ...[
                        SwitchListTile(
                          title: Text(
                            l10n.keepTransparency,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          value: _options.keepTransparency,
                          onChanged: (v) => setState(() => _options =
                              _options.copyWith(keepTransparency: v)),
                        ),
                        const Divider(),
                      ],
                      SwitchListTile(
                        title: Text(
                          l10n.includeExif,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        value: _options.includeExif,
                        onChanged: (v) => setState(() =>
                            _options = _options.copyWith(includeExif: v)),
                      ),
                      if (!basic) ...[
                        const Divider(),
                        SwitchListTile(
                          title: Text(
                            l10n.displayP3Profile,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          value:
                              _options.colorSpace == ExportColorSpace.displayP3,
                          onChanged: (v) => setState(() => _options =
                              _options.copyWith(
                                colorSpace: v
                                    ? ExportColorSpace.displayP3
                                    : ExportColorSpace.srgb,
                              )),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Bottom Action Bar
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(FremSpacing.pageMargin),
              child: Row(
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
                        options: _options,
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
                      onPressed: () {
                        ref
                            .read(photoLibraryProvider.notifier)
                            .setActiveExportOptions(
                              _options,
                              shareAfterExport: false,
                            );
                        context.push('/export/${widget.photoId}/progress');
                      },
                      icon: const Icon(Symbols.download_rounded, size: 18),
                      label: Text(l10n.saveToGallery),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.outlinedStyle = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool outlinedStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = outlinedStyle
        ? scheme.surfaceContainerLow
        : (selected ? scheme.primaryContainer : scheme.surfaceContainerLow);
    final border = selected
        ? (outlinedStyle ? scheme.primary : scheme.primaryContainer)
        : scheme.outlineVariant;
    final fg = selected
        ? (outlinedStyle ? scheme.onSurface : scheme.onPrimaryContainer)
        : scheme.onSurfaceVariant;

    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.full),
      onTap: onTap,
      child: AnimatedContainer(
        duration: FremMotion.stateChange,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(FremRadius.full),
          border: Border.all(color: border),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg),
        ),
      ),
    );
  }
}
