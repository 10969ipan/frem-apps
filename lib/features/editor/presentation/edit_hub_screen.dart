import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/export_pipeline.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/export_options.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/models/preset_change_summary.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/copied_preset_banner.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_justified_photo_grid.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import '../../../core/widgets/preset_details_sheet.dart';
import 'editor_workspace_screen.dart';

/// Edit tab hub (`edit_frem`) — hosts the Justified Grid of up to 10 recent edits
/// with full Hold-to-Select multi-photo actions matching Gallery (Bagikan, Simpan,
/// Kolase, Salin, Tempelkan, Info, Hapus Studio copy safely), plus Recently Used Presets.
class EditHubScreen extends ConsumerStatefulWidget {
  const EditHubScreen({super.key});

  @override
  ConsumerState<EditHubScreen> createState() => _EditHubScreenState();
}

class _EditHubScreenState extends ConsumerState<EditHubScreen> {
  static const Color _selectionBlue = Color(0xFF1D6FE2);

  bool _selecting = false;
  final List<String> _selectedIds = [];
  bool _busyBatch = false;

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  void _exitSelection() {
    setState(() {
      _selecting = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelection(String id) {
    setState(() {
      _selecting = true;
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _selecting = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _openDeviceAsset(
    BuildContext context,
    AssetEntity entity,
  ) async {
    final siblings = ref.read(deviceGalleryProvider).assets;
    final idx = siblings.indexWhere((e) => e.id == entity.id);
    final resolved = await ref
        .read(deviceGalleryProvider.notifier)
        .resolveToPhotoAsset(entity);
    if (resolved == null || !context.mounted) return;
    final studioCopy = await ref
        .read(photoLibraryProvider.notifier)
        .importDevicePhotoAsStudioCopy(resolved);
    if (context.mounted) {
      context.push(
        '/editor/${studioCopy.id}',
        extra: siblings.length > 1 && idx >= 0
            ? EditorSwipePayload(
                deviceEntities: siblings,
                initialDeviceIndex: idx,
              )
            : null,
      );
    }
  }

  void _copyPresetOnly(EditConfig config, String presetName) {
    ref.read(photoLibraryProvider.notifier).copyPresetToClipboard(
          config,
          label: presetName,
        );
  }

  Future<void> _shareSelected(List<PhotoAsset> recentEdits) async {
    final library = ref.read(photoLibraryProvider);
    final targets =
        recentEdits.where((p) => _selectedIds.contains(p.id)).toList();
    if (targets.isEmpty) return;

    if (targets.length == 1) {
      final p = targets.first;
      _exitSelection();
      await FremShareService.showPhotoShareSheet(
        context: context,
        photo: p,
        config: library.configFor(p.id),
      );
      return;
    }

    setState(() => _busyBatch = true);
    try {
      final prefs = ref.read(appPreferencesProvider);
      final pipeline = FremExportPipeline();
      final paths = <String>[];
      for (final p in targets) {
        final res = await pipeline.export(
          asset: p,
          config: library.configFor(p.id),
          options: ExportOptions(
            format: prefs.defaultExportFormat,
            resolution: prefs.defaultExportResolution,
            compressionQuality: prefs.defaultCompressionQuality,
            colorSpace: prefs.defaultColorSpace,
            includeExif: prefs.defaultIncludeExif,
          ),
          saveToGallery: false,
          watermark: WatermarkExportSpec.fromPreferences(prefs),
          onProgress: (_, _) {},
        );
        paths.add(res.outputPath);
      }
      if (paths.isNotEmpty) {
        await FremShareService.shareMultipleFiles(paths);
      }
    } finally {
      if (mounted) {
        setState(() => _busyBatch = false);
        _exitSelection();
      }
    }
  }

  Future<void> _saveSelectedToGallery(List<PhotoAsset> recentEdits) async {
    final library = ref.read(photoLibraryProvider);
    final prefs = ref.read(appPreferencesProvider);
    final targets =
        recentEdits.where((p) => _selectedIds.contains(p.id)).toList();
    if (targets.isEmpty) return;

    setState(() => _busyBatch = true);
    var saved = 0;
    try {
      final results = await FremExportPipeline().batchExport(
        assets: targets,
        configFor: library.configFor,
        options: ExportOptions(
          format: prefs.defaultExportFormat,
          resolution: prefs.defaultExportResolution,
          compressionQuality: prefs.defaultCompressionQuality,
          colorSpace: prefs.defaultColorSpace,
          includeExif: prefs.defaultIncludeExif,
        ),
        saveAlbumName: prefs.saveAlbumName,
        watermark: WatermarkExportSpec.fromPreferences(prefs),
        onProgress: (_, _, _) {},
      );
      saved = results.where((r) => r.savedToDeviceGallery).length;
    } finally {
      if (mounted) {
        setState(() => _busyBatch = false);
        _exitSelection();
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$saved / ${targets.length} foto disimpan ke Galeri.'),
      ),
    );
  }

  void _openCollageSelected(List<PhotoAsset> recentEdits) {
    final paths = recentEdits
        .where((p) => _selectedIds.contains(p.id))
        .take(4)
        .map((p) => p.filePath)
        .toList();
    _exitSelection();
    if (paths.isNotEmpty) {
      context.push('/tools/collage', extra: paths);
    }
  }

  void _copyFromSelected(List<PhotoAsset> recentEdits) {
    final library = ref.read(photoLibraryProvider);
    final first = recentEdits
        .where((p) => _selectedIds.contains(p.id))
        .firstOrNull;
    if (first == null) return;
    _copyPresetOnly(library.configFor(first.id), first.presetLabel);
    _exitSelection();
  }

  void _pasteToSelected() {
    final library = ref.read(photoLibraryProvider);
    if (!library.hasCopiedPreset) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum ada preset yang disalin di clipboard.'),
        ),
      );
      return;
    }
    final ids = _selectedIds.toSet();
    if (ids.isEmpty) return;
    ref.read(photoLibraryProvider.notifier).batchApplyConfig(
          ids,
          library.copiedPresetConfig!,
          presetLabel: library.copiedPresetName,
        );
    _exitSelection();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Preset "${library.copiedPresetName}" diterapkan ke ${ids.length} foto.',
        ),
      ),
    );
  }

