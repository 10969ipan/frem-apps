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

enum _GalleryViewMode { squareGrid, justifiedGrid, list }

enum _SegmentBy { day, week, month }

/// Clean, Lightroom-inspired Gallery screen (`galeri_frem`) featuring:
/// - Single clean toolbar (`Album ⌄`, Filter funnel, Sort, View Options `⋮`)
/// - Full 3-column Album Grid Sheet with real cover thumbnails
/// - Clean Checkbox Filter Sheet (`JPG/PNG`, `Mentah (RAW)`, `Potret`, `Lanskap`)
/// - View Options Sheet (`Kisi persegi`, `Kisi Rata kiri-kanan`, `Daftar`,
///   `Segmentasi kisi` toggle, and `Segmen menurut Hari / Minggu / Bulan` + custom date range)
/// - Multi-photo Batch Save to Gallery (`Simpan Semua` / `Pilih Banyak`).
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({this.initialTab, super.key});

  final String? initialTab;

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  late _GalleryTab _tab;
  _GalleryViewMode _viewMode = _GalleryViewMode.squareGrid;
  bool _segmentGrid = true;
  _SegmentBy _segmentBy = _SegmentBy.day;
  bool _newestFirst = true;
  DateTimeRange? _customDateRange;

  // Checkbox filters (like screenshot 1)
  bool _filterJpgPng = true;
  bool _filterRaw = true;
  bool _filterPortrait = true;
  bool _filterLandscape = true;

  // Collapsed date-segment headers
  final Set<String> _collapsedSegments = {};

  // Multi-select state for batch saving >1 edited photos to gallery
  bool _multiSelectSaved = false;
  final Set<String> _selectedSavedIds = {};

  static const _monthsFull = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  static const _monthsShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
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

  bool get _hasActiveFilter =>
      !_filterJpgPng ||
      !_filterRaw ||
      !_filterPortrait ||
      !_filterLandscape ||
      _customDateRange != null;

  String _segmentLabel(DateTime dt) {
    switch (_segmentBy) {
      case _SegmentBy.day:
        return '${_monthsFull[dt.month - 1]} ${dt.day}, ${dt.year}';
      case _SegmentBy.week:
        final d0 = DateTime(dt.year, dt.month, dt.day);
        final start = d0.subtract(Duration(days: d0.weekday - 1));
        final end = start.add(const Duration(days: 6));
        return 'Minggu ${start.day} ${_monthsShort[start.month - 1]} – ${end.day} ${_monthsShort[end.month - 1]} ${end.year}';
      case _SegmentBy.month:
        return '${_monthsFull[dt.month - 1]} ${dt.year}';
    }
  }

  String _segmentByText() => switch (_segmentBy) {
        _SegmentBy.day => 'Segmen menurut Hari',
        _SegmentBy.week => 'Segmen menurut Minggu',
        _SegmentBy.month => 'Segmen menurut Bulan',
      };

  String _formatDateTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${_monthsShort[dt.month - 1]} ${dt.day}, ${dt.year} · $hh:$mm';
  }

  bool _matchesDateRange(DateTime dt) {
    final range = _customDateRange;
    if (range == null) return true;
    final start =
        DateTime(range.start.year, range.start.month, range.start.day);
    final endExcl =
        DateTime(range.end.year, range.end.month, range.end.day)
            .add(const Duration(days: 1));
    return !dt.isBefore(start) && dt.isBefore(endExcl);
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
      if (!_matchesDateRange(e.createDateTime)) return false;
      final isRaw = _isDeviceRaw(e);
      if (isRaw && !_filterRaw) return false;
      if (!isRaw && !_filterJpgPng) return false;
      final isPortrait = e.height > e.width;
      if (isPortrait && !_filterPortrait) return false;
      if (!isPortrait && !_filterLandscape) return false;
      return true;
    }).toList();
    out.sort((a, b) => _newestFirst
        ? b.createDateTime.compareTo(a.createDateTime)
        : a.createDateTime.compareTo(b.createDateTime));
    return out;
  }

  List<PhotoAsset> _filterSavedPhotos(List<PhotoAsset> raw) {
    final out = raw.where((p) {
      if (!_matchesDateRange(p.updatedAt)) return false;
      if (p.isRaw && !_filterRaw) return false;
      if (!p.isRaw && !_filterJpgPng) return false;
      final isPortrait = p.height > p.width;
      if (isPortrait && !_filterPortrait) return false;
      if (!isPortrait && !_filterLandscape) return false;
      return true;
    }).toList();
    out.sort((a, b) => _newestFirst
        ? b.updatedAt.compareTo(a.updatedAt)
        : a.updatedAt.compareTo(b.updatedAt));
    return out;
  }

  List<({String label, List<T> items})> _groupBySegment<T>(
    List<T> items,
    DateTime Function(T) dateOf,
  ) {
    final map = <String, List<T>>{};
    for (final item in items) {
      final key = _segmentLabel(dateOf(item));
      (map[key] ??= <T>[]).add(item);
    }
    return map.entries
        .map((e) => (label: e.key, items: e.value))
        .toList(growable: false);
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
        saveAlbumName: prefs.saveAlbumName,
        watermarkText: prefs.watermarkEnabled ? prefs.watermarkText : null,
        watermarkPositionIndex: prefs.watermarkPosition.index,
        watermarkOpacity: prefs.watermarkOpacity,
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
                  ? '$savedCount dari ${targets.length} foto tersimpan di Album "${prefs.saveAlbumName}".'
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

  /// Screenshot 1 style: Clean Checkbox Filter bottom sheet
  void _showFilterSheet(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: scheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(FremRadius.lg)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          void toggle(VoidCallback fn) {
            setState(fn);
            setSheetState(() {});
          }

          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
                  child: Row(
                    children: [
                      Text(
                        'Filter',
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                      const Spacer(),
                      if (_hasActiveFilter)
                        TextButton(
                          onPressed: () => toggle(() {
                            _filterJpgPng = true;
                            _filterRaw = true;
                            _filterPortrait = true;
                            _filterLandscape = true;
                            _customDateRange = null;
                          }),
                          child: const Text('Reset'),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                CheckboxListTile(
                  secondary: const Icon(Icons.image_outlined, size: 22),
                  title: const Text('JPG / PNG'),
                  value: _filterJpgPng,
                  onChanged: (v) => toggle(() => _filterJpgPng = v ?? true),
                ),
                CheckboxListTile(
                  secondary: const Icon(Icons.raw_on_outlined, size: 22),
                  title: const Text('Mentah (RAW / DNG)'),
                  value: _filterRaw,
                  onChanged: (v) => toggle(() => _filterRaw = v ?? true),
                ),
                CheckboxListTile(
                  secondary: const Icon(Icons.crop_portrait_rounded, size: 22),
                  title: const Text('Foto Potret'),
                  value: _filterPortrait,
                  onChanged: (v) => toggle(() => _filterPortrait = v ?? true),
                ),
                CheckboxListTile(
                  secondary: const Icon(Icons.crop_landscape_rounded, size: 22),
                  title: const Text('Foto Lanskap'),
                  value: _filterLandscape,
                  onChanged: (v) => toggle(() => _filterLandscape = v ?? true),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.date_range_rounded, size: 22),
                  title: const Text('Rentang Tanggal Kustom'),
                  subtitle: Text(
                    _customDateRange == null
                        ? 'Semua tanggal'
                        : '${_monthsShort[_customDateRange!.start.month - 1]} ${_customDateRange!.start.day}, ${_customDateRange!.start.year} – ${_monthsShort[_customDateRange!.end.month - 1]} ${_customDateRange!.end.day}, ${_customDateRange!.end.year}',
                    style: FremTypography.mono(
                      fontSize: 11,
                      color: scheme.primary,
                    ),
                  ),
                  trailing: _customDateRange != null
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () =>
                              toggle(() => _customDateRange = null),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final now = DateTime.now();
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2015),
                      lastDate: now.add(const Duration(days: 1)),
                      initialDateRange: _customDateRange ??
                          DateTimeRange(
                            start: now.subtract(const Duration(days: 7)),
                            end: now,
                          ),
                    );
                    if (picked != null && mounted) {
                      setState(() => _customDateRange = picked);
                    }
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Screenshot 2 style: Clean `EDIT BATCH` & `LIHAT OPSI` bottom sheet
  void _showViewOptionsSheet(
    BuildContext context,
    List<PhotoAsset> filteredSaved,
  ) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: scheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(FremRadius.lg)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          void update(VoidCallback fn) {
            setState(fn);
            setSheetState(() {});
          }

          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                  child: Text(
                    'EDIT BATCH',
                    style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.0,
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.library_add_check_outlined),
                  title: const Text('Pilih'),
                  subtitle: Text(
                    _tab == _GalleryTab.savedEdits
                        ? 'Pilih banyak hasil edit untuk disimpan ke galeri'
                        : 'Pilih beberapa foto untuk tempel preset & simpan massal',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    if (_tab == _GalleryTab.savedEdits) {
                      setState(() => _multiSelectSaved = true);
                    } else {
                      context.push('/gallery/batch');
                    }
                  },
                ),
                if (_tab == _GalleryTab.savedEdits &&
                    filteredSaved.length > 1)
                  ListTile(
                    leading: const Icon(Icons.download_done_rounded),
                    title: Text(
                      'Simpan Semua ke Galeri (${filteredSaved.length})',
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _batchSavePhotosToGallery(filteredSaved);
                    },
                  ),
                const Divider(height: 8),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                  child: Text(
                    'LIHAT OPSI',
                    style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.0,
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
                ListTile(
                  leading: Icon(
                    Icons.grid_view_rounded,
                    color: _viewMode == _GalleryViewMode.squareGrid
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    'Kisi persegi',
                    style: TextStyle(
                      color: _viewMode == _GalleryViewMode.squareGrid
                          ? scheme.primary
                          : scheme.onSurface,
                    ),
                  ),
                  trailing: _viewMode == _GalleryViewMode.squareGrid
                      ? Icon(Icons.check_rounded, color: scheme.primary)
                      : null,
                  onTap: () =>
                      update(() => _viewMode = _GalleryViewMode.squareGrid),
                ),
                ListTile(
                  leading: Icon(
                    Icons.dashboard_outlined,
                    color: _viewMode == _GalleryViewMode.justifiedGrid
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    'Kisi Rata kiri-kanan',
                    style: TextStyle(
                      color: _viewMode == _GalleryViewMode.justifiedGrid
                          ? scheme.primary
                          : scheme.onSurface,
                    ),
                  ),
                  trailing: _viewMode == _GalleryViewMode.justifiedGrid
                      ? Icon(Icons.check_rounded, color: scheme.primary)
                      : null,
                  onTap: () =>
                      update(() => _viewMode = _GalleryViewMode.justifiedGrid),
                ),
                ListTile(
                  leading: Icon(
                    Icons.view_list_rounded,
                    color: _viewMode == _GalleryViewMode.list
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    'Tampilan Daftar (List)',
                    style: TextStyle(
                      color: _viewMode == _GalleryViewMode.list
                          ? scheme.primary
                          : scheme.onSurface,
                    ),
                  ),
                  trailing: _viewMode == _GalleryViewMode.list
                      ? Icon(Icons.check_rounded, color: scheme.primary)
                      : null,
                  onTap: () => update(() => _viewMode = _GalleryViewMode.list),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.view_agenda_outlined),
                  title: const Text('Segmentasi kisi'),
                  value: _segmentGrid,
                  onChanged: (v) => update(() => _segmentGrid = v),
                ),
                ListTile(
                  enabled: _segmentGrid,
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: Text(_segmentByText()),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showSegmentBySheet(context);
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSegmentBySheet(BuildContext context) {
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Text(
                'Segmen Kisi Menurut Waktu',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            const Divider(height: 1),
            for (final mode in _SegmentBy.values)
              ListTile(
                leading: Icon(
                  switch (mode) {
                    _SegmentBy.day => Icons.today_outlined,
                    _SegmentBy.week => Icons.view_week_outlined,
                    _SegmentBy.month => Icons.calendar_month_outlined,
                  },
                  color: _segmentBy == mode
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                title: Text(
                  switch (mode) {
                    _SegmentBy.day => 'Per Hari',
                    _SegmentBy.week => 'Per Minggu',
                    _SegmentBy.month => 'Per Bulan',
                  },
                ),
                trailing: _segmentBy == mode
                    ? Icon(Icons.check_rounded, color: scheme.primary)
                    : null,
                onTap: () {
                  setState(() {
                    _segmentBy = mode;
                    _collapsedSegments.clear();
                  });
                  Navigator.of(ctx).pop();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Screenshot 3 style: Clean full-height 3-column Album Grid Sheet with real covers!
  void _showAlbumGridSheet(
    BuildContext context,
    DeviceGalleryState gallery,
  ) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(FremRadius.lg)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.88,
        minChildSize: 0.55,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollCtrl) => SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top bar with X button
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 24),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Pilih Sumber & Album',
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              // Section: BUKA DARI (3 clean circular quick actions like Screenshot 3)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: Text(
                  'BUKA DARI',
                  style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.0,
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _QuickSourceIcon(
                      icon: Icons.photo_library_outlined,
                      label: 'Galeri Sistem',
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        final imported = await ref
                            .read(photoLibraryProvider.notifier)
                            .importFromGallery();
                        if (imported != null && context.mounted) {
                          context.push('/editor/${imported.id}');
                        }
                      },
                    ),
                    _QuickSourceIcon(
                      icon: Icons.auto_fix_high_outlined,
                      label: 'Hasil Edit',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        setState(() => _tab = _GalleryTab.savedEdits);
                      },
                    ),
                    _QuickSourceIcon(
                      icon: Icons.checklist_rounded,
                      label: 'Pilih Massal',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        context.push('/gallery/batch');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                child: Text(
                  'Album',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
              ),
              Expanded(
                child: gallery.albums.isEmpty
                    ? Center(
                        child: Text(
                          'Belum ada album perangkat terdeteksi.',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      )
                    : GridView.builder(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.72,
                        ),
                        itemCount: gallery.albums.length,
                        itemBuilder: (ctx, i) {
                          final album = gallery.albums[i];
                          final selected = _tab == _GalleryTab.device &&
                              album.id == gallery.selectedAlbum?.id;
                          return GestureDetector(
                            onTap: () {
                              Navigator.of(ctx).pop();
                              setState(() => _tab = _GalleryTab.device);
                              ref
                                  .read(deviceGalleryProvider.notifier)
                                  .selectAlbum(album);
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AspectRatio(
                                  aspectRatio: 1.0,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: scheme.surfaceContainerLow,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: selected
                                            ? scheme.primary
                                            : scheme.outlineVariant,
                                        width: selected ? 2.0 : 1.0,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: album.coverAsset != null
                                        ? DeviceAssetThumb(
                                            entity: album.coverAsset!,
                                            thumbSize: 240,
                                            showRawBadge: false,
                                          )
                                        : Center(
                                            child: Icon(
                                              Icons.photo_library_outlined,
                                              size: 30,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  album.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(ctx)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        color: selected
                                            ? scheme.primary
                                            : scheme.onSurface,
                                      ),
                                ),
                                Text(
                                  '${album.count}',
                                  style: FremTypography.mono(
                                    fontSize: 11,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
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

    final activeAlbumLabel = _tab == _GalleryTab.device
        ? (deviceGallery.selectedAlbum?.name ?? 'Foto di perangkat')
        : '${l10n.savedEdits} (${library.photos.length})';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: Text(
          l10n.navGallery,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        actions: [
          // Clean pill to switch between Device Photos & Saved Studio Edits
          Padding(
            padding: const EdgeInsets.only(right: FremSpacing.gutterSm),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(FremRadius.full),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _CompactModeChip(
                    label: 'Perangkat',
                    selected: _tab == _GalleryTab.device,
                    onTap: () => setState(() {
                      _tab = _GalleryTab.device;
                      _multiSelectSaved = false;
                      _selectedSavedIds.clear();
                    }),
                  ),
                  _CompactModeChip(
                    label: 'Edit (${library.photos.length})',
                    selected: _tab == _GalleryTab.savedEdits,
                    onTap: () => setState(() => _tab = _GalleryTab.savedEdits),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Copied preset quick-paste banner (only when clipboard has a preset)
          if (library.hasCopiedPreset)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FremSpacing.pageMargin,
                4,
                FremSpacing.pageMargin,
                4,
              ),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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

          // SINGLE CLEAN TOOLBAR (persis Screenshot 1 & 2: Album Dropdown kiri + Filter/Sort/More kanan)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FremSpacing.pageMargin,
              4,
              8,
              4,
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(FremRadius.md),
                    onTap: () => _showAlbumGridSheet(context, deviceGallery),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              activeAlbumLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.keyboard_arrow_down_rounded, size: 22),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Filter',
                  icon: Icon(
                    _hasActiveFilter
                        ? Icons.filter_alt_rounded
                        : Icons.filter_alt_outlined,
                    size: 21,
                    color: _hasActiveFilter
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  onPressed: () => _showFilterSheet(context),
                ),
                IconButton(
                  tooltip: _newestFirst ? 'Urut: Terbaru' : 'Urut: Terlama',
                  icon: Icon(
                    Icons.sort_rounded,
                    size: 21,
                    color: !_newestFirst
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  onPressed: () {
                    setState(() => _newestFirst = !_newestFirst);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          duration: const Duration(milliseconds: 1100),
                          content: Text(
                            _newestFirst
                                ? 'Diurutkan: Terbaru terlebih dahulu'
                                : 'Diurutkan: Terlama terlebih dahulu',
                          ),
                        ),
                      );
                  },
                ),
                IconButton(
                  tooltip: 'Opsi Tampilan & Batch',
                  icon: const Icon(Icons.more_vert_rounded, size: 21),
                  onPressed: () =>
                      _showViewOptionsSheet(context, filteredSaved),
                ),
              ],
            ),
          ),

          // Compact active date-range pill only if custom date range is selected
          if (_customDateRange != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FremSpacing.pageMargin,
                0,
                FremSpacing.pageMargin,
                6,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(FremRadius.full),
                      border: Border.all(color: scheme.primary),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.date_range_rounded,
                          size: 13,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_monthsShort[_customDateRange!.start.month - 1]} ${_customDateRange!.start.day} – ${_monthsShort[_customDateRange!.end.month - 1]} ${_customDateRange!.end.day}, ${_customDateRange!.end.year}',
                          style: FremTypography.mono(
                            fontSize: 11,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => setState(() => _customDateRange = null),
                          child: const Icon(Icons.close_rounded, size: 14),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          if (deviceGallery.isSwitchingAlbum)
            const LinearProgressIndicator(minHeight: 2),

          // Main Gallery Body
          Expanded(
            child: _tab == _GalleryTab.device
                ? _buildDeviceBody(context, deviceGallery)
                : _buildSavedBody(context, l10n, library, filteredSaved),
          ),

          // Multi-Save to Gallery Bottom Bar when multi-select is active on Saved Edits
          if (_tab == _GalleryTab.savedEdits && _multiSelectSaved)
            Container(
              padding: const EdgeInsets.fromLTRB(
                FremSpacing.pageMargin,
                10,
                FremSpacing.pageMargin,
                12,
              ),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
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
                          '${_selectedSavedIds.length} foto dipilih',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              if (_selectedSavedIds.length ==
                                  filteredSaved.length) {
                                _selectedSavedIds.clear();
                              } else {
                                _selectedSavedIds
                                  ..clear()
                                  ..addAll(filteredSaved.map((p) => p.id));
                              }
                            });
                          },
                          child: Text(
                            _selectedSavedIds.length == filteredSaved.length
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
                      ],
                    ),
                    if (_selectedSavedIds.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(FremRadius.full),
                              ),
                            ),
                            onPressed: () {
                              final targets = filteredSaved
                                  .where(
                                      (p) => _selectedSavedIds.contains(p.id))
                                  .toList();
                              _batchSavePhotosToGallery(
                                targets,
                                shareAfter: true,
                              );
                            },
                            icon: const Icon(Icons.share_outlined, size: 16),
                            label: Text('Bagikan (${_selectedSavedIds.length})'),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(FremRadius.full),
                                ),
                              ),
                              onPressed: () {
                                final targets = filteredSaved
                                    .where(
                                        (p) => _selectedSavedIds.contains(p.id))
                                    .toList();
                                _batchSavePhotosToGallery(targets);
                              },
                              icon: const Icon(Icons.download_done_rounded,
                                  size: 18),
                              label: Text(
                                'Simpan Galeri (${_selectedSavedIds.length})',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDeviceBody(BuildContext context, DeviceGalleryState gallery) {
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
    if (filtered.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.collections_outlined,
              size: 38,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: FremSpacing.gutterSm),
            Text(
              gallery.assets.isEmpty
                  ? 'Foto di perangkat belum tersedia.'
                  : 'Tidak ada foto yang cocok dengan filter aktif.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (_hasActiveFilter) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => setState(() {
                  _filterJpgPng = true;
                  _filterRaw = true;
                  _filterPortrait = true;
                  _filterLandscape = true;
                  _customDateRange = null;
                }),
                child: const Text('Reset Filter'),
              ),
            ],
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(deviceGalleryProvider.notifier).loadInitial(),
      child: NotificationListener<ScrollNotification>(
        onNotification: (scroll) {
          if (scroll.metrics.pixels >= scroll.metrics.maxScrollExtent - 280) {
            ref.read(deviceGalleryProvider.notifier).loadMore();
          }
          return false;
        },
        child: _segmentGrid
            ? _buildSegmentedDeviceSlivers(context, filtered, gallery.hasMore)
            : _buildFlatDeviceView(context, filtered, gallery.hasMore),
      ),
    );
  }

  Widget _buildSegmentedDeviceSlivers(
    BuildContext context,
    List<AssetEntity> items,
    bool hasMore,
  ) {
    final groups = _groupBySegment(items, (e) => e.createDateTime);
    final crossCount = _viewMode == _GalleryViewMode.squareGrid ? 4 : 3;
    final aspect = _viewMode == _GalleryViewMode.squareGrid ? 1.0 : 0.78;

    return CustomScrollView(
      slivers: [
        for (final g in groups) ...[
          SliverToBoxAdapter(
            child: _SegmentHeader(
              title: g.label,
              count: g.items.length,
              collapsed: _collapsedSegments.contains(g.label),
              onTap: () => setState(() {
                if (!_collapsedSegments.remove(g.label)) {
                  _collapsedSegments.add(g.label);
                }
              }),
            ),
          ),
          if (!_collapsedSegments.contains(g.label))
            if (_viewMode == _GalleryViewMode.list)
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FremSpacing.pageMargin,
                ),
                sliver: SliverList.separated(
                  itemCount: g.items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (ctx, i) => _deviceListTile(ctx, g.items[i]),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossCount,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                    childAspectRatio: aspect,
                  ),
                  itemCount: g.items.length,
                  itemBuilder: (ctx, i) => GestureDetector(
                    onTap: () => _openDeviceAsset(g.items[i]),
                    child: DeviceAssetThumb(
                      entity: g.items[i],
                      thumbSize: 240,
                    ),
                  ),
                ),
              ),
        ],
        if (hasMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 20)),
      ],
    );
  }

  Widget _buildFlatDeviceView(
    BuildContext context,
    List<AssetEntity> items,
    bool hasMore,
  ) {
    if (_viewMode == _GalleryViewMode.list) {
      return ListView.separated(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        itemCount: items.length + (hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (ctx, i) {
          if (i >= items.length) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          return _deviceListTile(ctx, items[i]);
        },
      );
    }

    final crossCount = _viewMode == _GalleryViewMode.squareGrid ? 4 : 3;
    final aspect = _viewMode == _GalleryViewMode.squareGrid ? 1.0 : 0.78;
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossCount,
        mainAxisSpacing: 3,
        crossAxisSpacing: 3,
        childAspectRatio: aspect,
      ),
      itemCount: items.length + (hasMore ? 1 : 0),
      itemBuilder: (ctx, i) {
        if (i >= items.length) {
          return const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        return GestureDetector(
          onTap: () => _openDeviceAsset(items[i]),
          child: DeviceAssetThumb(
            entity: items[i],
            thumbSize: 240,
            showDateLabel: true,
          ),
        );
      },
    );
  }

  Widget _deviceListTile(BuildContext context, AssetEntity entity) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.md),
      onTap: () => _openDeviceAsset(entity),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(FremRadius.md),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(FremRadius.base),
              child: SizedBox(
                width: 56,
                height: 56,
                child: DeviceAssetThumb(entity: entity, thumbSize: 180),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entity.title ?? 'Foto',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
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
                    _formatDateTime(entity.createDateTime),
                    style: FremTypography.mono(
                      fontSize: 10.5,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.tune_rounded, size: 18, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  Widget _buildSavedBody(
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
                'Pilih foto di tab Perangkat untuk mulai mengedit dan menyimpannya ke daftar siap ekspor.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: FremSpacing.gutterMd),
              FilledButton(
                onPressed: () => setState(() => _tab = _GalleryTab.device),
                child: const Text('Buka Foto di Perangkat'),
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
              'Tidak ada hasil edit yang cocok dengan filter aktif.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => setState(() {
                _filterJpgPng = true;
                _filterRaw = true;
                _filterPortrait = true;
                _filterLandscape = true;
                _customDateRange = null;
              }),
              child: const Text('Reset Filter'),
            ),
          ],
        ),
      );
    }

    final groups = _segmentGrid
        ? _groupBySegment(photos, (p) => p.updatedAt)
        : [(label: '', items: photos)];
    final crossCount = _viewMode == _GalleryViewMode.squareGrid ? 4 : 3;
    final aspect = _viewMode == _GalleryViewMode.squareGrid ? 1.0 : 0.78;

    return CustomScrollView(
      slivers: [
        for (final g in groups) ...[
          if (g.label.isNotEmpty)
            SliverToBoxAdapter(
              child: _SegmentHeader(
                title: g.label,
                count: g.items.length,
                collapsed: _collapsedSegments.contains(g.label),
                onTap: () => setState(() {
                  if (!_collapsedSegments.remove(g.label)) {
                    _collapsedSegments.add(g.label);
                  }
                }),
              ),
            ),
          if (g.label.isEmpty || !_collapsedSegments.contains(g.label))
            if (_viewMode == _GalleryViewMode.list)
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FremSpacing.pageMargin,
                  vertical: 4,
                ),
                sliver: SliverList.separated(
                  itemCount: g.items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) =>
                      _savedListTile(ctx, l10n, library, g.items[i]),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossCount,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                    childAspectRatio: aspect,
                  ),
                  itemCount: g.items.length,
                  itemBuilder: (ctx, i) =>
                      _savedGridTile(ctx, library, g.items[i]),
                ),
              ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 20)),
      ],
    );
  }

  Widget _savedGridTile(
    BuildContext context,
    PhotoLibraryState library,
    PhotoAsset item,
  ) {
    final scheme = Theme.of(context).colorScheme;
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
      child: Stack(
        fit: StackFit.expand,
        children: [
          FremPhotoThumb(
            asset: item,
            cacheWidth: 240,
            config: library.configFor(item.id),
          ),
          if (selected)
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: scheme.primary, width: 2.5),
                color: scheme.primary.withValues(alpha: 0.18),
              ),
            ),
          if (_multiSelectSaved)
            Positioned(
              top: 5,
              right: 5,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: selected
                      ? scheme.primaryContainer
                      : Colors.black.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? scheme.primary : Colors.white,
                  ),
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 13,
                        color: scheme.onPrimaryContainer,
                      )
                    : null,
              ),
            ),
        ],
      ),
    );
  }

  Widget _savedListTile(
    BuildContext context,
    AppLocalizations l10n,
    PhotoLibraryState library,
    PhotoAsset item,
  ) {
    final scheme = Theme.of(context).colorScheme;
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
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.6 : 1.0,
          ),
        ),
        child: Row(
          children: [
            if (_multiSelectSaved)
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
            ClipRRect(
              borderRadius: BorderRadius.circular(FremRadius.md),
              child: SizedBox(
                width: 58,
                height: 58,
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
                    item.fileName.replaceAll(RegExp(r'\.[^.]+$'), ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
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
                      color: scheme.primary,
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
                  ref.read(photoLibraryProvider.notifier).copyPresetToClipboard(
                        library.configFor(item.id),
                        label: item.presetLabel,
                      );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Preset "${item.presetLabel}" disalin.'),
                      action: SnackBarAction(
                        label: 'Tempel',
                        onPressed: () =>
                            context.push('/gallery/batch?pasteMode=1'),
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
                    borderRadius: BorderRadius.circular(FremRadius.full),
                  ),
                ),
                onPressed: () => context.push('/export/${item.id}'),
                icon: const Icon(Icons.upload_rounded, size: 15),
                label: Text(l10n.exportAction),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SegmentHeader extends StatelessWidget {
  const _SegmentHeader({
    required this.title,
    required this.count,
    required this.collapsed,
    required this.onTap,
  });

  final String title;
  final int count;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
            Text(
              '$count',
              style: FremTypography.mono(
                fontSize: 12,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              collapsed
                  ? Icons.keyboard_arrow_right_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactModeChip extends StatelessWidget {
  const _CompactModeChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(FremRadius.full),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 11,
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}

class _QuickSourceIcon extends StatelessWidget {
  const _QuickSourceIcon({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.md),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Icon(icon, size: 22, color: scheme.primary),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}
