import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/export_pipeline.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/models/export_options.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/copied_preset_banner.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_justified_photo_grid.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import '../../editor/presentation/editor_workspace_screen.dart';

enum _GalleryTab { device, savedEdits }

enum _GalleryViewMode { squareGrid, justifiedGrid, list }

enum _SegmentBy { day, week, month }

/// Lightroom-inspired Gallery (`galeri_frem`) matching the user's 4 reference layouts:
/// - Clean single toolbar (`Foto di perangkat ⌄` / `Semua foto ⌄`, Filter, Sort, `⋮`)
/// - Full 3-column Album Grid Sheet with real cover thumbnails
/// - Hold-to-Select directly in `Foto di perangkat` (RAW/Device) with numbered circles,
///   per-day checkboxes, and bottom bar: `Impor`, `Tempel`, `Kolase`, `Bagikan`
/// - Justified Grid (`Kisi Rata kiri-kanan`) & Hold-to-Select in `Edit` (Studio copies)
///   with bottom bar: `Bagikan`, `Simpan`, `Kolase`, `Tempelkan`, `Info`, `Hapus`
///   (deletes Studio copies ONLY without touching original RAW/Gallery files).
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({this.initialTab, super.key});

  final String? initialTab;

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  static const Color _selectionBlue = Color(0xFF1D6FE2);

  late _GalleryTab _tab;
  _GalleryViewMode _deviceViewMode = _GalleryViewMode.squareGrid;
  _GalleryViewMode _savedViewMode = _GalleryViewMode.justifiedGrid;
  bool _segmentGrid = true;
  _SegmentBy _segmentBy = _SegmentBy.day;
  bool _newestFirst = true;
  DateTimeRange? _customDateRange;

  // Checkbox filters
  bool _filterJpgPng = true;
  bool _filterRaw = true;
  bool _filterPortrait = true;
  bool _filterLandscape = true;

  // Collapsed date-segment headers
  final Set<String> _collapsedSegments = {};

  // Ordered Hold-to-Select lists so numbered badges (1, 2, 3...) stay deterministic
  bool _selectingDevice = false;
  final List<String> _selectedDeviceIds = [];

  bool _selectingSaved = false;
  final List<String> _selectedSavedIds = [];

  bool _busyBatch = false;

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
        _exitSelection();
      });
    }
  }

  _GalleryViewMode get _activeViewMode =>
      _tab == _GalleryTab.device ? _deviceViewMode : _savedViewMode;

  void _setActiveViewMode(_GalleryViewMode mode) {
    if (_tab == _GalleryTab.device) {
      _deviceViewMode = mode;
    } else {
      _savedViewMode = mode;
    }
  }

  bool get _isSelecting =>
      _tab == _GalleryTab.device ? _selectingDevice : _selectingSaved;

  int get _selectedCount => _tab == _GalleryTab.device
      ? _selectedDeviceIds.length
      : _selectedSavedIds.length;

  void _exitSelection() {
    _selectingDevice = false;
    _selectedDeviceIds.clear();
    _selectingSaved = false;
    _selectedSavedIds.clear();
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

  String _segmentByText(AppLocalizations l10n) => switch (_segmentBy) {
        _SegmentBy.day => l10n.trSegmentByDay,
        _SegmentBy.week => l10n.trSegmentByWeek,
        _SegmentBy.month => l10n.trSegmentByMonth,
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

  void _toggleDeviceSelection(String id) {
    setState(() {
      _selectingDevice = true;
      if (_selectedDeviceIds.contains(id)) {
        _selectedDeviceIds.remove(id);
        if (_selectedDeviceIds.isEmpty) _selectingDevice = false;
      } else {
        _selectedDeviceIds.add(id);
      }
    });
  }

  void _toggleSavedSelection(String id) {
    setState(() {
      _selectingSaved = true;
      if (_selectedSavedIds.contains(id)) {
        _selectedSavedIds.remove(id);
        if (_selectedSavedIds.isEmpty) _selectingSaved = false;
      } else {
        _selectedSavedIds.add(id);
      }
    });
  }

  /// Opens a single device photo as an independent Studio copy so RAW/gallery stays untouched,
  /// passing sibling album photos so the user can swipe left/right inside the Editor.
  Future<void> _openDeviceAssetAsStudioCopy(AssetEntity entity) async {
    final siblings = _filterDeviceAssets(ref.read(deviceGalleryProvider).assets);
    final idx = siblings.indexWhere((e) => e.id == entity.id);
    final resolved = await ref
        .read(deviceGalleryProvider.notifier)
        .resolveToPhotoAsset(entity);
    if (resolved == null || !mounted) return;
    final studioCopy = await ref
        .read(photoLibraryProvider.notifier)
        .importDevicePhotoAsStudioCopy(resolved);
    if (mounted) {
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

  /// Imports selected device photos into Frem's Studio (`Edit`) as separate files,
  /// optionally applying the copied preset from clipboard at the same time!
  Future<void> _importSelectedDevicePhotos(
    List<AssetEntity> allFiltered, {
    bool applyCopiedPreset = false,
  }) async {
    final library = ref.read(photoLibraryProvider);
    if (applyCopiedPreset && !library.hasCopiedPreset) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Belum ada preset yang disalin. Salin preset dulu di menu Edit atau Hasil Edit.',
          ),
        ),
      );
      return;
    }

    final targets = allFiltered
        .where((e) => _selectedDeviceIds.contains(e.id))
        .toList();
    if (targets.isEmpty) return;

    setState(() => _busyBatch = true);
    var importedCount = 0;
    try {
      final devCtrl = ref.read(deviceGalleryProvider.notifier);
      final libCtrl = ref.read(photoLibraryProvider.notifier);
      for (final entity in targets) {
        final resolved = await devCtrl.resolveToPhotoAsset(entity);
        if (resolved == null) continue;
        await libCtrl.importDevicePhotoAsStudioCopy(
          resolved,
          initialConfig: applyCopiedPreset ? library.copiedPresetConfig : null,
          presetLabel: applyCopiedPreset ? library.copiedPresetName : null,
        );
        importedCount++;
      }
    } finally {
      if (mounted) {
        setState(() {
          _busyBatch = false;
          _exitSelection();
        });
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          applyCopiedPreset
              ? '$importedCount foto diimpor & ditempel preset "${library.copiedPresetName}".'
              : '$importedCount foto diimpor ke Edit (terpisah dari file asli galeri).',
        ),
        action: SnackBarAction(
          label: 'Lihat Edit',
          onPressed: () => setState(() => _tab = _GalleryTab.savedEdits),
        ),
      ),
    );
  }

  Future<void> _openCollageFromDeviceSelection(
    List<AssetEntity> allFiltered,
  ) async {
    final targets = allFiltered
        .where((e) => _selectedDeviceIds.contains(e.id))
        .take(4)
        .toList();
    if (targets.isEmpty) return;
    setState(() => _busyBatch = true);
    final paths = <String>[];
    try {
      for (final e in targets) {
        final f = await e.originFile ?? await e.file;
        if (f != null) paths.add(f.path);
      }
    } finally {
      if (mounted) {
        setState(() {
          _busyBatch = false;
          _exitSelection();
        });
      }
    }
    if (paths.isNotEmpty && mounted) {
      context.push('/tools/collage', extra: paths);
    }
  }

  Future<void> _shareSelectedDevicePhotos(List<AssetEntity> allFiltered) async {
    final targets = allFiltered
        .where((e) => _selectedDeviceIds.contains(e.id))
        .toList();
    if (targets.isEmpty) return;
    setState(() => _busyBatch = true);
    final paths = <String>[];
    try {
      for (final e in targets) {
        final f = await e.originFile ?? await e.file;
        if (f != null) paths.add(f.path);
      }
    } finally {
      if (mounted) {
        setState(() {
          _busyBatch = false;
          _exitSelection();
        });
      }
    }
    if (paths.isNotEmpty) {
      await FremShareService.shareMultipleFiles(paths);
    }
  }

  void _pastePresetToSelectedSavedPhotos(List<PhotoAsset> filteredSaved) {
    final library = ref.read(photoLibraryProvider);
    if (!library.hasCopiedPreset) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Belum ada preset yang disalin. Salin preset dari salah satu foto terlebih dahulu.',
          ),
        ),
      );
      return;
    }
    final ids = _selectedSavedIds.toSet();
    if (ids.isEmpty) return;

    ref.read(photoLibraryProvider.notifier).batchApplyConfig(
          ids,
          library.copiedPresetConfig!,
          adaptRawTone: true,
          presetLabel: library.copiedPresetName,
        );
    final count = ids.length;
    setState(_exitSelection);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Preset "${library.copiedPresetName}" ditempelkan ke $count foto.',
        ),
      ),
    );
  }

  Future<void> _confirmDeleteSelectedSavedPhotos() async {
    final l10n = AppLocalizations.of(context);
    final ids = _selectedSavedIds.toSet();
    if (ids.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.trDeleteFromEditsTitle),
        content: Text(
          '${ids.length} ${l10n.trPhotos}\n\n${l10n.trDeleteRawSafeNote}',
        ),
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

    final removed =
        await ref.read(photoLibraryProvider.notifier).deleteStudioPhotos(ids);
    if (mounted) {
      setState(_exitSelection);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$removed salinan edit dihapus. Foto asli di galeri tetap aman.',
          ),
        ),
      );
    }
  }

  void _showSelectedSavedInfo(List<PhotoAsset> filteredSaved) {
    final first = filteredSaved
        .where((p) => _selectedSavedIds.contains(p.id))
        .firstOrNull;
    if (first == null) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(FremRadius.lg)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Info Foto Studio',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              _InfoRow('Nama Berkas', first.fileName),
              _InfoRow('Dimensi', '${first.width} × ${first.height} px'),
              _InfoRow('Preset Aktif', first.presetLabel),
              _InfoRow('Format', first.exportFormatTag),
              _InfoRow('Kamera / Lensa', '${first.lensModel} · ISO ${first.iso} · ${first.aperture}'),
              _InfoRow('Terakhir Diedit', _formatDateTime(first.updatedAt)),
              _InfoRow(
                'Penyimpanan',
                first.filePath.contains('frem_studio_copies')
                    ? 'Salinan Studio (terpisah dari file RAW/Galeri)'
                    : 'Berkas Lokal',
              ),
            ],
          ),
        ),
      ),
    );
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
        watermark: WatermarkExportSpec.fromPreferences(prefs),
        onProgress: (cur, total, p) => progressNotifier.value = (cur, total, p),
      );
      ref.read(appPreferencesProvider.notifier).refreshCacheSize();
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      final savedCount = results.where((r) => r.savedToDeviceGallery).length;
      setState(_exitSelection);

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

  /// Filter bottom sheet (checkboxes)
  void _showFilterSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
                        l10n.trFilterTitle,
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
                          child: Text(l10n.trReset),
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
                  title: Text(l10n.trRawFiles),
                  value: _filterRaw,
                  onChanged: (v) => toggle(() => _filterRaw = v ?? true),
                ),
                CheckboxListTile(
                  secondary: const Icon(Icons.crop_portrait_rounded, size: 22),
                  title: Text(l10n.trPortraitPhotos),
                  value: _filterPortrait,
                  onChanged: (v) => toggle(() => _filterPortrait = v ?? true),
                ),
                CheckboxListTile(
                  secondary: const Icon(Icons.crop_landscape_rounded, size: 22),
                  title: Text(l10n.trLandscapePhotos),
                  value: _filterLandscape,
                  onChanged: (v) => toggle(() => _filterLandscape = v ?? true),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.date_range_rounded, size: 22),
                  title: Text(l10n.trCustomDateRange),
                  subtitle: Text(
                    _customDateRange == null
                        ? l10n.trAllDates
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

  /// View Options & Batch Selection sheet (`EDIT BATCH` + `LIHAT OPSI`)
  void _showViewOptionsSheet(
    BuildContext context,
    List<PhotoAsset> filteredSaved,
  ) {
    final l10n = AppLocalizations.of(context);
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
                    l10n.trEditBatch,
                    style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.0,
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.library_add_check_outlined),
                  title: Text(l10n.trPick),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() {
                      if (_tab == _GalleryTab.device) {
                        _selectingDevice = true;
                      } else {
                        _selectingSaved = true;
                      }
                    });
                  },
                ),
                if (_tab == _GalleryTab.savedEdits &&
                    filteredSaved.length > 1)
                  ListTile(
                    leading: const Icon(Icons.download_done_rounded),
                    title: Text(
                      '${l10n.trSaveAllToGallery} (${filteredSaved.length})',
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
                    l10n.trViewOptions,
                    style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.0,
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
                ListTile(
                  leading: Icon(
                    Icons.grid_view_rounded,
                    color: _activeViewMode == _GalleryViewMode.squareGrid
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    l10n.trSquareGrid,
                    style: TextStyle(
                      color: _activeViewMode == _GalleryViewMode.squareGrid
                          ? scheme.primary
                          : scheme.onSurface,
                    ),
                  ),
                  trailing: _activeViewMode == _GalleryViewMode.squareGrid
                      ? Icon(Icons.check_rounded, color: scheme.primary)
                      : null,
                  onTap: () =>
                      update(() => _setActiveViewMode(_GalleryViewMode.squareGrid)),
                ),
                ListTile(
                  leading: Icon(
                    Icons.dashboard_outlined,
                    color: _activeViewMode == _GalleryViewMode.justifiedGrid
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    l10n.trJustifiedGrid,
                    style: TextStyle(
                      color: _activeViewMode == _GalleryViewMode.justifiedGrid
                          ? scheme.primary
                          : scheme.onSurface,
                    ),
                  ),
                  trailing: _activeViewMode == _GalleryViewMode.justifiedGrid
                      ? Icon(Icons.check_rounded, color: scheme.primary)
                      : null,
                  onTap: () => update(
                    () => _setActiveViewMode(_GalleryViewMode.justifiedGrid),
                  ),
                ),
                ListTile(
                  leading: Icon(
                    Icons.view_list_rounded,
                    color: _activeViewMode == _GalleryViewMode.list
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    l10n.trListView,
                    style: TextStyle(
                      color: _activeViewMode == _GalleryViewMode.list
                          ? scheme.primary
                          : scheme.onSurface,
                    ),
                  ),
                  trailing: _activeViewMode == _GalleryViewMode.list
                      ? Icon(Icons.check_rounded, color: scheme.primary)
                      : null,
                  onTap: () =>
                      update(() => _setActiveViewMode(_GalleryViewMode.list)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.view_agenda_outlined),
                  title: Text(l10n.trGridSegmentation),
                  value: _segmentGrid,
                  onChanged: (v) => update(() => _segmentGrid = v),
                ),
                ListTile(
                  enabled: _segmentGrid,
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: Text(_segmentByText(l10n)),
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
    final l10n = AppLocalizations.of(context);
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
                l10n.trGridSegmentation,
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
                    _SegmentBy.day => l10n.trByDay,
                    _SegmentBy.week => l10n.trByWeek,
                    _SegmentBy.month => l10n.trByMonth,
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

  /// 3-column Album Grid Sheet with real cover thumbnails
  void _showAlbumGridSheet(
    BuildContext context,
    DeviceGalleryState gallery,
  ) {
    final l10n = AppLocalizations.of(context);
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
                      l10n.trChooseSourceAlbum,
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: Text(
                  l10n.trOpenFrom,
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
                      label: l10n.trSystemGallery,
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
                      label: l10n.trAllEdits,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        setState(() {
                          _tab = _GalleryTab.savedEdits;
                          _exitSelection();
                        });
                      },
                    ),
                    _QuickSourceIcon(
                      icon: Icons.grid_view_rounded,
                      label: l10n.trToolCollage,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        context.push('/tools/collage');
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
                  l10n.trAlbums,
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
                              setState(() {
                                _tab = _GalleryTab.device;
                                _exitSelection();
                              });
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
    final filteredDevice = _filterDeviceAssets(deviceGallery.assets);
    final filteredSaved = _filterSavedPhotos(library.photos);

    final activeAlbumLabel = _tab == _GalleryTab.device
        ? ((deviceGallery.selectedAlbum?.entity.isAll ?? true)
            ? l10n.trDevicePhotos
            : deviceGallery.selectedAlbum!.name)
        : l10n.trAllPhotos;

    return Scaffold(
      appBar: _isSelecting
          ? AppBar(
              backgroundColor: _selectionBlue,
              foregroundColor: Colors.white,
              leading: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => setState(_exitSelection),
              ),
              title: Text(
                '$_selectedCount ${l10n.trSelectedCountSuffix}',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: Colors.white),
              ),
              actions: [
                if (_tab == _GalleryTab.savedEdits &&
                    _selectedSavedIds.isNotEmpty)
                  IconButton(
                    tooltip: l10n.trCopyPreset,
                    icon: const Icon(Icons.copy_rounded,
                        size: 20, color: Colors.white),
                    onPressed: () {
                      final first = filteredSaved
                          .where((p) => p.id == _selectedSavedIds.first)
                          .firstOrNull;
                      if (first == null) return;
                      ref
                          .read(photoLibraryProvider.notifier)
                          .copyPresetToClipboard(
                            library.configFor(first.id),
                            label: first.presetLabel,
                          );
                      setState(_exitSelection);
                    },
                  ),
                IconButton(
                  icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                  onPressed: () =>
                      _showViewOptionsSheet(context, filteredSaved),
                ),
              ],
            )
          : AppBar(
              titleSpacing: FremSpacing.pageMargin,
              title: Text(
                l10n.navGallery,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              actions: [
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
                          label: l10n.trTabDevice,
                          selected: _tab == _GalleryTab.device,
                          onTap: () => setState(() {
                            _tab = _GalleryTab.device;
                            _exitSelection();
                          }),
                        ),
                        _CompactModeChip(
                          label: '${l10n.trTabEdits} (${library.photos.length})',
                          selected: _tab == _GalleryTab.savedEdits,
                          onTap: () => setState(() {
                            _tab = _GalleryTab.savedEdits;
                            _exitSelection();
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
      floatingActionButton: (!_isSelecting && _tab == _GalleryTab.savedEdits)
          ? FloatingActionButton.extended(
              backgroundColor: _selectionBlue,
              foregroundColor: Colors.white,
              onPressed: () async {
                final imported = await ref
                    .read(photoLibraryProvider.notifier)
                    .importFromGallery();
                if (imported != null && context.mounted) {
                  context.push('/editor/${imported.id}');
                }
              },
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
              label: Text(l10n.trImport),
            )
          : null,
      body: Column(
        children: [
          // Slim non-intrusive Copied Preset Banner (never navigates to old Batch screen!)
          const CopiedPresetBanner(),

          if (_busyBatch || deviceGallery.isSwitchingAlbum)
            const LinearProgressIndicator(minHeight: 2),

          // Toolbar: Selection Select-All row OR clean Lightroom-style Dropdown + Icons row
          if (_isSelecting)
            _buildSelectionSubHeader(context, filteredDevice, filteredSaved)
          else
            _buildCleanToolbar(context, activeAlbumLabel, deviceGallery, filteredSaved),

          // Custom date range chip only when active
          if (_customDateRange != null && !_isSelecting)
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

          // Main Gallery Content
          Expanded(
            child: _tab == _GalleryTab.device
                ? _buildDeviceBody(context, deviceGallery, filteredDevice)
                : _buildSavedBody(context, l10n, library, filteredSaved),
          ),

          // Bottom Action Bars during Hold-to-Select (matching Reference Images 3 & 4!)
          if (_selectingDevice && _selectedDeviceIds.isNotEmpty)
            _buildDeviceSelectionBottomBar(
              context,
              filteredDevice,
              library.hasCopiedPreset,
            ),
          if (_selectingSaved && _selectedSavedIds.isNotEmpty)
            _buildSavedSelectionBottomBar(
              context,
              filteredSaved,
              library.hasCopiedPreset,
            ),
        ],
      ),
    );
  }

  Widget _buildCleanToolbar(
    BuildContext context,
    String label,
    DeviceGalleryState deviceGallery,
    List<PhotoAsset> filteredSaved,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(FremSpacing.pageMargin, 4, 8, 4),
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
                        label,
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
              color: !_newestFirst ? scheme.primary : scheme.onSurfaceVariant,
            ),
            onPressed: () => setState(() => _newestFirst = !_newestFirst),
          ),
          IconButton(
            tooltip: 'Opsi Tampilan & Pilih',
            icon: const Icon(Icons.more_vert_rounded, size: 21),
            onPressed: () => _showViewOptionsSheet(context, filteredSaved),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionSubHeader(
    BuildContext context,
    List<AssetEntity> filteredDevice,
    List<PhotoAsset> filteredSaved,
  ) {
    final isDevice = _tab == _GalleryTab.device;
    final total = isDevice ? filteredDevice.length : filteredSaved.length;
    final selected =
        isDevice ? _selectedDeviceIds.length : _selectedSavedIds.length;
    final allSelected = total > 0 && selected == total;

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
      child: Row(
        children: [
          Checkbox(
            value: allSelected,
            activeColor: _selectionBlue,
            onChanged: (v) {
              setState(() {
                if (isDevice) {
                  _selectedDeviceIds.clear();
                  if (v == true) {
                    _selectedDeviceIds.addAll(filteredDevice.map((e) => e.id));
                  }
                } else {
                  _selectedSavedIds.clear();
                  if (v == true) {
                    _selectedSavedIds.addAll(filteredSaved.map((p) => p.id));
                  }
                }
              });
            },
          ),
          Expanded(
            child: Text(
              isDevice
                  ? AppLocalizations.of(context).trDevicePhotos
                  : AppLocalizations.of(context).trAllPhotos,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          IconButton(
            tooltip: _newestFirst ? 'Urut: Terbaru' : 'Urut: Terlama',
            icon: const Icon(Icons.sort_rounded, size: 20),
            onPressed: () => setState(() => _newestFirst = !_newestFirst),
          ),
        ],
      ),
    );
  }

  /// Bottom action bar for Device Gallery Hold-to-Select (Reference Image 4 + Paste Preset!)
  Widget _buildDeviceSelectionBottomBar(
    BuildContext context,
    List<AssetEntity> filteredDevice,
    bool hasCopiedPreset,
  ) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _SelectionActionBtn(
              icon: Icons.move_to_inbox_rounded,
              label: l10n.trImport,
              onTap: () => _importSelectedDevicePhotos(filteredDevice),
            ),
            _SelectionActionBtn(
              icon: Icons.tune_rounded,
              label: l10n.trPastePreset,
              highlighted: hasCopiedPreset,
              onTap: () => _importSelectedDevicePhotos(
                filteredDevice,
                applyCopiedPreset: true,
              ),
            ),
            _SelectionActionBtn(
              icon: Icons.grid_view_outlined,
              label: l10n.trToolCollage,
              onTap: () => _openCollageFromDeviceSelection(filteredDevice),
            ),
            _SelectionActionBtn(
              icon: Icons.share_outlined,
              label: l10n.share,
              onTap: () => _shareSelectedDevicePhotos(filteredDevice),
            ),
          ],
        ),
      ),
    );
  }

  /// Bottom action bar for Edited/Studio Hold-to-Select (Reference Image 3!)
  Widget _buildSavedSelectionBottomBar(
    BuildContext context,
    List<PhotoAsset> filteredSaved,
    bool hasCopiedPreset,
  ) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _SelectionActionBtn(
              icon: Icons.share_outlined,
              label: l10n.share,
              onTap: () {
                final targets = filteredSaved
                    .where((p) => _selectedSavedIds.contains(p.id))
                    .toList();
                _batchSavePhotosToGallery(targets, shareAfter: true);
              },
            ),
            _SelectionActionBtn(
              icon: Icons.download_done_rounded,
              label: l10n.trSave,
              onTap: () {
                final targets = filteredSaved
                    .where((p) => _selectedSavedIds.contains(p.id))
                    .toList();
                _batchSavePhotosToGallery(targets);
              },
            ),
            _SelectionActionBtn(
              icon: Icons.grid_view_outlined,
              label: l10n.trToolCollage,
              onTap: () {
                final paths = filteredSaved
                    .where((p) => _selectedSavedIds.contains(p.id))
                    .take(4)
                    .map((p) => p.filePath)
                    .toList();
                setState(_exitSelection);
                if (paths.isNotEmpty) {
                  context.push('/tools/collage', extra: paths);
                }
              },
            ),
            _SelectionActionBtn(
              icon: Icons.tune_rounded,
              label: l10n.trPasteEdits,
              highlighted: hasCopiedPreset,
              onTap: () => _pastePresetToSelectedSavedPhotos(filteredSaved),
            ),
            _SelectionActionBtn(
              icon: Icons.info_outline_rounded,
              label: l10n.trInfo,
              onTap: () => _showSelectedSavedInfo(filteredSaved),
            ),
            _SelectionActionBtn(
              icon: Icons.delete_outline_rounded,
              label: l10n.trDelete,
              danger: true,
              onTap: _confirmDeleteSelectedSavedPhotos,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceBody(
    BuildContext context,
    DeviceGalleryState gallery,
    List<AssetEntity> filtered,
  ) {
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

  Widget _devicePhotoTile(AssetEntity entity) {
    final selIndex = _selectedDeviceIds.indexOf(entity.id);
    final selected = selIndex >= 0;
    return GestureDetector(
      onLongPress: () => _toggleDeviceSelection(entity.id),
      onTap: () {
        if (_selectingDevice) {
          _toggleDeviceSelection(entity.id);
        } else {
          _openDeviceAssetAsStudioCopy(entity);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          DeviceAssetThumb(entity: entity, thumbSize: 240),
          if (selected)
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: _selectionBlue, width: 2.5),
              ),
            ),
          if (_selectingDevice)
            Positioned(
              right: 6,
              bottom: 6,
              child: _NumberSelectionBadge(
                number: selected ? selIndex + 1 : null,
                accentColor: _selectionBlue,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSegmentedDeviceSlivers(
    BuildContext context,
    List<AssetEntity> items,
    bool hasMore,
  ) {
    final groups = _groupBySegment(items, (e) => e.createDateTime);

    return CustomScrollView(
      slivers: [
        for (final g in groups) ...[
          SliverToBoxAdapter(
            child: _SegmentHeader(
              title: g.label,
              count: g.items.length,
              collapsed: _collapsedSegments.contains(g.label),
              selectionMode: _selectingDevice,
              groupCheckState: _selectingDevice
                  ? _groupSelectionState(
                      g.items.map((e) => e.id).toList(),
                      _selectedDeviceIds,
                    )
                  : null,
              onToggleGroupSelect: _selectingDevice
                  ? () {
                      final ids = g.items.map((e) => e.id).toList();
                      final allIn =
                          ids.every((id) => _selectedDeviceIds.contains(id));
                      setState(() {
                        if (allIn) {
                          _selectedDeviceIds.removeWhere(ids.contains);
                          if (_selectedDeviceIds.isEmpty) {
                            _selectingDevice = false;
                          }
                        } else {
                          for (final id in ids) {
                            if (!_selectedDeviceIds.contains(id)) {
                              _selectedDeviceIds.add(id);
                            }
                          }
                        }
                      });
                    }
                  : null,
              onTap: () => setState(() {
                if (!_collapsedSegments.remove(g.label)) {
                  _collapsedSegments.add(g.label);
                }
              }),
            ),
          ),
          if (!_collapsedSegments.contains(g.label))
            if (_deviceViewMode == _GalleryViewMode.list)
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
            else if (_deviceViewMode == _GalleryViewMode.justifiedGrid)
              SliverToBoxAdapter(
                child: FremJustifiedPhotoGrid<AssetEntity>(
                  items: g.items,
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  aspectRatioOf: (e) =>
                      e.width > 0 && e.height > 0 ? e.width / e.height : 1.0,
                  itemBuilder: (ctx, item, _) => _devicePhotoTile(item),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: g.items.length,
                  itemBuilder: (ctx, i) => _devicePhotoTile(g.items[i]),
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
    if (_deviceViewMode == _GalleryViewMode.list) {
      return ListView.separated(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (ctx, i) => _deviceListTile(ctx, items[i]),
      );
    }
    if (_deviceViewMode == _GalleryViewMode.justifiedGrid) {
      return FremJustifiedPhotoGrid<AssetEntity>(
        items: items,
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
        aspectRatioOf: (e) =>
            e.width > 0 && e.height > 0 ? e.width / e.height : 1.0,
        itemBuilder: (ctx, item, _) => _devicePhotoTile(item),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 3,
        crossAxisSpacing: 3,
        childAspectRatio: 1.0,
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
        return _devicePhotoTile(items[i]);
      },
    );
  }

  Widget _deviceListTile(BuildContext context, AssetEntity entity) {
    final scheme = Theme.of(context).colorScheme;
    final selIndex = _selectedDeviceIds.indexOf(entity.id);
    final selected = selIndex >= 0;
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.md),
      onLongPress: () => _toggleDeviceSelection(entity.id),
      onTap: () {
        if (_selectingDevice) {
          _toggleDeviceSelection(entity.id);
        } else {
          _openDeviceAssetAsStudioCopy(entity);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(FremRadius.md),
          border: Border.all(
            color: selected ? _selectionBlue : scheme.outlineVariant,
            width: selected ? 1.6 : 1.0,
          ),
        ),
        child: Row(
          children: [
            if (_selectingDevice) ...[
              _NumberSelectionBadge(
                number: selected ? selIndex + 1 : null,
                accentColor: _selectionBlue,
              ),
              const SizedBox(width: 10),
            ],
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

  /// Studio Edited Photos tab (`Semua foto` / `Hasil Edit` — Reference Images 2 & 3!)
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
                'Belum ada foto di ruang Edit',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Tahan foto di tab Perangkat lalu tekan Impor, atau tekan tombol Impor di bawah. Salinan edit terpisah dari file RAW asli di galeri.',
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

    if (_savedViewMode == _GalleryViewMode.justifiedGrid && !_segmentGrid) {
      return FremJustifiedPhotoGrid<PhotoAsset>(
        items: photos,
        padding: const EdgeInsets.fromLTRB(3, 4, 3, 84),
        aspectRatioOf: (p) =>
            p.width > 0 && p.height > 0 ? p.width / p.height : 0.8,
        itemBuilder: (ctx, item, _) => _savedGridTile(ctx, library, item),
      );
    }

    final groups = _segmentGrid
        ? _groupBySegment(photos, (p) => p.updatedAt)
        : [(label: '', items: photos)];

    return CustomScrollView(
      slivers: [
        for (final g in groups) ...[
          if (g.label.isNotEmpty)
            SliverToBoxAdapter(
              child: _SegmentHeader(
                title: g.label,
                count: g.items.length,
                collapsed: _collapsedSegments.contains(g.label),
                selectionMode: _selectingSaved,
                groupCheckState: _selectingSaved
                    ? _groupSelectionState(
                        g.items.map((p) => p.id).toList(),
                        _selectedSavedIds,
                      )
                    : null,
                onToggleGroupSelect: _selectingSaved
                    ? () {
                        final ids = g.items.map((p) => p.id).toList();
                        final allIn =
                            ids.every((id) => _selectedSavedIds.contains(id));
                        setState(() {
                          if (allIn) {
                            _selectedSavedIds.removeWhere(ids.contains);
                            if (_selectedSavedIds.isEmpty) {
                              _selectingSaved = false;
                            }
                          } else {
                            for (final id in ids) {
                              if (!_selectedSavedIds.contains(id)) {
                                _selectedSavedIds.add(id);
                              }
                            }
                          }
                        });
                      }
                    : null,
                onTap: () => setState(() {
                  if (!_collapsedSegments.remove(g.label)) {
                    _collapsedSegments.add(g.label);
                  }
                }),
              ),
            ),
          if (g.label.isEmpty || !_collapsedSegments.contains(g.label))
            if (_savedViewMode == _GalleryViewMode.list)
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
            else if (_savedViewMode == _GalleryViewMode.justifiedGrid)
              SliverToBoxAdapter(
                child: FremJustifiedPhotoGrid<PhotoAsset>(
                  items: g.items,
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  aspectRatioOf: (p) =>
                      p.width > 0 && p.height > 0 ? p.width / p.height : 0.8,
                  itemBuilder: (ctx, item, _) =>
                      _savedGridTile(ctx, library, item),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: g.items.length,
                  itemBuilder: (ctx, i) =>
                      _savedGridTile(ctx, library, g.items[i]),
                ),
              ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 84)),
      ],
    );
  }

  Widget _savedGridTile(
    BuildContext context,
    PhotoLibraryState library,
    PhotoAsset item,
  ) {
    final selIndex = _selectedSavedIds.indexOf(item.id);
    final selected = selIndex >= 0;
    return GestureDetector(
      onLongPress: () => _toggleSavedSelection(item.id),
      onTap: () {
        if (_selectingSaved) {
          _toggleSavedSelection(item.id);
        } else {
          context.push('/editor/${item.id}');
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          FremPhotoThumb(
            asset: item,
            cacheWidth: 360,
            config: library.configFor(item.id),
          ),
          if (selected)
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: _selectionBlue, width: 2.5),
              ),
            ),
          if (_selectingSaved)
            Positioned(
              top: 6,
              left: 6,
              child: _NumberSelectionBadge(
                number: selected ? selIndex + 1 : null,
                accentColor: _selectionBlue,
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
    final selIndex = _selectedSavedIds.indexOf(item.id);
    final selected = selIndex >= 0;
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.lg),
      onLongPress: () => _toggleSavedSelection(item.id),
      onTap: () {
        if (_selectingSaved) {
          _toggleSavedSelection(item.id);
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
            color: selected ? _selectionBlue : scheme.outlineVariant,
            width: selected ? 1.6 : 1.0,
          ),
        ),
        child: Row(
          children: [
            if (_selectingSaved) ...[
              _NumberSelectionBadge(
                number: selected ? selIndex + 1 : null,
                accentColor: _selectionBlue,
              ),
              const SizedBox(width: 10),
            ],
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
            if (!_selectingSaved) ...[
              IconButton(
                tooltip: 'Salin Preset',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.copy_rounded, size: 17),
                onPressed: () {
                  ref.read(photoLibraryProvider.notifier).copyPresetToClipboard(
                        library.configFor(item.id),
                        label: item.presetLabel,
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

  /// Returns `true` (all selected), `false` (none selected), or `null` (partial `-`).
  bool? _groupSelectionState(List<String> groupIds, List<String> selectedIds) {
    var count = 0;
    for (final id in groupIds) {
      if (selectedIds.contains(id)) count++;
    }
    if (count == 0) return false;
    if (count == groupIds.length) return true;
    return null;
  }
}

class _NumberSelectionBadge extends StatelessWidget {
  const _NumberSelectionBadge({
    required this.number,
    required this.accentColor,
  });

  final int? number;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final selected = number != null;
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? accentColor : Colors.black.withValues(alpha: 0.32),
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? accentColor : Colors.white.withValues(alpha: 0.85),
          width: 1.6,
        ),
      ),
      child: selected
          ? Text(
              '$number',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            )
          : null,
    );
  }
}

class _SelectionActionBtn extends StatelessWidget {
  const _SelectionActionBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = danger
        ? scheme.error
        : (highlighted ? const Color(0xFF3B82F6) : scheme.onSurface);
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.md),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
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
    this.selectionMode = false,
    this.groupCheckState,
    this.onToggleGroupSelect,
  });

  final String title;
  final int count;
  final bool collapsed;
  final VoidCallback onTap;
  final bool selectionMode;
  final bool? groupCheckState;
  final VoidCallback? onToggleGroupSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(selectionMode ? 4 : 14, 10, 12, 6),
        child: Row(
          children: [
            if (selectionMode)
              Checkbox(
                tristate: true,
                value: groupCheckState,
                activeColor: const Color(0xFF1D6FE2),
                onChanged: (_) => onToggleGroupSelect?.call(),
              ),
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
            Text(label, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}
