import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/export_pipeline.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/export_options.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_photo_thumb.dart';

enum _BatchFilter { all, raw, edited, transparent }

class _BatchEntry {
  const _BatchEntry({
    required this.id,
    required this.isRaw,
    required this.isEdited,
    required this.hasTransparency,
    this.studioPhoto,
    this.deviceEntity,
  });

  final String id;
  final bool isRaw;
  final bool isEdited;
  final bool hasTransparency;
  final PhotoAsset? studioPhoto;
  final AssetEntity? deviceEntity;
}

/// Multi-select Batch Edit & Copy-Paste Preset gallery (`galeri_batch_edit`)
/// supporting device Album selection, photo dates, and multi-photo preset pasting.
class BatchEditScreen extends ConsumerStatefulWidget {
  const BatchEditScreen({this.pasteMode = false, super.key});

  final bool pasteMode;

  @override
  ConsumerState<BatchEditScreen> createState() => _BatchEditScreenState();
}

class _BatchEditScreenState extends ConsumerState<BatchEditScreen> {
  _BatchFilter _filter = _BatchFilter.all;
  final Set<String> _selectedIds = {};
  bool _autoRawColorAdaptation = true;

  List<_BatchEntry> _buildEntries(
    PhotoLibraryState library,
    DeviceGalleryState deviceGallery,
  ) {
    final entries = <_BatchEntry>[];
    final seen = <String>{};

    for (final p in library.photos) {
      seen.add(p.id);
      entries.add(
        _BatchEntry(
          id: p.id,
          isRaw: p.isRaw,
          isEdited: p.isEdited,
          hasTransparency: p.hasTransparentBackground,
          studioPhoto: p,
        ),
      );
    }

    for (final entity in deviceGallery.assets) {
      final devId = 'dev-${entity.id}';
      if (seen.contains(devId)) continue;
      final title = (entity.title ?? '').toLowerCase();
      final isRaw = title.endsWith('.dng') ||
          title.endsWith('.raw') ||
          title.endsWith('.arw') ||
          title.endsWith('.cr2') ||
          title.endsWith('.nef');
      entries.add(
        _BatchEntry(
          id: devId,
          isRaw: isRaw,
          isEdited: false,
          hasTransparency: false,
          deviceEntity: entity,
        ),
      );
    }
    return entries;
  }

