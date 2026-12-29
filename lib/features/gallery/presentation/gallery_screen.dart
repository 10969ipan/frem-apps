import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/export_pipeline.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/export_options.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_photo_thumb.dart';

enum _GalleryTab { device, savedEdits }

enum _GalleryLayout { grid, list }

enum _GalleryKindFilter { all, raw, portrait, landscape, transparent }

enum _GalleryTimeFilter { all, day, week, month, customRange }

/// Gallery screen (`galeri_frem`) with Album browsing, Grid/List layout toggle,
/// type filters, Day/Week/Month/Custom-range date filters, Copy-Paste presets,
/// and Multi-Photo Batch Save to Gallery.
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({this.initialTab, super.key});

  final String? initialTab;

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  late _GalleryTab _tab;
  _GalleryLayout _layout = _GalleryLayout.grid;
  _GalleryKindFilter _kindFilter = _GalleryKindFilter.all;
  _GalleryTimeFilter _timeFilter = _GalleryTimeFilter.all;
  DateTime _anchorDate = DateTime.now();
  DateTimeRange? _customRange;
  bool _newestFirst = true;

  // Multi-select state for saving >1 edited photos to device gallery at once
  bool _multiSelectSaved = false;
  final Set<String> _selectedSavedIds = {};

  static const _monthsShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  static const _monthsFull = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab == 'saved'
        ? _GalleryTab.savedEdits
        : _GalleryTab.device;
  }

  @override
  void didUpdateWidget(covariant GalleryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab &&
        widget.initialTab != null) {
      setState(() {
        _tab = widget.initialTab == 'saved'
            ? _GalleryTab.savedEdits
            : _GalleryTab.device;
      });
    }
  }

  String _formatDate(DateTime dt) =>
      '${dt.day} ${_monthsShort[dt.month - 1]} ${dt.year}';

  String _formatDateTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${_formatDate(dt)} · $hh:$mm';
  }

  DateTime _startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime _startOfWeek(DateTime d) {
    final dayStart = _startOfDay(d);
    return dayStart.subtract(Duration(days: dayStart.weekday - 1));
  }

  bool _matchesTime(DateTime dt) {
    switch (_timeFilter) {
      case _GalleryTimeFilter.all:
        return true;
      case _GalleryTimeFilter.day:
        return dt.year == _anchorDate.year &&
            dt.month == _anchorDate.month &&
            dt.day == _anchorDate.day;
      case _GalleryTimeFilter.week:
        final ws = _startOfWeek(_anchorDate);
        final we = ws.add(const Duration(days: 7));
        return !dt.isBefore(ws) && dt.isBefore(we);
      case _GalleryTimeFilter.month:
        return dt.year == _anchorDate.year && dt.month == _anchorDate.month;
      case _GalleryTimeFilter.customRange:
        final range = _customRange;
        if (range == null) return true;
        final start = _startOfDay(range.start);
        final endExcl = _startOfDay(range.end).add(const Duration(days: 1));
        return !dt.isBefore(start) && dt.isBefore(endExcl);
    }
  }

  String _activePeriodLabel() {
    switch (_timeFilter) {
      case _GalleryTimeFilter.all:
        return 'Semua Waktu';
      case _GalleryTimeFilter.day:
        return _formatDate(_anchorDate);
      case _GalleryTimeFilter.week:
        final ws = _startOfWeek(_anchorDate);
        final we = ws.add(const Duration(days: 6));
        return '${ws.day} ${_monthsShort[ws.month - 1]} – ${we.day} ${_monthsShort[we.month - 1]} ${we.year}';
      case _GalleryTimeFilter.month:
        return '${_monthsFull[_anchorDate.month - 1]} ${_anchorDate.year}';
      case _GalleryTimeFilter.customRange:
        final r = _customRange;
        if (r == null) return 'Pilih Rentang';
        return '${_formatDate(r.start)} – ${_formatDate(r.end)}';
    }
  }

  void _stepTimeAnchor(int delta) {
    setState(() {
      switch (_timeFilter) {
        case _GalleryTimeFilter.day:
          _anchorDate = _anchorDate.add(Duration(days: delta));
        case _GalleryTimeFilter.week:
          _anchorDate = _anchorDate.add(Duration(days: delta * 7));
        case _GalleryTimeFilter.month:
          _anchorDate = DateTime(_anchorDate.year, _anchorDate.month + delta, 1);
        case _GalleryTimeFilter.all:
        case _GalleryTimeFilter.customRange:
          break;
      }
    });
  }

  Future<void> _pickCustomDateOrRange() async {
    final now = DateTime.now();
    if (_timeFilter == _GalleryTimeFilter.customRange) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2015),
        lastDate: now.add(const Duration(days: 1)),
        initialDateRange: _customRange ??
            DateTimeRange(
              start: now.subtract(const Duration(days: 7)),
              end: now,
            ),
      );
      if (picked != null && mounted) {
        setState(() => _customRange = picked);
      }
      return;
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: _anchorDate,
      firstDate: DateTime(2015),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (picked != null && mounted) {
      setState(() => _anchorDate = picked);
    }
  }

  bool _isDeviceRaw(AssetEntity e) {
    final t = (e.title ?? '').toLowerCase();
    return t.endsWith('.dng') ||
        t.endsWith('.raw') ||
        t.endsWith('.arw') ||
        t.endsWith('.cr2') ||
        t.endsWith('.nef');
  }

  List<AssetEntity> _filterDeviceAssets(List<AssetEntity> raw) {
    final out = raw.where((e) {
      if (!_matchesTime(e.createDateTime)) return false;
      switch (_kindFilter) {
        case _GalleryKindFilter.all:
          return true;
        case _GalleryKindFilter.raw:
          return _isDeviceRaw(e);
        case _GalleryKindFilter.portrait:
          return e.height > e.width;
        case _GalleryKindFilter.landscape:
          return e.width >= e.height;
        case _GalleryKindFilter.transparent:
          return (e.title ?? '').toLowerCase().endsWith('.png');
      }
    }).toList();
    if (!_newestFirst) {
      out.sort((a, b) => a.createDateTime.compareTo(b.createDateTime));
    }
    return out;
  }

  List<PhotoAsset> _filterSavedPhotos(List<PhotoAsset> raw) {
    final out = raw.where((p) {
      if (!_matchesTime(p.updatedAt)) return false;
      switch (_kindFilter) {
        case _GalleryKindFilter.all:
          return true;
        case _GalleryKindFilter.raw:
          return p.isRaw;
        case _GalleryKindFilter.portrait:
          return p.height > p.width;
        case _GalleryKindFilter.landscape:
          return p.width >= p.height;
        case _GalleryKindFilter.transparent:
          return p.hasTransparentBackground;
      }
    }).toList();
    out.sort((a, b) => _newestFirst
        ? b.updatedAt.compareTo(a.updatedAt)
        : a.updatedAt.compareTo(b.updatedAt));
    return out;
  }

  Future<void> _openDeviceAsset(AssetEntity entity) async {
    final resolved = await ref
        .read(deviceGalleryProvider.notifier)
        .resolveToPhotoAsset(entity);
    if (resolved == null || !mounted) return;
    final registered =
        ref.read(photoLibraryProvider.notifier).registerDevicePhoto(resolved);
    if (mounted) {
      context.push('/editor/${registered.id}');
    }
  }

  /// Batch-saves multiple edited photos sequentially into the device gallery
  /// with a real-time progress dialog (safe for entry-level RAM).
  Future<void> _batchSavePhotosToGallery(
    List<PhotoAsset> targets, {
    bool shareAfter = false,
  }) async {
    if (targets.isEmpty) return;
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
        ValueNotifier<(int, int, double)>((1, targets.length, 0.0));

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(
            shareAfter
                ? 'Menyiapkan ${targets.length} Foto'
                : 'Menyimpan ke Galeri',
          ),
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
      final results = await pipeline.batchExport(
        assets: targets,
        configFor: library.configFor,
        options: options,
        onProgress: (cur, total, p) => progressNotifier.value = (cur, total, p),
      );
      ref.read(appPreferencesProvider.notifier).refreshCacheSize();
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      final savedCount = results.where((r) => r.savedToDeviceGallery).length;
      setState(() {
        _multiSelectSaved = false;
        _selectedSavedIds.clear();
      });

      if (shareAfter) {
        await FremShareService.shareMultipleFiles(
          results.map((r) => r.outputPath).toList(),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              savedCount > 0
                  ? '$savedCount dari ${targets.length} foto berhasil disimpan ke Galeri (Album Frem).'
                  : 'Gagal menyimpan ke galeri. Periksa izin penyimpanan.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    } finally {
      progressNotifier.dispose();
    }
  }

  void _showAlbumPickerSheet(
    BuildContext context,
    DeviceGalleryState gallery,
  ) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: scheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(FremRadius.lg)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
              child: Row(
                children: [
                  Text(
                    'Pilih Album Galeri',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  Text(
                    '${gallery.albums.length} Album',
                    style: FremTypography.mono(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: gallery.albums.length,
                itemBuilder: (ctx, i) {
                  final album = gallery.albums[i];
                  final selected = album.id == gallery.selectedAlbum?.id;
                  return ListTile(
                    leading: Icon(
                      selected
                          ? Icons.folder_open_rounded
                          : Icons.folder_outlined,
                      color:
                          selected ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                    title: Text(
                      album.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${album.count}',
                          style: FremTypography.mono(
                            fontSize: 12,
                            color: selected
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        if (selected) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: scheme.primary,
                          ),
                        ],
                      ],
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      ref
                          .read(deviceGalleryProvider.notifier)
                          .selectAlbum(album);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final deviceGallery = ref.watch(deviceGalleryProvider);

    final filteredSaved = _filterSavedPhotos(library.photos);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: Row(
          children: [
            Text(
              l10n.navGallery,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(width: FremSpacing.gutterXs),
            if (library.photos.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  '${library.photos.length} Edit',
                  style: FremTypography.mono(
                    fontSize: 10,
                    color: scheme.primary,
                  ),
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _layout == _GalleryLayout.grid
                ? 'Ubah ke Tampilan List'
                : 'Ubah ke Tampilan Grid',
            icon: Icon(
              _layout == _GalleryLayout.grid
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded,
              size: 21,
            ),
            onPressed: () => setState(() {
              _layout = _layout == _GalleryLayout.grid
                  ? _GalleryLayout.list
                  : _GalleryLayout.grid;
            }),
          ),
          IconButton(
            tooltip: _newestFirst ? 'Urutan: Terbaru' : 'Urutan: Terlama',
            icon: Icon(
              _newestFirst
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
              size: 19,
            ),
            onPressed: () => setState(() => _newestFirst = !_newestFirst),
          ),
          IconButton(
            tooltip: 'Pilih Massal & Tempel Preset',
            icon: const Icon(Icons.checklist_rounded, size: 22),
            onPressed: () => context.push('/gallery/batch'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Copied preset quick-paste banner
          if (library.hasCopiedPreset)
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
                  border: Border.all(color: scheme.primary),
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
                      child: Text(
                        'Preset disalin: ${library.copiedPresetName ?? 'Kustom'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () =>
                          context.push('/gallery/batch?pasteMode=1'),
                      child: const Text('Tempel'),
                    ),
                    const SizedBox(width: 4),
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

          // Mode switcher: Device Gallery vs Saved Studio Edits
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FremSpacing.pageMargin,
              FremSpacing.gutterXs,
              FremSpacing.pageMargin,
              FremSpacing.gutterXs,
            ),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(FremRadius.full),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  _TabPill(
                    label:
                        '${deviceGallery.selectedAlbum?.name ?? 'Foto Perangkat'} (${deviceGallery.selectedAlbum?.count ?? deviceGallery.assets.length})',
                    selected: _tab == _GalleryTab.device,
                    onTap: () => setState(() {
                      _tab = _GalleryTab.device;
                      _multiSelectSaved = false;
                      _selectedSavedIds.clear();
                    }),
                  ),
                  _TabPill(
                    label: '${l10n.savedEdits} (${library.photos.length})',
                    selected: _tab == _GalleryTab.savedEdits,
                    onTap: () => setState(() => _tab = _GalleryTab.savedEdits),
                  ),
                ],
              ),
            ),
          ),

          // Filter bar: Time filter (Per Hari / Minggu / Bulan / Kustom) & Kind filter
          _buildFilterHeader(context),

          Expanded(
            child: _tab == _GalleryTab.device
                ? _buildDeviceContent(context, deviceGallery)
                : _buildSavedEditsContent(context, l10n, library, filteredSaved),
          ),

          // Multi-save bottom bar for Saved Edits (>1 photo at once!)
          if (_tab == _GalleryTab.savedEdits &&
              _multiSelectSaved &&
              _selectedSavedIds.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(FremSpacing.pageMargin),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(FremRadius.full),
                        ),
                      ),
                      onPressed: () {
                        final targets = filteredSaved
                            .where((p) => _selectedSavedIds.contains(p.id))
                            .toList();
                        _batchSavePhotosToGallery(targets, shareAfter: true);
                      },
                      icon: const Icon(Icons.share_outlined, size: 16),
                      label: Text('Bagikan (${_selectedSavedIds.length})'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(FremRadius.full),
                          ),
                        ),
                        onPressed: () {
                          final targets = filteredSaved
                              .where((p) => _selectedSavedIds.contains(p.id))
                              .toList();
                          _batchSavePhotosToGallery(targets);
                        },
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: Text(
                          'Simpan Galeri (${_selectedSavedIds.length})',
                        ),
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

  Widget _buildFilterHeader(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Row 1: Time filter chips (Semua, Per Hari, Per Minggu, Per Bulan, Kustom)
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: FremSpacing.pageMargin,
              vertical: 2,
            ),
            children: [
              _MiniFilterChip(
                icon: Icons.calendar_today_outlined,
                label: 'Semua Waktu',
                selected: _timeFilter == _GalleryTimeFilter.all,
                onTap: () =>
                    setState(() => _timeFilter = _GalleryTimeFilter.all),
              ),
              const SizedBox(width: 6),
              _MiniFilterChip(
                label: 'Per Hari',
                selected: _timeFilter == _GalleryTimeFilter.day,
                onTap: () => setState(() {
                  _timeFilter = _GalleryTimeFilter.day;
                  _anchorDate = DateTime.now();
                }),
              ),
              const SizedBox(width: 6),
              _MiniFilterChip(
                label: 'Per Minggu',
                selected: _timeFilter == _GalleryTimeFilter.week,
                onTap: () => setState(() {
                  _timeFilter = _GalleryTimeFilter.week;
                  _anchorDate = DateTime.now();
                }),
              ),
              const SizedBox(width: 6),
              _MiniFilterChip(
                label: 'Per Bulan',
                selected: _timeFilter == _GalleryTimeFilter.month,
                onTap: () => setState(() {
                  _timeFilter = _GalleryTimeFilter.month;
                  _anchorDate = DateTime.now();
                }),
              ),
              const SizedBox(width: 6),
              _MiniFilterChip(
                icon: Icons.date_range_rounded,
                label: 'Rentang',
                selected: _timeFilter == _GalleryTimeFilter.customRange,
                onTap: () async {
                  setState(() => _timeFilter = _GalleryTimeFilter.customRange);
                  await _pickCustomDateOrRange();
                },
              ),
            ],
          ),
        ),

        // Interactive date period stepper when Day / Week / Month / Custom is active
        if (_timeFilter != _GalleryTimeFilter.all)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FremSpacing.pageMargin,
              4,
              FremSpacing.pageMargin,
              2,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(FremRadius.md),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  if (_timeFilter != _GalleryTimeFilter.customRange)
                    InkWell(
                      borderRadius: BorderRadius.circular(FremRadius.full),
                      onTap: () => _stepTimeAnchor(-1),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.chevron_left_rounded, size: 18),
                      ),
                    ),
                  Expanded(
                    child: InkWell(
                      onTap: _pickCustomDateOrRange,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.event_outlined,
                            size: 13,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _activePeriodLabel(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FremTypography.mono(
                                fontSize: 11,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_timeFilter != _GalleryTimeFilter.customRange)
                    InkWell(
                      borderRadius: BorderRadius.circular(FremRadius.full),
                      onTap: () => _stepTimeAnchor(1),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.chevron_right_rounded, size: 18),
                      ),
                    ),
                ],
              ),
            ),
          ),

        // Row 2: Kind filter chips (Semua, RAW, Potret, Lanskap, Tanpa Latar)
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: FremSpacing.pageMargin,
              vertical: 2,
            ),
            children: [
              _MiniFilterChip(
                label: 'Semua Jenis',
                selected: _kindFilter == _GalleryKindFilter.all,
                onTap: () =>
                    setState(() => _kindFilter = _GalleryKindFilter.all),
              ),
              const SizedBox(width: 6),
              _MiniFilterChip(
                label: 'RAW',
                selected: _kindFilter == _GalleryKindFilter.raw,
                onTap: () =>
                    setState(() => _kindFilter = _GalleryKindFilter.raw),
              ),
              const SizedBox(width: 6),
              _MiniFilterChip(
                label: 'Potret',
                selected: _kindFilter == _GalleryKindFilter.portrait,
                onTap: () =>
                    setState(() => _kindFilter = _GalleryKindFilter.portrait),
              ),
              const SizedBox(width: 6),
              _MiniFilterChip(
                label: 'Lanskap',
                selected: _kindFilter == _GalleryKindFilter.landscape,
                onTap: () =>
                    setState(() => _kindFilter = _GalleryKindFilter.landscape),
              ),
              const SizedBox(width: 6),
              _MiniFilterChip(
                label: _tab == _GalleryTab.device ? 'PNG' : 'Tanpa Latar',
                selected: _kindFilter == _GalleryKindFilter.transparent,
                onTap: () => setState(
                  () => _kindFilter = _GalleryKindFilter.transparent,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDeviceContent(BuildContext context, DeviceGalleryState gallery) {
    final scheme = Theme.of(context).colorScheme;

    if (gallery.status == GalleryAccessStatus.loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    if (gallery.status == GalleryAccessStatus.denied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(FremSpacing.gutterLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.photo_library_outlined,
                size: 36,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: FremSpacing.gutterSm),
              const Text(
                'Akses Galeri Diperlukan',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                'Berikan izin foto agar Frem dapat menampilkan galeri terbaru dari perangkat Anda.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: FremSpacing.gutterMd),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton(
                    onPressed: () =>
                        ref.read(deviceGalleryProvider.notifier).loadInitial(),
                    child: const Text('Beri Izin'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => ref
                        .read(deviceGalleryProvider.notifier)
                        .openAppSettings(),
                    child: const Text('Pengaturan'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final filtered = _filterDeviceAssets(gallery.assets);

    return Column(
      children: [
        if (gallery.albums.isNotEmpty)
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Expanded(
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(
                      left: FremSpacing.pageMargin,
                      right: 6,
                      top: 4,
                      bottom: 4,
                    ),
                    itemCount: gallery.albums.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final album = gallery.albums[index];
                      final selected = album.id == gallery.selectedAlbum?.id;
                      return GestureDetector(
                        onTap: () => ref
                            .read(deviceGalleryProvider.notifier)
                            .selectAlbum(album),
                        child: AnimatedContainer(
                          duration: FremMotion.stateChange,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 4,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? scheme.primaryContainer
                                : scheme.surfaceContainer,
                            borderRadius:
                                BorderRadius.circular(FremRadius.full),
                            border: Border.all(
                              color: selected
                                  ? scheme.primaryContainer
                                  : scheme.outlineVariant,
                            ),
                          ),
                          child: Text(
                            '${album.name} (${album.count})',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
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
                Padding(
                  padding: const EdgeInsets.only(right: FremSpacing.pageMargin),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(FremRadius.full),
                    onTap: () => _showAlbumPickerSheet(context, gallery),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        shape: BoxShape.circle,
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Icon(
                        Icons.folder_outlined,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (gallery.isSwitchingAlbum)
          const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(FremSpacing.gutterLg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.filter_alt_off_outlined,
                          size: 36,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: FremSpacing.gutterSm),
                        Text(
                          gallery.assets.isEmpty
                              ? 'Belum ada foto di galeri perangkat.'
                              : 'Tidak ada foto untuk filter "${_activePeriodLabel()}".',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (_timeFilter != _GalleryTimeFilter.all ||
                            _kindFilter != _GalleryKindFilter.all) ...[
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: () => setState(() {
                              _timeFilter = _GalleryTimeFilter.all;
                              _kindFilter = _GalleryKindFilter.all;
                            }),
                            child: const Text('Reset Filter'),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () =>
                      ref.read(deviceGalleryProvider.notifier).loadInitial(),
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (scroll) {
                      if (scroll.metrics.pixels >=
                          scroll.metrics.maxScrollExtent - 280) {
                        ref.read(deviceGalleryProvider.notifier).loadMore();
                      }
                      return false;
                    },
                    child: _layout == _GalleryLayout.grid
                        ? GridView.builder(
                            padding: const EdgeInsets.fromLTRB(
                              FremSpacing.pageMargin,
                              FremSpacing.gutterXs,
                              FremSpacing.pageMargin,
                              FremSpacing.pageMargin,
                            ),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: FremSpacing.gutterXs,
                              crossAxisSpacing: FremSpacing.gutterXs,
                              childAspectRatio: 0.78,
                            ),
                            itemCount:
                                filtered.length + (gallery.hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= filtered.length) {
                                return const Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  ),
                                );
                              }
                              final entity = filtered[index];
                              return GestureDetector(
                                onTap: () => _openDeviceAsset(entity),
                                child: ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(FremRadius.md),
                                  child: DeviceAssetThumb(
                                    entity: entity,
                                    thumbSize: 260,
                                    showDateLabel: true,
                                  ),
                                ),
                              );
                            },
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              FremSpacing.pageMargin,
                              FremSpacing.gutterXs,
                              FremSpacing.pageMargin,
                              FremSpacing.pageMargin,
                            ),
                            itemCount:
                                filtered.length + (gallery.hasMore ? 1 : 0),
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: FremSpacing.gutterXs),
                            itemBuilder: (context, index) {
                              if (index >= filtered.length) {
                                return const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  ),
                                );
                              }
                              final entity = filtered[index];
                              return InkWell(
                                borderRadius:
                                    BorderRadius.circular(FremRadius.md),
                                onTap: () => _openDeviceAsset(entity),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerLow,
                                    borderRadius:
                                        BorderRadius.circular(FremRadius.md),
                                    border: Border.all(
                                        color: scheme.outlineVariant),
                                  ),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                            FremRadius.base),
                                        child: SizedBox(
                                          width: 58,
                                          height: 58,
                                          child: DeviceAssetThumb(
                                            entity: entity,
                                            thumbSize: 180,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              entity.title ?? 'Foto',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall,
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${entity.width} × ${entity.height} px',
                                              style: FremTypography.mono(
                                                fontSize: 11,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _formatDateTime(
                                                entity.createDateTime,
                                              ),
                                              style: FremTypography.mono(
                                                fontSize: 10.5,
                                                color: scheme.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.tune_rounded,
                                        size: 18,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildSavedEditsContent(
    BuildContext context,
    AppLocalizations l10n,
    PhotoLibraryState library,
    List<PhotoAsset> photos,
  ) {
    final scheme = Theme.of(context).colorScheme;

    if (library.photos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(FremSpacing.gutterLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.auto_fix_high_outlined,
                size: 36,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: FremSpacing.gutterSm),
              Text(
                'Belum ada hasil edit tersimpan',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Pilih foto di tab Foto Perangkat untuk mulai mengedit dan menyimpannya ke daftar siap ekspor.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: FremSpacing.gutterMd),
              FilledButton(
                onPressed: () => setState(() => _tab = _GalleryTab.device),
                child: const Text('Buka Foto Perangkat'),
              ),
            ],
          ),
        ),
      );
    }

    if (photos.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Tidak ada hasil edit pada filter "${_activePeriodLabel()}".',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => setState(() {
                _timeFilter = _GalleryTimeFilter.all;
                _kindFilter = _GalleryKindFilter.all;
              }),
              child: const Text('Reset Filter'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Action bar for Multi-Save to Gallery (>1 photo at once)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FremSpacing.pageMargin,
            4,
            FremSpacing.pageMargin,
            4,
          ),
          child: Row(
            children: [
              Text(
                '${photos.length} Berkas',
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              if (_multiSelectSaved) ...[
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_selectedSavedIds.length == photos.length) {
                        _selectedSavedIds.clear();
                      } else {
                        _selectedSavedIds
                          ..clear()
                          ..addAll(photos.map((p) => p.id));
                      }
                    });
                  },
                  child: Text(
                    _selectedSavedIds.length == photos.length
                        ? 'Batal Semua'
                        : 'Pilih Semua',
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _multiSelectSaved = false;
                    _selectedSavedIds.clear();
                  }),
                  child: const Text('Selesai'),
                ),
              ] else ...[
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(FremRadius.full),
                    ),
                  ),
                  onPressed: () => setState(() => _multiSelectSaved = true),
                  icon: const Icon(Icons.checklist_rounded, size: 15),
                  label: const Text('Pilih Banyak'),
                ),
                if (photos.length > 1) ...[
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      minimumSize: const Size(0, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(FremRadius.full),
                      ),
                    ),
                    onPressed: () => _batchSavePhotosToGallery(photos),
                    icon: const Icon(Icons.download_done_rounded, size: 15),
                    label: const Text('Simpan Semua'),
                  ),
                ],
              ],
            ],
          ),
        ),
        Expanded(
          child: _layout == _GalleryLayout.grid
              ? GridView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    FremSpacing.pageMargin,
                    4,
                    FremSpacing.pageMargin,
                    FremSpacing.pageMargin,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: FremSpacing.gutterXs,
                    crossAxisSpacing: FremSpacing.gutterXs,
                    childAspectRatio: 0.74,
                  ),
                  itemCount: photos.length,
                  itemBuilder: (context, i) {
                    final item = photos[i];
                    final selected = _selectedSavedIds.contains(item.id);
                    return GestureDetector(
                      onLongPress: () => setState(() {
                        _multiSelectSaved = true;
                        _selectedSavedIds.add(item.id);
                      }),
                      onTap: () {
                        if (_multiSelectSaved) {
                          setState(() {
                            if (selected) {
                              _selectedSavedIds.remove(item.id);
                            } else {
                              _selectedSavedIds.add(item.id);
                            }
                          });
                        } else {
                          context.push('/editor/${item.id}');
                        }
                      },
                      child: AnimatedContainer(
                        duration: FremMotion.stateChange,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(FremRadius.md),
                          border: Border.all(
                            color: selected
                                ? scheme.primary
                                : scheme.outlineVariant,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            FremPhotoThumb(
                              asset: item,
                              cacheWidth: 260,
                              config: library.configFor(item.id),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 4),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.78),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      item.presetLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontSize: 9.5,
                                            color: Colors.white,
                                          ),
                                    ),
                                    Text(
                                      DeviceAssetThumb.formatShortDate(
                                          item.updatedAt),
                                      style: FremTypography.mono(
                                        fontSize: 8.5,
                                        color: Colors.white
                                            .withValues(alpha: 0.85),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_multiSelectSaved)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? scheme.primaryContainer
                                        : Colors.black.withValues(alpha: 0.55),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: selected
                                          ? scheme.primary
                                          : Colors.white,
                                    ),
                                  ),
                                  child: selected
                                      ? Icon(
                                          Icons.check_rounded,
                                          size: 14,
                                          color: scheme.onPrimaryContainer,
                                        )
                                      : null,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    FremSpacing.pageMargin,
                    4,
                    FremSpacing.pageMargin,
                    FremSpacing.pageMargin,
                  ),
                  itemCount: photos.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: FremSpacing.gutterSm),
                  itemBuilder: (context, i) {
                    final item = photos[i];
                    final selected = _selectedSavedIds.contains(item.id);
                    return InkWell(
                      borderRadius: BorderRadius.circular(FremRadius.lg),
                      onLongPress: () => setState(() {
                        _multiSelectSaved = true;
                        _selectedSavedIds.add(item.id);
                      }),
                      onTap: () {
                        if (_multiSelectSaved) {
                          setState(() {
                            if (selected) {
                              _selectedSavedIds.remove(item.id);
                            } else {
                              _selectedSavedIds.add(item.id);
                            }
                          });
                        } else {
                          context.push('/editor/${item.id}');
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(FremSpacing.gutterSm),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(FremRadius.lg),
                          border: Border.all(
                            color: selected
                                ? scheme.primary
                                : scheme.outlineVariant,
                            width: selected ? 1.6 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (_multiSelectSaved) ...[
                              Checkbox(
                                value: selected,
                                onChanged: (v) => setState(() {
                                  if (v == true) {
                                    _selectedSavedIds.add(item.id);
                                  } else {
                                    _selectedSavedIds.remove(item.id);
                                  }
                                }),
                              ),
                            ],
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(FremRadius.md),
                              child: SizedBox(
                                width: 60,
                                height: 60,
                                child: FremPhotoThumb(
                                  asset: item,
                                  cacheWidth: 180,
                                  config: library.configFor(item.id),
                                ),
                              ),
                            ),
                            const SizedBox(width: FremSpacing.gutterSm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.fileName
                                        .replaceAll(RegExp(r'\.[^.]+$'), ''),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${item.presetLabel} · ${item.exportFormatTag}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: FremTypography.mono(
                                      fontSize: 11,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _formatDateTime(item.updatedAt),
                                    style: FremTypography.mono(
                                      fontSize: 10.5,
                                      color: i == 0
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!_multiSelectSaved) ...[
                              IconButton(
                                tooltip: 'Salin Preset',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.copy_rounded, size: 17),
                                onPressed: () {
                                  final cfg = library.configFor(item.id);
                                  ref
                                      .read(photoLibraryProvider.notifier)
                                      .copyPresetToClipboard(
                                        cfg,
                                        label: item.presetLabel,
                                      );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Preset "${item.presetLabel}" disalin.',
                                      ),
                                      action: SnackBarAction(
                                        label: 'Tempel',
                                        onPressed: () => context
                                            .push('/gallery/batch?pasteMode=1'),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(FremRadius.full),
                                  ),
                                ),
                                onPressed: () =>
                                    context.push('/export/${item.id}'),
                                icon:
                                    const Icon(Icons.upload_rounded, size: 15),
                                label: Text(l10n.exportAction),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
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
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: FremMotion.stateChange,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? scheme.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(FremRadius.full),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
          ),
        ),
      ),
    );
  }
}

class _MiniFilterChip extends StatelessWidget {
  const _MiniFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: FremMotion.stateChange,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.full),
          border: Border.all(
            color: selected ? scheme.primaryContainer : scheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: fg),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    color: fg,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
