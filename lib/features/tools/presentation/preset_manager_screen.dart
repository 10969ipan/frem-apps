import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/models/preset_change_summary.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/preset_io_service.dart';
import '../../../core/widgets/copied_preset_banner.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import '../../../core/widgets/preset_details_sheet.dart';

/// Preset Manager screen (`/tools/presets`) — live visual preview thumbnails
/// for every Custom & Built-in Studio Preset, one-tap Copy Preset to clipboard
/// (for batch pasting in Gallery/Edit), Detail inspector, Rename, and Delete.
class PresetManagerScreen extends ConsumerWidget {
  const PresetManagerScreen({super.key});

  static final PhotoAsset _samplePreviewAsset = PhotoAsset(
    id: '__preset_manager_sample__',
    title: 'Sample',
    fileName: 'sample_preset.jpg',
    filePath: 'assets/samples/sample_preset.jpg',
    updatedAt: DateTime(2026),
    isAsset: true,
    width: 600,
    height: 600,
  );

  EditConfig _configForPreset(StudioPreset preset) {
    return preset.customConfig ??
        EditConfig(
          preset: PresetAdjustment(
            presetId: preset.id,
            intensity: 0.90,
            shaderIndex: preset.shaderIndex,
          ),
        );
  }

  void _copyPreset(BuildContext context, WidgetRef ref, StudioPreset preset) {
    final l10n = AppLocalizations.of(context);
    ref.read(photoLibraryProvider.notifier).copyPresetToClipboard(
          _configForPreset(preset),
          label: preset.name,
        );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('${l10n.trPresetCopiedPrefix} ${preset.name}'),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final custom = library.customPresets;
    final builtIn = StudioPreset.builtIn;
    final previewAsset = library.photos.firstOrNull ?? _samplePreviewAsset;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.trToolPresets),
        actions: [
          IconButton(
            tooltip: l10n.trBackupPresetsTitle,
            icon: const Icon(Symbols.upload_file_rounded, size: 20),
            onPressed: () =>
                FremPresetIoService.showSelectiveBackupDialog(context, ref),
          ),
          IconButton(
            tooltip: l10n.trImportPresetFileTitle,
            icon: const Icon(Symbols.download_rounded, size: 20),
            onPressed: () =>
                FremPresetIoService.importPresetFromFile(context, ref),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        children: [
          const CopiedPresetBanner(margin: EdgeInsets.only(bottom: 12)),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.trCustomPresets,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                '${custom.length} ${l10n.tabPreset}',
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: FremSpacing.gutterSm),
          if (custom.isEmpty)
            Container(
              padding: const EdgeInsets.all(FremSpacing.gutterLg),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(FremRadius.lg),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                children: [
                  Icon(
                    Symbols.style_rounded,
                    size: 28,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: FremSpacing.gutterXs),
                  Text(
                    'Belum ada preset kustom',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Simpan setelan edit Anda dari tab Preset di Studio Editor untuk menggunakannya kembali di foto lain.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(FremRadius.lg),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < custom.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _PresetManagerRow(
                      preset: custom[i],
                      previewAsset: previewAsset,
                      subtitle: _describePreset(custom[i]),
                      isCopied: library.copiedPresetName == custom[i].name,
                      onTap: () => _applyPresetToPhoto(context, ref, custom[i]),
                      onCopy: () => _copyPreset(context, ref, custom[i]),
                      onInfo: () => showStudioPresetDetails(context, custom[i]),
                      onRename: () async {
                        final renamed = await showDialog<String>(
                          context: context,
                          builder: (_) => _RenamePresetDialog(
                            initialName: custom[i].name,
                          ),
                        );
                        if (renamed != null) {
                          ref
                              .read(photoLibraryProvider.notifier)
                              .renameCustomPreset(custom[i].id, renamed);
                        }
                      },
                      onDelete: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(l10n.trDeletePresetTitle),
                            content: Text(
                              'Hapus preset kustom "${custom[i].name}"?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: Text(l10n.trCancel),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      Theme.of(ctx).colorScheme.error,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: Text(l10n.trDelete),
                              ),
                            ],
                          ),
                        );
                        if (ok == true) {
                          final name = custom[i].name;
                          ref
                              .read(photoLibraryProvider.notifier)
                              .deleteCustomPreset(custom[i].id);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Preset "$name" telah dihapus.'),
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),

          const SizedBox(height: FremSpacing.gutterLg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.trBuiltInPresets,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                '${builtIn.length} LUT',
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: FremSpacing.gutterSm),
          Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(FremRadius.lg),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              children: [
                for (var i = 0; i < builtIn.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _PresetManagerRow(
                    preset: builtIn[i],
                    previewAsset: previewAsset,
                    subtitle: PresetChangeSummary.compactSummary(
                      PresetChangeSummary.forPreset(builtIn[i]),
                      maxItems: 2,
                    ),
                    isCopied: library.copiedPresetName == builtIn[i].name,
                    onTap: () => _applyPresetToPhoto(context, ref, builtIn[i]),
                    onCopy: () => _copyPreset(context, ref, builtIn[i]),
                    onInfo: () => showStudioPresetDetails(context, builtIn[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _describePreset(StudioPreset preset) {
    final items = PresetChangeSummary.forPreset(preset);
    return PresetChangeSummary.compactSummary(items, maxItems: 3);
  }

  Future<void> _applyPresetToPhoto(
    BuildContext context,
    WidgetRef ref,
    StudioPreset preset,
  ) async {
    final lib = ref.read(photoLibraryProvider);
    var target = lib.photos.firstOrNull;
    target ??= await ref.read(photoLibraryProvider.notifier).importFromGallery();
    if (target == null || !context.mounted) return;

    final nextCfg = preset.customConfig ??
        lib.configFor(target.id).copyWith(
              preset: PresetAdjustment(
                presetId: preset.id,
                intensity: 0.85,
                shaderIndex: preset.shaderIndex,
              ),
            );
    ref.read(photoLibraryProvider.notifier).savePhotoConfig(target.id, nextCfg);
    if (context.mounted) {
      context.push('/editor/${target.id}');
    }
  }
}

class _PresetManagerRow extends StatelessWidget {
  const _PresetManagerRow({
    required this.preset,
    required this.previewAsset,
    required this.subtitle,
    required this.isCopied,
    required this.onTap,
    required this.onCopy,
    required this.onInfo,
    this.onRename,
    this.onDelete,
  });

  final StudioPreset preset;
  final PhotoAsset previewAsset;
  final String subtitle;
  final bool isCopied;
  final VoidCallback onTap;
  final VoidCallback onCopy;
  final VoidCallback onInfo;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            // Live visual preview thumbnail showing the preset / LUT effect
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(FremRadius.md),
                border: Border.all(
                  color: isCopied ? scheme.primary : scheme.outlineVariant,
                  width: isCopied ? 1.8 : 1.0,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: FremPhotoThumb(
                asset: previewAsset,
                cacheWidth: 160,
                fit: BoxFit.cover,
                presetId: preset.customConfig == null ? preset.id : null,
                config: preset.customConfig,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    preset.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            // One-tap Salin Preset button
            InkWell(
              borderRadius: BorderRadius.circular(FremRadius.full),
              onTap: onCopy,
              child: Container(
                height: 30,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: isCopied
                      ? scheme.primaryContainer
                      : scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                  border: Border.all(
                    color: isCopied ? scheme.primary : scheme.outlineVariant,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isCopied
                          ? Symbols.check_rounded
                          : Symbols.content_copy_rounded,
                      size: 13,
                      color: isCopied
                          ? scheme.onPrimaryContainer
                          : scheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isCopied ? l10n.trCopied : l10n.trCopy,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            color: isCopied
                                ? scheme.onPrimaryContainer
                                : scheme.primary,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.trDetail,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: const Icon(Symbols.info_rounded, size: 18),
              onPressed: onInfo,
            ),
            if (onRename != null)
              IconButton(
                tooltip: l10n.trRenamePreset,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(Symbols.edit_rounded, size: 17),
                onPressed: onRename,
              ),
            if (onDelete != null)
              IconButton(
                tooltip: l10n.trDelete,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(
                  Symbols.delete_rounded,
                  size: 18,
                  color: scheme.error,
                ),
                onPressed: onDelete,
              ),
          ],
        ),
      ),
    );
  }
}

class _RenamePresetDialog extends StatefulWidget {
  const _RenamePresetDialog({required this.initialName});
  final String initialName;

  @override
  State<_RenamePresetDialog> createState() => _RenamePresetDialogState();
}

class _RenamePresetDialogState extends State<_RenamePresetDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.trRenamePreset),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.trCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(l10n.trSave),
        ),
      ],
    );
  }
}
