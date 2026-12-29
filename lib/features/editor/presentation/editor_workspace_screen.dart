import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/edit_history_controller.dart';
import '../../../core/engine/frem_engine_bridge.dart';
import '../../../core/engine/gpu_shader_renderer.dart';
import '../../../core/engine/histogram_analyzer.dart';
import '../../../core/engine/photo_proxy_loader.dart';
import '../../../core/engine/subject_mask_engine.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frame_sticker_overlay.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import '../background_removal/presentation/background_removal_panel.dart';
import '../color_hsl/presentation/color_hsl_panel.dart';
import '../crop/presentation/crop_overlay.dart';
import '../crop/presentation/crop_panel.dart';
import '../detail/presentation/detail_panel.dart';
import '../effects/presentation/effects_panel.dart';
import '../frame_sticker/presentation/frame_sticker_panel.dart';
import '../lens_raw/presentation/lens_raw_panel.dart';
import '../light_curve/presentation/light_curve_panel.dart';
import '../masking/presentation/masking_panel.dart';
import '../presets/presentation/presets_panel.dart';
import '../retouch/presentation/retouch_panel.dart';
import '../widgets/live_histogram_overlay.dart';

enum EditorToolTab {
  light,
  color,
  effects,
  detail,
  crop,
  retouch,
  frameSticker,
  masking,
  lens,
  presets,
}

enum _EditorMoreAction {
  saveCopy,
  viewOptions,
  createPreset,
  copySettings,
  pasteSettings,
  resetEdits,
}

/// Optional sibling photo list passed via GoRouter `extra` so opening a photo
/// from the Device Gallery allows swiping left/right across the whole album.
class EditorSwipePayload {
  const EditorSwipePayload({
    this.deviceEntities = const <AssetEntity>[],
    this.initialDeviceIndex = 0,
  });

  final List<AssetEntity> deviceEntities;
  final int initialDeviceIndex;
}

class _EditorPhotoSlot {
  _EditorPhotoSlot({this.studioPhotoId, this.deviceEntity});

  String? studioPhotoId;
  final AssetEntity? deviceEntity;
  PhotoAsset? resolvedTransientPhoto;
}

/// Focused Edge-to-Edge Studio Editor with 60:40 preview-to-controls proportion,
/// top-right ⋮ overflow menu (copy/paste preset, create preset, save copy),
/// horizontal photo swipe, Pro Effects & Detail, and interactive Frame & Cute Stickers.
class EditorWorkspaceScreen extends ConsumerStatefulWidget {
  const EditorWorkspaceScreen({
    required this.photoId,
    this.initialTab,
    this.autoLight = false,
    this.swipePayload,
    super.key,
  });

  final String photoId;
  final String? initialTab;
  final bool autoLight;
  final EditorSwipePayload? swipePayload;

  @override
  ConsumerState<EditorWorkspaceScreen> createState() =>
      _EditorWorkspaceScreenState();
}

class _EditorWorkspaceScreenState extends ConsumerState<EditorWorkspaceScreen> {
  late EditorToolTab _activeTab;
  late List<_EditorPhotoSlot> _slots;
  late int _currentIndex;
  late final PageController _pageController;

  bool _showBackgroundRemoval = false;
  bool _showHistogram = true;
  bool _draggingHorizon = false;
  bool _draggingSticker = false;
  String? _selectedStickerId;
  late EditorGridMode _gridMode;
  bool _brushModeActive = false;
  bool _brushRestoreMode = true;
  double _brushSize = 0.07;

  int _loadGeneration = 0;
  bool _loadingPhoto = false;
  String? _loadedConfigJson;

  DecodedPhotoProxy? _proxy;
  Uint8List? _baseSubjectMatte;
  ui.Image? _subjectMaskImage;
  int _lastRenderedStrokeCount = -1;

  EditConfig? _lastHistConfig;
  EditConfig? _cropDragStart;
  EditConfig? _stickerDragStart;
  HistogramData _cachedHistogram = HistogramData.empty;