  Future<Set<String>> _ensureSelectedRegistered(
    List<_BatchEntry> allEntries,
  ) async {
    final resolvedIds = <String>{};
    final devCtrl = ref.read(deviceGalleryProvider.notifier);
    final libCtrl = ref.read(photoLibraryProvider.notifier);

    for (final entry in allEntries) {
      if (!_selectedIds.contains(entry.id)) continue;
      if (entry.studioPhoto != null) {
        resolvedIds.add(entry.studioPhoto!.id);
      } else if (entry.deviceEntity != null) {
        final photo = await devCtrl.resolveToPhotoAsset(entry.deviceEntity!);
        if (photo != null) {
          final reg = libCtrl.registerDevicePhoto(photo);
          resolvedIds.add(reg.id);
        }
      }
    }
    return resolvedIds;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final deviceGallery = ref.watch(deviceGalleryProvider);

    final allEntries = _buildEntries(library, deviceGallery);
    final filtered = allEntries.where((e) {
      return switch (_filter) {
        _BatchFilter.all => true,
        _BatchFilter.raw => e.isRaw,
        _BatchFilter.edited => e.isEdited,
        _BatchFilter.transparent => e.hasTransparency,
      };
    }).toList();

    final sourcePresetLabel = library.copiedPresetName ??
        library.photos.firstOrNull?.presetLabel ??
        'Natural';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const FremLogo(height: 18),
            const SizedBox(width: FremSpacing.gutterXs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(FremRadius.full),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text(
                '${filtered.length} Foto',
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (filtered.isNotEmpty)
            TextButton(
              onPressed: () {
                setState(() {
                  if (_selectedIds.length == filtered.length) {
                    _selectedIds.clear();
                  } else {
                    _selectedIds
                      ..clear()
                      ..addAll(filtered.map((p) => p.id));
                  }
                });
              },
              child: Text(l10n.selectAll),
            ),
          IconButton(
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
            onPressed: () =>
                ref.read(photoLibraryProvider.notifier).importFromGallery(),
          ),
        ],
      ),
      body: Column(
        children: [
          if (library.hasCopiedPreset || widget.pasteMode)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FremSpacing.pageMargin,
                FremSpacing.gutterXs,
                FremSpacing.pageMargin,
                0,
              ),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(FremRadius.md),
                  border: Border.all(
                    color: library.hasCopiedPreset
                        ? scheme.primary
                        : scheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.content_paste_rounded,
                      size: 16,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            library.hasCopiedPreset
                                ? 'Preset Tersalin: ${library.copiedPresetName}'
                                : 'Mode Tempel Preset Massal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          Text(
                            'Pilih beberapa foto lalu tekan "Tempel" di bawah.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    if (library.hasCopiedPreset)
                      InkWell(
                        borderRadius: BorderRadius.circular(FremRadius.full),
                        onTap: () => ref
                            .read(photoLibraryProvider.notifier)
                            .clearCopiedPreset(),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (deviceGallery.albums.isNotEmpty)
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: FremSpacing.pageMargin,
                  vertical: 5,
                ),
                itemCount: deviceGallery.albums.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, idx) {
                  final album = deviceGallery.albums[idx];
                  final selected = album.id == deviceGallery.selectedAlbum?.id;
                  return GestureDetector(
                    onTap: () => ref
                        .read(deviceGalleryProvider.notifier)
                        .selectAlbum(album),
                    child: AnimatedContainer(
                      duration: FremMotion.stateChange,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? scheme.primaryContainer
                            : scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(FremRadius.full),
                        border: Border.all(
                          color: selected
                              ? scheme.primaryContainer
                              : scheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        '${album.name} (${album.count})',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: selected
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                  );
                },
              ),
            ),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: FremSpacing.pageMargin,
                vertical: 5,
              ),
              children: [
                _FilterPill(
                  label: l10n.filterAll,
                  selected: _filter == _BatchFilter.all,
                  onTap: () => setState(() => _filter = _BatchFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'RAW',
                  selected: _filter == _BatchFilter.raw,
                  onTap: () => setState(() => _filter = _BatchFilter.raw),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Diedit',
                  selected: _filter == _BatchFilter.edited,
                  onTap: () => setState(() => _filter = _BatchFilter.edited),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Tanpa Latar',
                  selected: _filter == _BatchFilter.transparent,
                  onTap: () =>
                      setState(() => _filter = _BatchFilter.transparent),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'Tidak ada foto pada kategori ini.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(FremSpacing.pageMargin),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: FremSpacing.gutterXs,
                      crossAxisSpacing: FremSpacing.gutterXs,
                      childAspectRatio: 0.72,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final entry = filtered[index];
                      final isSelected = _selectedIds.contains(entry.id);
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSelected) {
                              _selectedIds.remove(entry.id);
                            } else {
                              _selectedIds.add(entry.id);
                            }
                          });
                        },
                        child: AnimatedContainer(
                          duration: FremMotion.stateChange,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(FremRadius.md),
                            border: Border.all(
                              color: isSelected
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (entry.studioPhoto != null)
                                Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    FremPhotoThumb(
                                      asset: entry.studioPhoto!,
                                      cacheWidth: 260,
                                      config: library
                                          .configFor(entry.studioPhoto!.id),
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
                                              Colors.black
                                                  .withValues(alpha: 0.76),
                                              Colors.transparent,
                                            ],
                                          ),
                                        ),
                                        child: Text(
                                          DeviceAssetThumb.formatShortDate(
                                            entry.studioPhoto!.updatedAt,
                                          ),
                                          style: FremTypography.mono(
                                            fontSize: 9,
                                            color: Colors.white
                                                .withValues(alpha: 0.92),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              else if (entry.deviceEntity != null)
                                DeviceAssetThumb(
                                  entity: entry.deviceEntity!,
                                  thumbSize: 260,
                                  showDateLabel: true,
                                ),
                              if (isSelected)
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: scheme.primaryContainer,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_selectedIds.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(FremSpacing.pageMargin),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(FremRadius.lg),
                ),
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${_selectedIds.length} foto dipilih',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Preset: $sourcePresetLabel',
                          style: FremTypography.mono(
                            fontSize: 11,
                            color: scheme.primary,
                          ),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => setState(_selectedIds.clear),
                          child: Text(
                            l10n.cancel,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: FremSpacing.gutterSm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: FremSpacing.gutterSm,
                        vertical: FremSpacing.gutterXs,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(FremRadius.md),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.rawAdaptationTitle,
                                  style:
                                      Theme.of(context).textTheme.labelMedium,
                                ),
                                Text(
                                  l10n.rawAdaptationSubtitle,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _autoRawColorAdaptation,
                            onChanged: (v) =>
                                setState(() => _autoRawColorAdaptation = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: FremSpacing.gutterSm),
                    Row(
                      children: [
                        Expanded(
                          child: _BatchDeckButton(
                            icon: Icons.copy_rounded,
                            label: 'Salin',
                            onTap: () {
                              final firstStudio = allEntries
                                  .where((e) =>
                                      _selectedIds.contains(e.id) &&
                                      e.studioPhoto != null)
                                  .map((e) => e.studioPhoto!)
                                  .firstOrNull;
                              final targetPhoto =
                                  firstStudio ?? library.photos.firstOrNull;
                              if (targetPhoto == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Pilih foto yang sudah diedit untuk menyalin presetnya.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              final cfg = library.configFor(targetPhoto.id);
                              ref
                                  .read(photoLibraryProvider.notifier)
                                  .copyPresetToClipboard(
                                    cfg,
                                    label: targetPhoto.presetLabel,
                                  );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Preset "${targetPhoto.presetLabel}" disalin! Pilih foto lain lalu tekan Tempel.',
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _BatchDeckButton(
                            icon: Icons.content_paste_rounded,
                            label: 'Tempel',
                            onTap: () async {
                              final ids =
                                  await _ensureSelectedRegistered(allEntries);
                              if (ids.isEmpty || !context.mounted) return;
                              final latestId = library.photos.firstOrNull?.id;
                              final sourceConfig = library.copiedPresetConfig ??
                                  (latestId != null
                                      ? library.configFor(latestId)
                                      : const EditConfig());
                              ref
                                  .read(photoLibraryProvider.notifier)
                                  .batchApplyConfig(
                                    ids,
                                    sourceConfig,
                                    adaptRawTone: _autoRawColorAdaptation,
                                    presetLabel: sourcePresetLabel,
                                  );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Preset "$sourcePresetLabel" ditempel ke ${ids.length} foto.',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _BatchDeckButton(
                            icon: Icons.content_cut_rounded,
                            label: 'Hapus BG',
                            onTap: () async {
                              final ids =
                                  await _ensureSelectedRegistered(allEntries);
                              if (ids.isEmpty || !context.mounted) return;
                              ref
                                  .read(photoLibraryProvider.notifier)
                                  .batchRemoveBackground(ids);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Hapus latar diterapkan ke ${ids.length} foto',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _BatchDeckButton(
                            icon: Icons.download_done_rounded,
                            label: 'Simpan (${_selectedIds.length})',
                            primary: true,
                            onTap: () => _runBatchExport(context, allEntries),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _runBatchExport(
    BuildContext context,
    List<_BatchEntry> allEntries,
  ) async {
    final ids = (await _ensureSelectedRegistered(allEntries)).toList();
    if (ids.isEmpty || !context.mounted) return;
    if (ids.length == 1) {
      context.push('/export/${ids.first}');
      return;
    }

    final library = ref.read(photoLibraryProvider);
    final prefs = ref.read(appPreferencesProvider);
    final options = ExportOptions(
      format: prefs.defaultExportFormat,
      colorSpace: prefs.defaultColorSpace,
      resolution: prefs.defaultExportResolution,
      compressionQuality: prefs.defaultCompressionQuality,
      includeExif: prefs.defaultIncludeExif,
    );
    final pipeline = FremExportPipeline();
    final progressNotifier =
        ValueNotifier<(int, int, double)>((1, ids.length, 0));

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Menyimpan ke Galeri'),
          content: ValueListenableBuilder<(int, int, double)>(
            valueListenable: progressNotifier,
            builder: (_, val, _) {
              final overall = ((val.$1 - 1) + val.$3) / val.$2;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Foto ${val.$1} dari ${val.$2}'),
                      Text(
                        '${(overall * 100).round()}%',
                        style: FremTypography.mono(
                          fontSize: 12,
                          color: Theme.of(ctx).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(FremRadius.full),
                    child: LinearProgressIndicator(value: overall, minHeight: 6),
                  ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                pipeline.cancel();
                Navigator.of(ctx).pop();
              },
              child: const Text('Batalkan'),
            ),
          ],
        ),
      ),
    );

    try {
      final selectedAssets = ids
          .map(library.photoById)
          .whereType<PhotoAsset>()
          .toList();
      final results = await pipeline.batchExport(
        assets: selectedAssets,
        configFor: library.configFor,
        options: options,
        saveAlbumName: prefs.saveAlbumName,
        watermarkText: prefs.watermarkEnabled ? prefs.watermarkText : null,
        watermarkPositionIndex: prefs.watermarkPosition.index,
        watermarkOpacity: prefs.watermarkOpacity,
        onProgress: (cur, total, p) => progressNotifier.value = (cur, total, p),
      );
      ref.read(appPreferencesProvider.notifier).refreshCacheSize();
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        setState(_selectedIds.clear);
        final savedCount = results.where((r) => r.savedToDeviceGallery).length;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              savedCount > 0
                  ? '$savedCount foto berhasil disimpan ke Album "${prefs.saveAlbumName}".'
                  : 'Ekspor selesai, tetapi izin penyimpanan galeri belum aktif.',
            ),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    } finally {
      progressNotifier.dispose();
    }
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: FremMotion.stateChange,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.full),
          border: Border.all(
            color: selected ? scheme.primaryContainer : scheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}

class _BatchDeckButton extends StatelessWidget {
  const _BatchDeckButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = primary ? scheme.onPrimaryContainer : scheme.onSurface;
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.md),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: primary ? scheme.primaryContainer : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.md),
          border: Border.all(
            color: primary ? scheme.primaryContainer : scheme.outlineVariant,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}