  void _showSelectedInfo(List<PhotoAsset> recentEdits) {
    final l10n = AppLocalizations.of(context);
    final library = ref.read(photoLibraryProvider);
    final first = recentEdits
        .where((p) => _selectedIds.contains(p.id))
        .firstOrNull;
    if (first == null) return;
    showPresetDetailsSheet(
      context: context,
      title: '${l10n.trInfo} · ${first.fileName}',
      subtitle:
          '${first.width}×${first.height} · ${first.presetLabel} · ${_formatDate(first.updatedAt)}',
      changes: PresetChangeSummary.fromConfig(library.configFor(first.id)),
    );
  }

  Future<void> _confirmDeleteSelected() async {
    final l10n = AppLocalizations.of(context);
    final ids = _selectedIds.toSet();
    if (ids.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${l10n.trDeleteFromEditsTitle} (${ids.length})'),
        content: Text(l10n.trDeleteRawSafeNote),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.trCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.trDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final deleted =
        await ref.read(photoLibraryProvider.notifier).deleteStudioPhotos(ids);
    if (!mounted) return;
    _exitSelection();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$deleted foto dihapus dari daftar Edit.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final deviceGallery = ref.watch(deviceGalleryProvider);
    final recentEdits = library.photos.take(10).toList();
    final hasMoreThan10 = library.photos.length > 10;
    final latest = recentEdits.firstOrNull;
    final recentPresets = library.recentPresets;

    // Clean out any stale selected IDs if items were removed
    _selectedIds.removeWhere((id) => !recentEdits.any((p) => p.id == id));
    if (_selecting && _selectedIds.isEmpty) {
      _selecting = false;
    }

    return Scaffold(
      appBar: _selecting
          ? AppBar(
              backgroundColor: _selectionBlue,
              foregroundColor: Colors.white,
              leading: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: _exitSelection,
              ),
              title: Text(
                '${_selectedIds.length} ${l10n.trSelectedCountSuffix}',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: Colors.white),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_selectedIds.length == recentEdits.length) {
                        _selectedIds.clear();
                        _selecting = false;
                      } else {
                        _selectedIds
                          ..clear()
                          ..addAll(recentEdits.map((p) => p.id));
                      }
                    });
                  },
                  child: Text(
                    _selectedIds.length == recentEdits.length
                        ? l10n.trCancel
                        : l10n.trSelectAll,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            )
          : AppBar(
              titleSpacing: FremSpacing.pageMargin,
              title: Text(
                l10n.navEdit,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              actions: [
                IconButton(
                  tooltip: l10n.trImport,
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
      body: Column(
        children: [
          if (_busyBatch) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: FremSpacing.gutterLg),
              children: [
                const CopiedPresetBanner(),

                // Section 1: Recent Edits (up to 10 in Justified Grid + Hold-to-Select)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    FremSpacing.pageMargin,
                    FremSpacing.gutterSm,
                    FremSpacing.pageMargin,
                    FremSpacing.gutterXs,
                  ),
                  child: Row(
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
                                '${l10n.trSeeMore} (${library.photos.length})',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(color: scheme.primary),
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
                      else if (latest != null)
                        Text(
                          '${recentEdits.length} ${l10n.trPhotos}',
                          style: FremTypography.mono(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),

                if (recentEdits.isNotEmpty) ...[
                  FremJustifiedPhotoGrid<PhotoAsset>(
                    items: recentEdits,
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    targetRowHeight: 152,
                    spacing: 3,
                    aspectRatioOf: (p) =>
                        p.width > 0 && p.height > 0 ? p.width / p.height : 0.8,
                    itemBuilder: (context, item, _) {
                      final selIndex = _selectedIds.indexOf(item.id);
                      final selected = selIndex >= 0;
                      return GestureDetector(
                        onLongPress: () => _toggleSelection(item.id),
                        onTap: () {
                          if (_selecting) {
                            _toggleSelection(item.id);
                          } else {
                            context.push('/editor/${item.id}');
                          }
                        },
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            FremPhotoThumb(
                              asset: item,
                              cacheWidth: 420,
                              config: library.configFor(item.id),
                            ),
                            if (selected)
                              Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: _selectionBlue,
                                    width: 2.5,
                                  ),
                                ),
                              ),
                            if (_selecting)
                              Positioned(
                                top: 6,
                                left: 6,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? _selectionBlue
                                        : Colors.black.withValues(alpha: 0.42),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: selected
                                      ? Text(
                                          '${selIndex + 1}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.74),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        DeviceAssetThumb.formatShortDate(
                                          item.updatedAt,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: FremTypography.mono(
                                          fontSize: 9.5,
                                          color: Colors.white
                                              .withValues(alpha: 0.92),
                                        ),
                                      ),
                                    ),
                                    if (item.presetLabel.toLowerCase() !=
                                        'natural')
                                      Text(
                                        item.presetLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              fontSize: 9.5,
                                              color: Colors.white70,
                                            ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (hasMoreThan10)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        FremSpacing.pageMargin,
                        6,
                        FremSpacing.pageMargin,
                        0,
                      ),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => context.go('/gallery?tab=saved'),
                          icon: const Icon(Icons.collections_outlined, size: 16),
                          label: Text(
                            '${l10n.trSeeMore} (${library.photos.length})',
                          ),
                        ),
                      ),
                    ),
                ] else
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: FremSpacing.pageMargin,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(FremSpacing.gutterLg),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(FremRadius.lg),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.tune_rounded,
                            size: 32,
                            color: scheme.primary,
                          ),
                          const SizedBox(height: FremSpacing.gutterSm),
                          Text(
                            l10n.trStudioReady,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.trStudioReadyDesc,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: FremSpacing.gutterMd),
                          FilledButton.icon(
                            onPressed: () async {
                              final imported = await ref
                                  .read(photoLibraryProvider.notifier)
                                  .importFromGallery();
                              if (imported != null && context.mounted) {
                                context.push('/editor/${imported.id}');
                              }
                            },
                            icon: const Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 17,
                            ),
                            label: Text(l10n.trChooseDevicePhoto),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: FremSpacing.gutterLg),

                // Section 2: Recently Used Presets + Silent Copy + Details Inspector
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: FremSpacing.pageMargin,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.trRecentPresetsUsed,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            '${recentPresets.length} ${l10n.trUsedCount}',
                            style: FremTypography.mono(
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: FremSpacing.gutterSm),
                      if (recentPresets.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(FremSpacing.gutterMd),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(FremRadius.lg),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.history_rounded,
                                size: 20,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: FremSpacing.gutterSm),
                              Expanded(
                                child: Text(
                                  l10n.trNoRecentPresets,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        SizedBox(
                          height: 152,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: recentPresets.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: FremSpacing.gutterXs),
                            itemBuilder: (context, i) {
                              final recent = recentPresets[i];
                              final isCopied =
                                  library.copiedPresetName == recent.name;
                              return Container(
                                width: 120,
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerLow,
                                  borderRadius:
                                      BorderRadius.circular(FremRadius.md),
                                  border: Border.all(
                                    color: isCopied
                                        ? scheme.primary
                                        : scheme.outlineVariant,
                                    width: isCopied ? 1.5 : 1.0,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          GestureDetector(
                                            onTap: () {
                                              if (latest != null) {
                                                ref
                                                    .read(photoLibraryProvider
                                                        .notifier)
                                                    .savePhotoConfig(
                                                      latest.id,
                                                      recent.config.copyWith(
                                                        crop: library
                                                            .configFor(
                                                                latest.id)
                                                            .crop,
                                                      ),
                                                    );
                                                context.push(
                                                    '/editor/${latest.id}');
                                              } else {
                                                _copyPresetOnly(
                                                  recent.config,
                                                  recent.name,
                                                );
                                              }
                                            },
                                            child: latest != null
                                                ? FremPhotoThumb(
                                                    asset: latest,
                                                    cacheWidth: 220,
                                                    config: recent.config,
                                                  )
                                                : Container(
                                                    color:
                                                        scheme.surfaceContainer,
                                                    alignment: Alignment.center,
                                                    child: Icon(
                                                      Icons.style_outlined,
                                                      color: scheme.primary,
                                                    ),
                                                  ),
                                          ),
                                          Positioned(
                                            top: 4,
                                            right: 4,
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () {
                                                final matchedPreset = library
                                                    .allPresets
                                                    .where((p) =>
                                                        p.id == recent.presetId)
                                                    .firstOrNull;
                                                final changes = matchedPreset !=
                                                            null &&
                                                        matchedPreset
                                                                .customConfig ==
                                                            null
                                                    ? [
                                                        ...PresetChangeSummary
                                                            .builtInChangesFor(
                                                          matchedPreset.id,
                                                        ),
                                                        ...PresetChangeSummary
                                                            .fromConfig(
                                                          recent.config,
                                                        ).where((c) =>
                                                            c.category !=
                                                                'Filter' &&
                                                            c.category !=
                                                                'Umum'),
                                                      ]
                                                    : PresetChangeSummary
                                                        .fromConfig(
                                                        recent.config,
                                                      );
                                                showPresetDetailsSheet(
                                                  context: context,
                                                  title:
                                                      '${l10n.trDetail} · ${recent.name}',
                                                  subtitle: _formatDate(
                                                      recent.usedAt),
                                                  changes: changes,
                                                );
                                              },
                                              child: Container(
                                                width: 22,
                                                height: 22,
                                                decoration: BoxDecoration(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.65),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.info_outline_rounded,
                                                  size: 13,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Padding(
                                      padding:
                                          const EdgeInsets.fromLTRB(7, 5, 7, 6),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            recent.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(fontSize: 11),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _formatDate(recent.usedAt),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: FremTypography.mono(
                                              fontSize: 9,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          InkWell(
                                            borderRadius: BorderRadius.circular(
                                                FremRadius.full),
                                            onTap: () => _copyPresetOnly(
                                              recent.config,
                                              recent.name,
                                            ),
                                            child: Container(
                                              width: double.infinity,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 4,
                                              ),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: isCopied
                                                    ? scheme.primaryContainer
                                                    : scheme.surfaceContainer,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        FremRadius.full),
                                                border: Border.all(
                                                  color: isCopied
                                                      ? scheme.primary
                                                      : scheme.outlineVariant,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    isCopied
                                                        ? Icons.check_rounded
                                                        : Icons.copy_rounded,
                                                    size: 11,
                                                    color: isCopied
                                                        ? scheme
                                                            .onPrimaryContainer
                                                        : scheme.primary,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    isCopied
                                                        ? l10n.trCopied
                                                        : l10n.trCopy,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(
                                                          fontSize: 10,
                                                          color: isCopied
                                                              ? scheme
                                                                  .onPrimaryContainer
                                                              : scheme.primary,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),

                      if (latest == null &&
                          deviceGallery.assets.isNotEmpty) ...[
                        const SizedBox(height: FremSpacing.gutterLg),
                        Text(
                          l10n.trLatestDevicePhotos,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: FremSpacing.gutterSm),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: FremSpacing.gutterXs,
                            crossAxisSpacing: FremSpacing.gutterXs,
                          ),
                          itemCount: deviceGallery.assets.take(9).length,
                          itemBuilder: (context, index) {
                            final entity = deviceGallery.assets[index];
                            return GestureDetector(
                              onTap: () => _openDeviceAsset(context, entity),
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(FremRadius.md),
                                child: DeviceAssetThumb(
                                  entity: entity,
                                  thumbSize: 220,
                                  showDateLabel: true,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Bottom Hold-to-Select Action Bar (identical capabilities to Gallery -> Edit)
          if (_selecting)
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      _HubSelectionAction(
                        icon: Icons.share_outlined,
                        label: l10n.trShare,
                        onTap: () => _shareSelected(recentEdits),
                      ),
                      _HubSelectionAction(
                        icon: Icons.download_outlined,
                        label: l10n.trSave,
                        onTap: () => _saveSelectedToGallery(recentEdits),
                      ),
                      _HubSelectionAction(
                        icon: Icons.grid_view_outlined,
                        label: l10n.trToolCollage,
                        onTap: () => _openCollageSelected(recentEdits),
                      ),
                      _HubSelectionAction(
                        icon: Icons.copy_rounded,
                        label: l10n.trCopy,
                        onTap: () => _copyFromSelected(recentEdits),
                      ),
                      _HubSelectionAction(
                        icon: Icons.tune_rounded,
                        label: l10n.trPasteEdits,
                        highlighted: library.hasCopiedPreset,
                        onTap: _pasteToSelected,
                      ),
                      _HubSelectionAction(
                        icon: Icons.info_outline_rounded,
                        label: l10n.trInfo,
                        onTap: () => _showSelectedInfo(recentEdits),
                      ),
                      _HubSelectionAction(
                        icon: Icons.delete_outline_rounded,
                        label: l10n.trDelete,
                        destructive: true,
                        onTap: _confirmDeleteSelected,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HubSelectionAction extends StatelessWidget {
  const _HubSelectionAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = destructive
        ? scheme.error
        : (highlighted ? const Color(0xFF1D6FE2) : scheme.onSurface);
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.md),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: color,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