  @override
  void initState() {
    super.initState();
    _gridMode = ref.read(appPreferencesProvider).defaultGridMode;
    _activeTab = switch (widget.initialTab) {
      'light' => EditorToolTab.light,
      'color' => EditorToolTab.color,
      'effects' => EditorToolTab.effects,
      'detail' => EditorToolTab.detail,
      'crop' => EditorToolTab.crop,
      'retouch' => EditorToolTab.retouch,
      'frame' || 'frameSticker' => EditorToolTab.frameSticker,
      'masking' => EditorToolTab.masking,
      'lens' => EditorToolTab.lens,
      _ => EditorToolTab.presets,
    };

    _buildSessionSlots();
    _pageController = PageController(initialPage: _currentIndex);

    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _loadSlotAt(_currentIndex, applyInitialAutoLight: widget.autoLight),
    );
  }

  void _buildSessionSlots() {
    final payload = widget.swipePayload;
    if (payload != null && payload.deviceEntities.isNotEmpty) {
      final initIdx = payload.initialDeviceIndex.clamp(
        0,
        payload.deviceEntities.length - 1,
      );
      _slots = [
        for (var i = 0; i < payload.deviceEntities.length; i++)
          _EditorPhotoSlot(
            studioPhotoId: i == initIdx ? widget.photoId : null,
            deviceEntity: payload.deviceEntities[i],
          ),
      ];
      _currentIndex = initIdx;
      return;
    }

    final studioPhotos = ref.read(photoLibraryProvider).photos;
    if (studioPhotos.isEmpty) {
      _slots = [_EditorPhotoSlot(studioPhotoId: widget.photoId)];
      _currentIndex = 0;
      return;
    }

    _slots = [
      for (final p in studioPhotos) _EditorPhotoSlot(studioPhotoId: p.id),
    ];
    final idx = _slots.indexWhere((s) => s.studioPhotoId == widget.photoId);
    if (idx >= 0) {
      _currentIndex = idx;
    } else {
      _slots.insert(0, _EditorPhotoSlot(studioPhotoId: widget.photoId));
      _currentIndex = 0;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _subjectMaskImage?.dispose();
    super.dispose();
  }

  _EditorPhotoSlot get _currentSlot =>
      _slots[_currentIndex.clamp(0, _slots.length - 1)];

  PhotoAsset? _resolveSlotPhoto(
    _EditorPhotoSlot slot,
    PhotoLibraryState library,
  ) {
    if (slot.studioPhotoId != null) {
      return library.photoById(slot.studioPhotoId!) ??
          slot.resolvedTransientPhoto;
    }
    return slot.resolvedTransientPhoto;
  }

  bool _isCurrentConfigModified() {
    final current = ref.read(editHistoryProvider).current;
    final currentJson = jsonEncode(current.toJson());
    return _loadedConfigJson != null && currentJson != _loadedConfigJson;
  }

  Future<void> _loadSlotAt(
    int index, {
    bool applyInitialAutoLight = false,
  }) async {
    if (index < 0 || index >= _slots.length) return;
    final gen = ++_loadGeneration;
    final slot = _slots[index];

    final oldMask = _subjectMaskImage;
    setState(() {
      _loadingPhoto = true;
      _proxy = null;
      _baseSubjectMatte = null;
      _subjectMaskImage = null;
      _lastRenderedStrokeCount = -1;
      _lastHistConfig = null;
      _cachedHistogram = HistogramData.empty;
      _showBackgroundRemoval = false;
      _brushModeActive = false;
      _selectedStickerId = null;
      _draggingSticker = false;
    });
    oldMask?.dispose();

    final library = ref.read(photoLibraryProvider);
    PhotoAsset? photo = _resolveSlotPhoto(slot, library);
    EditConfig initialConfig;

    if (slot.studioPhotoId != null && photo != null) {
      initialConfig = library.configFor(photo.id);
    } else if (slot.deviceEntity != null) {
      photo = await ref
          .read(deviceGalleryProvider.notifier)
          .resolveToPhotoAsset(slot.deviceEntity!);
      if (!mounted || gen != _loadGeneration) return;
      slot.resolvedTransientPhoto = photo;
      initialConfig = const EditConfig(
        preset: PresetAdjustment(presetId: 'natural', intensity: 1.0),
      );
    } else {
      if (mounted && gen == _loadGeneration) {
        setState(() => _loadingPhoto = false);
      }
      return;
    }

    if (photo == null || !mounted || gen != _loadGeneration) {
      if (mounted && gen == _loadGeneration) {
        setState(() => _loadingPhoto = false);
      }
      return;
    }

    _loadedConfigJson = jsonEncode(initialConfig.toJson());
    ref.read(editHistoryProvider.notifier).loadSession(photo.id, initialConfig);

    try {
      final proxy = await ref.read(photoProxyLoaderProvider).load(photo);
      if (!mounted || gen != _loadGeneration) return;
      final baseMatte = SubjectMaskEngine.computeBaseMatte(proxy.maskProxyRgba);
      setState(() {
        _proxy = proxy;
        _baseSubjectMatte = baseMatte;
        _lastHistConfig = null;
        _loadingPhoto = false;
      });
      await _rebuildMaskTexture(
        initialConfig.backgroundRemoval.brushStrokes,
        generation: gen,
      );
      if (applyInitialAutoLight && mounted && gen == _loadGeneration) {
        _runAutoLight();
      }
    } catch (_) {
      if (mounted && gen == _loadGeneration) {
        setState(() => _loadingPhoto = false);
      }
    }
  }

  Future<void> _rebuildMaskTexture(
    List<MaskBrushStroke> strokes, {
    int? generation,
  }) async {
    final base = _baseSubjectMatte;
    if (base == null) return;
    final gen = generation ?? _loadGeneration;
    _lastRenderedStrokeCount = strokes.length;
    final composed = SubjectMaskEngine.applyBrushStrokes(base, strokes);
    final nextImage = await SubjectMaskEngine.matteToUiImage(composed);
    if (!mounted || gen != _loadGeneration) {
      nextImage.dispose();
      return;
    }
    final old = _subjectMaskImage;
    setState(() => _subjectMaskImage = nextImage);
    old?.dispose();
  }

  void _handleBrushStroke(Offset normalizedPos) {
    final history = ref.read(editHistoryProvider);
    final ctrl = ref.read(editHistoryProvider.notifier);
    final bg = history.current.backgroundRemoval;
    final nextMode = bg.mode == BackgroundReplacementMode.none
        ? BackgroundReplacementMode.transparent
        : bg.mode;
    final stroke = MaskBrushStroke(
      x: normalizedPos.dx,
      y: normalizedPos.dy,
      radius: _brushSize,
      restore: _brushRestoreMode,
    );
    final nextStrokes = [...bg.brushStrokes, stroke];
    ctrl.preview(
      history.current.copyWith(
        backgroundRemoval: bg.copyWith(
          mode: nextMode,
          brushStrokes: nextStrokes,
        ),
      ),
    );
    _rebuildMaskTexture(nextStrokes);
  }

  void _syncToLibrary({bool onlyIfModified = false}) {
    final slot = _currentSlot;
    final prefs = ref.read(appPreferencesProvider);
    final history = ref.read(editHistoryProvider);
    final modified = _isCurrentConfigModified();

    if (slot.studioPhotoId != null) {
      if (onlyIfModified && !modified) return;
      ref.read(photoLibraryProvider.notifier).savePhotoConfig(
            slot.studioPhotoId!,
            history.current,
            persist: prefs.autoSaveEditHistory,
          );
      _loadedConfigJson = jsonEncode(history.current.toJson());
      return;
    }

    if (modified && slot.resolvedTransientPhoto != null) {
      final transient = slot.resolvedTransientPhoto!;
      final cfgSnapshot = history.current;
      ref
          .read(photoLibraryProvider.notifier)
          .importDevicePhotoAsStudioCopy(transient, initialConfig: cfgSnapshot)
          .then((studioCopy) {
        slot.studioPhotoId = studioCopy.id;
      });
      _loadedConfigJson = jsonEncode(cfgSnapshot.toJson());
    }
  }

  Future<PhotoAsset?> _ensureActivePhotoInStudio() async {
    final slot = _currentSlot;
    final library = ref.read(photoLibraryProvider);
    final history = ref.read(editHistoryProvider);
    final prefs = ref.read(appPreferencesProvider);

    if (slot.studioPhotoId != null) {
      ref.read(photoLibraryProvider.notifier).savePhotoConfig(
            slot.studioPhotoId!,
            history.current,
            persist: prefs.autoSaveEditHistory,
          );
      _loadedConfigJson = jsonEncode(history.current.toJson());
      return ref.read(photoLibraryProvider).photoById(slot.studioPhotoId!);
    }

    PhotoAsset? source = slot.resolvedTransientPhoto;
    if (source == null && slot.deviceEntity != null) {
      source = await ref
          .read(deviceGalleryProvider.notifier)
          .resolveToPhotoAsset(slot.deviceEntity!);
      slot.resolvedTransientPhoto = source;
    }
    if (source == null) return library.photoById(widget.photoId);

    final studioCopy = await ref
        .read(photoLibraryProvider.notifier)
        .importDevicePhotoAsStudioCopy(
          source,
          initialConfig: history.current,
        );
    slot.studioPhotoId = studioCopy.id;
    _loadedConfigJson = jsonEncode(history.current.toJson());
    return studioCopy;
  }

  void _onPageChanged(int nextIndex) {
    if (nextIndex == _currentIndex ||
        nextIndex < 0 ||
        nextIndex >= _slots.length) {
      return;
    }
    _syncToLibrary(onlyIfModified: true);
    setState(() => _currentIndex = nextIndex);
    _loadSlotAt(nextIndex);
  }

  void _animateToPage(int target) {
    if (target < 0 || target >= _slots.length || target == _currentIndex) {
      return;
    }
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  void _runAutoLight() {
    final config = ref.read(editHistoryProvider).current;
    final proxyBytes = _proxy?.histogramRgba;
    if (proxyBytes == null) return;
    final autoLight = HistogramAnalyzer.computeAutoLight(
      proxyBytes,
      config.light,
    );
    ref
        .read(editHistoryProvider.notifier)
        .update(config.copyWith(light: autoLight));
  }

  void _runAutoHorizon() {
    final config = ref.read(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final proxyBytes = _proxy?.histogramRgba;
    if (proxyBytes == null || config.lens.horizonDegrees.abs() > 0.1) {
      ctrl.update(
        config.copyWith(lens: config.lens.copyWith(horizonDegrees: 0.0)),
      );
      return;
    }
    final deg = HistogramAnalyzer.computeAutoHorizonDegrees(proxyBytes);
    ctrl.update(
      config.copyWith(lens: config.lens.copyWith(horizonDegrees: deg)),
    );
  }

  Future<void> _handleMoreMenuAction(
    _EditorMoreAction action,
    PhotoAsset? photo,
  ) async {
    final l10n = AppLocalizations.of(context);
    final library = ref.read(photoLibraryProvider);
    final libCtrl = ref.read(photoLibraryProvider.notifier);
    final history = ref.read(editHistoryProvider);
    final historyCtrl = ref.read(editHistoryProvider.notifier);

    switch (action) {
      case _EditorMoreAction.saveCopy:
        final ready = await _ensureActivePhotoInStudio();
        if (ready == null || !mounted) return;
        context.push('/export/${ready.id}');

      case _EditorMoreAction.viewOptions:
        await _showViewOptionsSheet();

      case _EditorMoreAction.createPreset:
        final savedName = await showDialog<String>(
          context: context,
          builder: (_) => _QuickSavePresetDialog(
            title: l10n.trSaveCustomPreset,
            cancelLabel: l10n.trCancel,
            saveLabel: l10n.trSave,
          ),
        );
        if (savedName == null || savedName.trim().isEmpty || !mounted) return;
        final created = libCtrl.saveCustomPreset(
          savedName.trim(),
          history.current,
        );
        if (created.customConfig != null) {
          libCtrl.recordPresetUsage(
            presetId: created.id,
            name: created.name,
            shaderIndex: created.shaderIndex,
            config: created.customConfig!,
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Preset "${created.name}" tersimpan.')),
          );
        }

      case _EditorMoreAction.copySettings:
        final activePresetName = library.allPresets
                .where((p) => p.id == history.current.preset.presetId)
                .map((p) => p.name)
                .firstOrNull ??
            (photo?.presetLabel ?? 'Edit Aktif');
        libCtrl.copyPresetToClipboard(history.current, label: activePresetName);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 72),
              content: Text('${l10n.trPresetCopiedPrefix} $activePresetName'),
              duration: const Duration(seconds: 2),
            ),
          );
        }

      case _EditorMoreAction.pasteSettings:
        final copied = library.copiedPresetConfig;
        if (copied == null) return;
        final merged = copied.copyWith(
          crop: history.current.crop,
          showOriginal: false,
        );
        historyCtrl.update(merged);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 72),
              content: Text(
                '${l10n.trPastePreset}: ${library.copiedPresetName ?? ''}',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }

      case _EditorMoreAction.resetEdits:
        setState(() => _selectedStickerId = null);
        historyCtrl.update(
          const EditConfig(
            preset: PresetAdjustment(presetId: 'natural', intensity: 1.0),
          ),
        );
    }
  }

  Future<void> _showViewOptionsSheet() async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.trShowOptions,
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.show_chart_rounded, size: 20),
                  title: const Text('Live Histogram'),
                  value: _showHistogram,
                  onChanged: (v) {
                    setState(() => _showHistogram = v);
                    setSheet(() {});
                  },
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.grid_on_rounded, size: 20),
                  title: Text(l10n.trDefaultGrid),
                  trailing: SegmentedButton<EditorGridMode>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                    ),
                    segments: [
                      ButtonSegment(
                        value: EditorGridMode.off,
                        label: Text(l10n.trGridOff),
                      ),
                      const ButtonSegment(
                        value: EditorGridMode.ruleOfThirds,
                        label: Text('3×3'),
                      ),
                      const ButtonSegment(
                        value: EditorGridMode.goldenRatio,
                        label: Text('Φ'),
                      ),
                    ],
                    selected: {
                      _gridMode == EditorGridMode.diagonal
                          ? EditorGridMode.ruleOfThirds
                          : _gridMode,
                    },
                    onSelectionChanged: (s) {
                      setState(() => _gridMode = s.first);
                      setSheet(() {});
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final history = ref.watch(editHistoryProvider);
    final historyCtrl = ref.read(editHistoryProvider.notifier);
    final library = ref.watch(photoLibraryProvider);
    final currentSlot = _currentSlot;
    final photo = _resolveSlotPhoto(currentSlot, library);

    if (photo == null && !_loadingPhoto && currentSlot.deviceEntity == null) {
      return Scaffold(
        appBar: AppBar(title: const FremLogo(height: 18)),
        body: Center(
          child: FilledButton(
            onPressed: () => context.go('/home'),
            child: Text(l10n.trBackHome),
          ),
        ),
      );
    }

    final strokes = history.current.backgroundRemoval.brushStrokes;
    if (_baseSubjectMatte != null && strokes.length != _lastRenderedStrokeCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _rebuildMaskTexture(strokes);
      });
    }

    if (_proxy != null && _showHistogram && _lastHistConfig != history.current) {
      _cachedHistogram = HistogramAnalyzer.computeFromRgbaProxy(
        _proxy!.histogramRgba,
        history.current,
      );
      _lastHistConfig = history.current;
    }

    final brushPaintingActive = _activeTab == EditorToolTab.masking &&
        _showBackgroundRemoval &&
        _brushModeActive;
    final canSwipePhotos = _slots.length > 1 &&
        _activeTab != EditorToolTab.crop &&
        !brushPaintingActive &&
        !_draggingHorizon &&
        !_draggingSticker;

    return PopScope(
      onPopInvokedWithResult: (_, _) => _syncToLibrary(onlyIfModified: true),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_back_rounded, size: 21),
            onPressed: () {
              _syncToLibrary(onlyIfModified: true);
              context.pop();
            },
          ),
          titleSpacing: 0,
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FremLogo(height: 17),
              if (photo?.isRaw == true) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(FremRadius.sm),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Text(
                    'DNG',
                    style: FremTypography.mono(
                      fontSize: 10,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Undo',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.undo_rounded, size: 20),
              onPressed: history.canUndo ? historyCtrl.undo : null,
            ),
            IconButton(
              tooltip: 'Redo',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.redo_rounded, size: 20),
              onPressed: history.canRedo ? historyCtrl.redo : null,
            ),
            IconButton(
              tooltip: l10n.trShare,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.share_outlined, size: 19),
              onPressed: () async {
                final ready = await _ensureActivePhotoInStudio();
                if (ready == null || !context.mounted) return;
                FremShareService.showPhotoShareSheet(
                  context: context,
                  photo: ready,
                  config: ref.read(editHistoryProvider).current,
                );
              },
            ),
            IconButton(
              tooltip: l10n.exportAction,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.file_download_outlined, size: 21),
              onPressed: () async {
                final ready = await _ensureActivePhotoInStudio();
                if (ready == null || !context.mounted) return;
                context.push('/export/${ready.id}');
              },
            ),
            // Top-right 3-dot overflow menu (matches reference navigation layout)
            PopupMenuButton<_EditorMoreAction>(
              tooltip: 'Menu',
              icon: const Icon(Icons.more_vert_rounded, size: 21),
              offset: const Offset(0, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FremRadius.lg),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              onSelected: (action) => _handleMoreMenuAction(action, photo),
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: _EditorMoreAction.saveCopy,
                  child: _MenuRow(
                    icon: Icons.file_download_outlined,
                    label: l10n.trSaveCopyToDevice,
                  ),
                ),
                PopupMenuItem(
                  value: _EditorMoreAction.viewOptions,
                  child: _MenuRow(
                    icon: Icons.visibility_outlined,
                    label: l10n.trShowOptions,
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: _EditorMoreAction.createPreset,
                  child: _MenuRow(
                    icon: Icons.auto_awesome_outlined,
                    label: l10n.trCreatePreset,
                  ),
                ),
                PopupMenuItem(
                  value: _EditorMoreAction.copySettings,
                  child: _MenuRow(
                    icon: Icons.copy_all_rounded,
                    label: l10n.trCopySettings,
                  ),
                ),
                PopupMenuItem(
                  value: _EditorMoreAction.pasteSettings,
                  enabled: library.hasCopiedPreset,
                  child: _MenuRow(
                    icon: Icons.content_paste_go_rounded,
                    label: library.hasCopiedPreset
                        ? '${l10n.trPasteSettings} (${library.copiedPresetName})'
                        : l10n.trPasteSettings,
                    enabled: library.hasCopiedPreset,
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: _EditorMoreAction.resetEdits,
                  child: _MenuRow(
                    icon: Icons.restart_alt_rounded,
                    label: l10n.trResetAllEdits,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 2),
          ],
        ),
        body: Column(
          children: [
            // Top 60%: Spacious Edge-to-Edge Photo Preview Canvas
            Expanded(
              flex: 60,
              child: Container(
                color: scheme.surfaceContainerLowest,
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PageView.builder(
                      controller: _pageController,
                      physics: canSwipePhotos
                          ? const BouncingScrollPhysics()
                          : const NeverScrollableScrollPhysics(),
                      itemCount: _slots.length,
                      onPageChanged: _onPageChanged,
                      itemBuilder: (context, index) {
                        final slot = _slots[index];
                        final isActive = index == _currentIndex;

                        if (isActive && _proxy?.previewImage != null) {
                          Widget? canvasOverlay;
                          if (_activeTab == EditorToolTab.crop) {
                            canvasOverlay = CropOverlay(
                              crop: history.current.crop,
                              imageAspect: (() {
                                final img = _proxy!.previewImage;
                                final odd =
                                    (history.current.crop.quarterTurns % 2) ==
                                        1;
                                final w = odd ? img.height : img.width;
                                final h = odd ? img.width : img.height;
                                return w / (h > 0 ? h : 1);
                              })(),
                              onDragStart: () =>
                                  _cropDragStart = history.current,
                              onDragEnd: () {
                                if (_cropDragStart != null) {
                                  historyCtrl
                                      .pushUndoSnapshot(_cropDragStart!);
                                  _cropDragStart = null;
                                }
                              },
                              onChanged: (nextCrop) => historyCtrl.preview(
                                history.current.copyWith(crop: nextCrop),
                              ),
                            );
                          } else if (!history.current.showOriginal &&
                              history.current.frameSticker.isActive) {
                            canvasOverlay = FrameStickerOverlay(
                              adjustment: history.current.frameSticker,
                              interactive:
                                  _activeTab == EditorToolTab.frameSticker,
                              selectedStickerId: _selectedStickerId,
                              onSelectSticker: (id) =>
                                  setState(() => _selectedStickerId = id),
                              onDragStart: () {
                                _stickerDragStart = history.current;
                                setState(() => _draggingSticker = true);
                              },
                              onDragEnd: () {
                                if (_stickerDragStart != null) {
                                  historyCtrl
                                      .pushUndoSnapshot(_stickerDragStart!);
                                  _stickerDragStart = null;
                                }
                                setState(() => _draggingSticker = false);
                              },
                              onUpdateSticker: (updated) {
                                final fs = history.current.frameSticker;
                                final list = fs.stickers
                                    .map((s) => s.id == updated.id ? updated : s)
                                    .toList();
                                historyCtrl.preview(
                                  history.current.copyWith(
                                    frameSticker: fs.copyWith(stickers: list),
                                  ),
                                );
                              },
                              onDeleteSticker: (id) {
                                final fs = history.current.frameSticker;
                                final list = fs.stickers
                                    .where((s) => s.id != id)
                                    .toList();
                                if (_selectedStickerId == id) {
                                  setState(() => _selectedStickerId = null);
                                }
                                historyCtrl.update(
                                  history.current.copyWith(
                                    frameSticker: fs.copyWith(stickers: list),
                                  ),
                                );
                              },
                            );
                          }

                          return FremGpuPhotoView(
                            image: _proxy!.previewImage,
                            subjectMaskImage: _subjectMaskImage,
                            config: history.current,
                            borderRadius: FremRadius.md,
                            applyCrop: _activeTab != EditorToolTab.crop,
                            gridMode: _gridMode,
                            showHorizonGrid: _draggingHorizon,
                            brushActive: brushPaintingActive,
                            brushSizeNormalized: _brushSize,
                            onBrushStroke: _handleBrushStroke,
                            overlay: canvasOverlay,
                          );
                        }

                        return _SwipePlaceholderPhoto(
                          slot: slot,
                          library: library,
                          isLoadingActive: isActive && _loadingPhoto,
                        );
                      },
                    ),

                    if (brushPaintingActive)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C0E16)
                                .withValues(alpha: 0.82),
                            borderRadius:
                                BorderRadius.circular(FremRadius.full),
                            border: Border.all(color: scheme.primary),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _brushRestoreMode
                                    ? Icons.brush_rounded
                                    : Icons.cleaning_services_outlined,
                                size: 13,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _brushRestoreMode
                                    ? 'Usap foto untuk memulihkan subjek'
                                    : 'Usap foto untuk menghapus latar',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),

                    if (_showHistogram && photo != null)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: LiveHistogramOverlay(
                          histogram: _cachedHistogram,
                          iso: photo.iso,
                          aperture: photo.aperture,
                        ),
                      ),

                    // Bottom-left: Composition Grid toggle
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: GestureDetector(
                        onTap: () {
                          final values = EditorGridMode.values;
                          setState(() {
                            _gridMode =
                                values[(_gridMode.index + 1) % values.length];
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C0E16)
                                .withValues(alpha: 0.78),
                            borderRadius:
                                BorderRadius.circular(FremRadius.full),
                            border: Border.all(
                              color: _gridMode == EditorGridMode.off
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : scheme.primary,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _gridMode == EditorGridMode.off
                                    ? Icons.grid_off_rounded
                                    : Icons.grid_on_rounded,
                                size: 13,
                                color: _gridMode == EditorGridMode.off
                                    ? Colors.white70
                                    : scheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                switch (_gridMode) {
                                  EditorGridMode.off => 'Grid',
                                  EditorGridMode.ruleOfThirds => '3×3',
                                  EditorGridMode.goldenRatio => 'Golden',
                                  EditorGridMode.diagonal => 'Diag',
                                },
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      fontSize: 10.5,
                                      color: Colors.white,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Bottom-center: Swipe photo switcher pill (visible when > 1 photo)
                    if (canSwipePhotos)
                      Positioned(
                        bottom: 8,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0C0E16)
                                  .withValues(alpha: 0.78),
                              borderRadius:
                                  BorderRadius.circular(FremRadius.full),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  borderRadius:
                                      BorderRadius.circular(FremRadius.full),
                                  onTap: _currentIndex > 0
                                      ? () => _animateToPage(_currentIndex - 1)
                                      : null,
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.chevron_left_rounded,
                                      size: 16,
                                      color: _currentIndex > 0
                                          ? Colors.white
                                          : Colors.white30,
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    '${_currentIndex + 1} / ${_slots.length}',
                                    style: FremTypography.mono(
                                      fontSize: 10.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  borderRadius:
                                      BorderRadius.circular(FremRadius.full),
                                  onTap: _currentIndex < _slots.length - 1
                                      ? () => _animateToPage(_currentIndex + 1)
                                      : null,
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.chevron_right_rounded,
                                      size: 16,
                                      color: _currentIndex < _slots.length - 1
                                          ? Colors.white
                                          : Colors.white30,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Bottom-right: Before / After toggle
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () => historyCtrl.preview(
                          history.current.copyWith(
                            showOriginal: !history.current.showOriginal,
                          ),
                        ),
                        onLongPressStart: (_) => historyCtrl.preview(
                          history.current.copyWith(showOriginal: true),
                        ),
                        onLongPressEnd: (_) => historyCtrl.preview(
                          history.current.copyWith(showOriginal: false),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C0E16)
                                .withValues(alpha: 0.80),
                            borderRadius:
                                BorderRadius.circular(FremRadius.full),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.compare_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                history.current.showOriginal
                                    ? l10n.beforeLabel
                                    : l10n.afterLabel,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom 40%: Elevated, Spacious Precision Control Deck (60:40 split)
            Expanded(
              flex: 40,
              child: Container(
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
                    children: [
                      // Active panel sits comfortably elevated inside the 40% deck
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(
                            FremSpacing.pageMargin,
                            12,
                            FremSpacing.pageMargin,
                            8,
                          ),
                          child: photo != null
                              ? _buildActivePanel(photo)
                              : const SizedBox(
                                  height: 110,
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      // Docked horizontal tool selector strip
                      Container(
                        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          border: Border(
                            top: BorderSide(
                              color: scheme.outlineVariant.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _ToolTabButton(
                                icon: Icons.wb_sunny_outlined,
                                label: l10n.tabLight,
                                selected: _activeTab == EditorToolTab.light,
                                onTap: () => _selectTab(EditorToolTab.light),
                              ),
                              _ToolTabButton(
                                icon: Icons.palette_outlined,
                                label: l10n.tabColor,
                                selected: _activeTab == EditorToolTab.color,
                                onTap: () => _selectTab(EditorToolTab.color),
                              ),
                              _ToolTabButton(
                                icon: Icons.blur_on_rounded,
                                label: l10n.trTabEffects,
                                selected: _activeTab == EditorToolTab.effects,
                                onTap: () => _selectTab(EditorToolTab.effects),
                              ),
                              _ToolTabButton(
                                icon: Icons.details_rounded,
                                label: l10n.trTabDetail,
                                selected: _activeTab == EditorToolTab.detail,
                                onTap: () => _selectTab(EditorToolTab.detail),
                              ),
                              _ToolTabButton(
                                icon: Icons.crop_rounded,
                                label: l10n.trTabCrop,
                                selected: _activeTab == EditorToolTab.crop,
                                onTap: () => _selectTab(EditorToolTab.crop),
                              ),
                              _ToolTabButton(
                                icon: Icons.face_retouching_natural_outlined,
                                label: l10n.trTabRetouch,
                                selected: _activeTab == EditorToolTab.retouch,
                                onTap: () => _selectTab(EditorToolTab.retouch),
                              ),
                              _ToolTabButton(
                                icon: Icons.emoji_emotions_outlined,
                                label: l10n.trTabFrame,
                                selected:
                                    _activeTab == EditorToolTab.frameSticker,
                                onTap: () =>
                                    _selectTab(EditorToolTab.frameSticker),
                              ),
                              _ToolTabButton(
                                icon: Icons.layers_outlined,
                                label: l10n.tabMasking,
                                selected: _activeTab == EditorToolTab.masking,
                                onTap: () => _selectTab(EditorToolTab.masking),
                              ),
                              _ToolTabButton(
                                icon: Icons.camera_outlined,
                                label: l10n.tabLens,
                                selected: _activeTab == EditorToolTab.lens,
                                onTap: () => _selectTab(EditorToolTab.lens),
                              ),
                              _ToolTabButton(
                                icon: Icons.style_outlined,
                                label: l10n.tabPreset,
                                selected: _activeTab == EditorToolTab.presets,
                                onTap: () => _selectTab(EditorToolTab.presets),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _selectTab(EditorToolTab tab) {
    setState(() {
      _showBackgroundRemoval = false;
      _brushModeActive = false;
      if (tab != EditorToolTab.frameSticker) {
        _selectedStickerId = null;
        _draggingSticker = false;
      }
      _activeTab = tab;
    });
  }

  Widget _buildActivePanel(PhotoAsset photo) {
    if (_activeTab == EditorToolTab.masking && _showBackgroundRemoval) {
      return BackgroundRemovalPanel(
        brushModeActive: _brushModeActive,
        brushRestoreMode: _brushRestoreMode,
        brushSize: _brushSize,
        onToggleBrushMode: (active) =>
            setState(() => _brushModeActive = active),
        onToggleRestoreErase: (restore) =>
            setState(() => _brushRestoreMode = restore),
        onBrushSizeChanged: (s) => setState(() => _brushSize = s),
        onClose: () => setState(() {
          _showBackgroundRemoval = false;
          _brushModeActive = false;
        }),
      );
    }

    return switch (_activeTab) {
      EditorToolTab.light => LightCurvePanel(onAutoLight: _runAutoLight),
      EditorToolTab.color => const ColorHslPanel(),
      EditorToolTab.effects => const EffectsPanel(),
      EditorToolTab.detail => const DetailPanel(),
      EditorToolTab.crop => CropPanel(
          photo: photo,
          imageWidth: _proxy?.previewImage.width ?? photo.width,
          imageHeight: _proxy?.previewImage.height ?? photo.height,
        ),
      EditorToolTab.retouch => const RetouchPanel(),
      EditorToolTab.frameSticker => FrameStickerPanel(
          selectedStickerId: _selectedStickerId,
          onSelectSticker: (id) => setState(() => _selectedStickerId = id),
        ),
      EditorToolTab.masking => MaskingPanel(
          onOpenBackgroundRemoval: () => setState(() {
            _showBackgroundRemoval = true;
            final current = ref.read(editHistoryProvider).current;
            if (current.backgroundRemoval.mode ==
                BackgroundReplacementMode.none) {
              ref.read(editHistoryProvider.notifier).update(
                    current.copyWith(
                      backgroundRemoval: current.backgroundRemoval.copyWith(
                        mode: BackgroundReplacementMode.transparent,
                      ),
                    ),
                  );
            }
          }),
        ),
      EditorToolTab.lens => LensRawPanel(
          lensModel: photo.lensModel,
          onAutoHorizon: _runAutoHorizon,
          onHorizonDragChanged: (dragging) =>
              setState(() => _draggingHorizon = dragging),
        ),
      EditorToolTab.presets => PresetsPanel(photo: photo),
    };
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = enabled
        ? scheme.onSurface
        : scheme.onSurfaceVariant.withValues(alpha: 0.45);
    return Row(
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _QuickSavePresetDialog extends StatefulWidget {
  const _QuickSavePresetDialog({
    required this.title,
    required this.cancelLabel,
    required this.saveLabel,
  });

  final String title;
  final String cancelLabel;
  final String saveLabel;

  @override
  State<_QuickSavePresetDialog> createState() => _QuickSavePresetDialogState();
}

class _QuickSavePresetDialogState extends State<_QuickSavePresetDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(context).pop(v),
        decoration: const InputDecoration(hintText: 'Contoh: Warm Studio'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(widget.saveLabel),
        ),
      ],
    );
  }
}

class _SwipePlaceholderPhoto extends StatelessWidget {
  const _SwipePlaceholderPhoto({
    required this.slot,
    required this.library,
    required this.isLoadingActive,
  });

  final _EditorPhotoSlot slot;
  final PhotoLibraryState library;
  final bool isLoadingActive;

  @override
  Widget build(BuildContext context) {
    final studioPhoto =
        slot.studioPhotoId != null ? library.photoById(slot.studioPhotoId!) : null;

    Widget preview;
    if (studioPhoto != null) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(FremRadius.md),
        child: FremPhotoThumb(
          asset: studioPhoto,
          config: library.configFor(studioPhoto.id),
          cacheWidth: 720,
          fit: BoxFit.contain,
        ),
      );
    } else if (slot.deviceEntity != null) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(FremRadius.md),
        child: DeviceAssetThumb(
          entity: slot.deviceEntity!,
          thumbSize: 640,
          fit: BoxFit.contain,
        ),
      );
    } else {
      preview = const SizedBox.shrink();
    }

    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          preview,
          if (isLoadingActive)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0C0E16).withValues(alpha: 0.65),
                shape: BoxShape.circle,
              ),
              child: const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ToolTabButton extends StatelessWidget {
  const _ToolTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;

    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.md),
      onTap: onTap,
      child: AnimatedContainer(
        duration: FremMotion.stateChange,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? scheme.surfaceContainerHigh : Colors.transparent,
          borderRadius: BorderRadius.circular(FremRadius.md),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: color,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
