import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/export_pipeline.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/export_options.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/frem_photo_thumb.dart';

enum _BatchFilter { all, raw, edited, transparent }

/// Multi-select Batch Edit gallery (`galeri_batch_edit` & `galeri_batch_edit_mode_terang`).
class BatchEditScreen extends ConsumerStatefulWidget {
  const BatchEditScreen({super.key});

  @override
  ConsumerState<BatchEditScreen> createState() => _BatchEditScreenState();
}

class _BatchEditScreenState extends ConsumerState<BatchEditScreen> {
  _BatchFilter _filter = _BatchFilter.all;
  final Set<String> _selectedIds = {};
  bool _autoRawColorAdaptation = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);

    final filtered = library.photos.where((p) {
      return switch (_filter) {
        _BatchFilter.all => true,
        _BatchFilter.raw => p.isRaw,
        _BatchFilter.edited => p.isEdited,
        _BatchFilter.transparent => p.hasTransparentBackground,
      };
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text(l10n.appName, style: Theme.of(context).textTheme.titleMedium),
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
          // Filter chips
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: FremSpacing.pageMargin,
                vertical: 6,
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
            child: GridView.builder(
              padding: const EdgeInsets.all(FremSpacing.pageMargin),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: FremSpacing.gutterXs,
                crossAxisSpacing: FremSpacing.gutterXs,
                childAspectRatio: 0.72,
              ),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final photo = filtered[index];
                final isSelected = _selectedIds.contains(photo.id);
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (isSelected) {
                        _selectedIds.remove(photo.id);
                      } else {
                        _selectedIds.add(photo.id);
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
                        FremPhotoThumb(
                          asset: photo,
                          cacheWidth: 260,
                          config: library.configFor(photo.id),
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
          // Bottom docked Batch Action Deck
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
                          'Preset: ${library.photos.first.presetLabel}',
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
                            icon: Icons.content_paste_rounded,
                            label: l10n.pasteAll,
                            onTap: () {
                              final sourceConfig =
                                  library.configFor(library.photos.first.id);
                              ref
                                  .read(photoLibraryProvider.notifier)
                                  .batchApplyConfig(
                                    _selectedIds,
                                    sourceConfig,
                                    adaptRawTone: _autoRawColorAdaptation,
                                  );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Preset ditempel ke ${_selectedIds.length} foto',
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _BatchDeckButton(
                            icon: Icons.content_cut_rounded,
                            label: l10n.removeBackground,
                            onTap: () {
                              ref
                                  .read(photoLibraryProvider.notifier)
                                  .batchRemoveBackground(_selectedIds);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Hapus latar diterapkan ke ${_selectedIds.length} foto',
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _BatchDeckButton(
                            icon: Icons.upload_rounded,
                            label: '${l10n.exportAction} (${_selectedIds.length})',
                            primary: true,
                            onTap: () => _runBatchExport(context, library),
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
    PhotoLibraryState library,
  ) async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    if (ids.length == 1) {
      context.push('/export/${ids.first}');
      return;
    }

    final prefs = ref.read(appPreferencesProvider);
    final options = ExportOptions(
      format: prefs.defaultExportFormat,
      colorSpace: prefs.defaultColorSpace,
    );
    final pipeline = FremExportPipeline();
    final progressNotifier = ValueNotifier<(int, int, double)>((1, ids.length, 0));

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Mengekspor Batch'),
          content: ValueListenableBuilder<(int, int, double)>(
            valueListenable: progressNotifier,
            builder: (_, val, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Foto ${val.$1} dari ${val.$2}'),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: val.$3),
              ],
            ),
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
      final selectedAssets = ids.map(library.photoById).toList();
      final results = await pipeline.batchExport(
        assets: selectedAssets,
        configFor: library.configFor,
        options: options,
        onProgress: (cur, total, p) => progressNotifier.value = (cur, total, p),
      );
      ref.read(appPreferencesProvider.notifier).refreshCacheSize();
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        setState(_selectedIds.clear);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${results.length} foto berhasil diekspor ke Galeri Frem.'),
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
