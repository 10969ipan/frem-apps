import 'package:flutter/services.dart' show SystemChrome, SystemUiMode;
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/edit_history_controller.dart';
import '../../../core/engine/frem_engine_bridge.dart';
import '../../../core/engine/gpu_shader_renderer.dart';
import '../../../core/engine/histogram_analyzer.dart';
import '../../../core/engine/on_device_ai_engine.dart';
import '../../../core/engine/photo_proxy_loader.dart';
import '../../../core/engine/subject_mask_engine.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/services/app_startup.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/models/preset_change_summary.dart';
import '../../../core/services/adaptive_performance.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/edited_thumb_cache.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import '../background_removal/presentation/background_removal_panel.dart';
import '../color_hsl/presentation/color_hsl_panel.dart';
import '../crop/presentation/crop_overlay.dart';
import '../creative/creative_tools.dart';
import '../crop/presentation/crop_panel.dart';
import '../detail/presentation/detail_panel.dart';
import '../effects/presentation/effects_panel.dart';
import '../lens_blur/presentation/lens_blur_panel.dart';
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
  lensBlur,
  crop,
  creative,
  retouch,
  masking,
  lens,
  presets,
}

enum _EditorMoreAction {
  saveCopy,
  snapshots,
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

/// Focused Edge-to-Edge Studio Editor with:
/// - 60:40 preview-to-controls split & full-width vertical sliders
/// - Pinch-to-Zoom (1x-5x) & Pan + Double-Tap Zoom
/// - Interactive Split-Screen Before/After Curtain
/// - Horizontal Swipe photo switching & Edit Snapshots
/// - Seamless Color-Guided Filter Background Removal & Bokeh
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
  final TransformationController _zoomController = TransformationController();

  bool _showBackgroundRemoval = false;
  static const _sharedTabs = {
    EditorToolTab.presets,
    EditorToolTab.light,
    EditorToolTab.color,
    EditorToolTab.crop,
    EditorToolTab.creative,
    EditorToolTab.retouch,
  };
  int _layerIndex = -1;
  void _selectLayer(int index) => setState(() => _layerIndex = index);
  int _layerFor(EditConfig config) =>
      _layerIndex >= 0 && _layerIndex < config.layers.length
          ? _layerIndex : config.layers.length - 1;

  bool get _basic => ref.read(workspaceProvider) == WorkspaceMode.basic;
  bool _showHistogram = true;
  bool _draggingHorizon = false;
  bool _splitCompareActive = false;
  final ValueNotifier<double> _splitCompareX = ValueNotifier<double>(0.50);
  double _zoomScale = 1.0;

  late EditorGridMode _gridMode;
  bool _brushModeActive = false;
  bool _brushRestoreMode = true;
  double _brushSize = 0.07;

  int _loadGeneration = 0;
  bool _loadingPhoto = false;
  String? _loadedConfigJson;

  DecodedPhotoProxy? _proxy;
  SubjectMatte? _baseSubjectMatte;
  bool _usedMlKitMask = false;
  ui.Image? _subjectMaskImage;
  int _lastRenderedStrokeCount = -1;

  EditConfig? _lastHistConfig;
  EditConfig? _cropDragStart;
  HistogramData _cachedHistogram = HistogramData.empty;

  @override
  void initState() {
    super.initState();
    _showHistogram = ref.read(workspaceProvider) == WorkspaceMode.studio;
    _gridMode = ref.read(appPreferencesProvider).defaultGridMode;
    _activeTab = switch (widget.initialTab) {
      'light' => EditorToolTab.light,
      'color' => EditorToolTab.color,
      'effects' => EditorToolTab.effects,
      'detail' => EditorToolTab.detail,
      'bokeh' || 'lensBlur' => EditorToolTab.lensBlur,
      'crop' => EditorToolTab.crop,
      'retouch' => EditorToolTab.retouch,
      'masking' || 'bg' => EditorToolTab.masking,
      'lens' => EditorToolTab.lens,
      _ => EditorToolTab.presets,
    };
    if (widget.initialTab == 'bg') {
      _showBackgroundRemoval = true;
    } else if (_basic && !_sharedTabs.contains(_activeTab)) {
      _activeTab = EditorToolTab.presets;
    }

    _buildSessionSlots();
    _pageController = PageController(initialPage: _currentIndex);
    _zoomController.addListener(_onZoomChanged);

    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _loadSlotAt(_currentIndex, applyInitialAutoLight: widget.autoLight),
    );
  }

  void _onZoomChanged() {
    final s = _zoomController.value.getMaxScaleOnAxis();
    if ((s - _zoomScale).abs() > 0.02 && mounted) {
      setState(() => _zoomScale = s);
    }
  }

  void _resetZoom() {
    _zoomController.value = Matrix4.identity();
    if (_zoomScale != 1.0 && mounted) {
      setState(() => _zoomScale = 1.0);
    }
  }

  void _toggleDoubleTapZoom() {
    if (_zoomScale > 1.1) {
      _resetZoom();
    } else {
      _zoomController.value = Matrix4.diagonal3Values(2.3, 2.3, 1.0);
      setState(() => _zoomScale = 2.3);
    }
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
    _zoomController.removeListener(_onZoomChanged);
    _zoomController.dispose();
    _splitCompareX.dispose();
    _pageController.dispose();
    _proxy?.dispose();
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
    _resetZoom();

    final oldMask = _subjectMaskImage;
    _proxy?.dispose();
    setState(() {
      _loadingPhoto = true;
      _proxy = null;
      _baseSubjectMatte = null;
      _usedMlKitMask = false;
      _subjectMaskImage = null;
      _lastRenderedStrokeCount = -1;
      _lastHistConfig = null;
      _cachedHistogram = HistogramData.empty;
      if (_basic && _showBackgroundRemoval && _loadGeneration > 1) {
        _activeTab = EditorToolTab.presets;
      }
      _showBackgroundRemoval = widget.initialTab == 'bg' && _loadGeneration == 1;
      _brushModeActive = false;
      _splitCompareActive = false;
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

    DecodedPhotoProxy? pending;
    try {
      final proxy = await ref.read(photoProxyLoaderProvider).load(photo);
      pending = proxy;
      if (!mounted || gen != _loadGeneration) return;

      // Instant baseline aspect-preserving matte so frame renders immediately
      final baseMatte = SubjectMaskEngine.computeBaseMatteWithSize(
        proxy.maskProxyRgba,
        proxy.maskWidth,
        proxy.maskHeight,
      );
      FremSubjectMatteCache.put(photo.id, baseMatte);
      setState(() {
        _proxy = proxy;
        pending = null;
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
      if (widget.initialTab == 'bg' && mounted && gen == _loadGeneration && gen == 1) {
        final cur = ref.read(editHistoryProvider).current;
        if (cur.backgroundRemoval.mode == BackgroundReplacementMode.none) {
          ref.read(editHistoryProvider.notifier).update(
                cur.copyWith(
                  backgroundRemoval: cur.backgroundRemoval.copyWith(
                    mode: BackgroundReplacementMode.transparent,
                  ),
                ),
              );
        }
      }

      // Async high-resolution On-Device segmentation upgrade (hair & collar edges)
      if (ref.read(appPreferencesProvider).autoDetectSubject && !photo.isAsset) {
        _upgradeWithOnDeviceSegmentation(photo, proxy, gen);
      }
    } catch (_) {
      if (mounted && gen == _loadGeneration) {
        setState(() => _loadingPhoto = false);
      }
    } finally {
      pending?.dispose();
    }
  }

  Future<void> _upgradeWithOnDeviceSegmentation(
    PhotoAsset photo,
    DecodedPhotoProxy proxy,
    int gen,
  ) async {
    final seg = await FremOnDeviceAiEngine.segmentSubjectMatte(
      filePath: photo.filePath,
      fallbackMaskRgba: proxy.maskProxyRgba,
      maskWidth: proxy.maskWidth,
      maskHeight: proxy.maskHeight,
    );
    if (!mounted || gen != _loadGeneration) return;

    FremSubjectMatteCache.put(photo.id, seg.matte);
    setState(() {
      _baseSubjectMatte = seg.matte;
      _usedMlKitMask = seg.usedMlKit;
    });

    await _rebuildMaskTexture(
      ref.read(editHistoryProvider).current.backgroundRemoval.brushStrokes,
      generation: gen,
    );
  }

  Future<void> _rebuildMaskTexture(
    List<MaskBrushStroke> strokes, {
    int? generation,
  }) async {
    final base = _baseSubjectMatte;
    if (base == null) return;
    final gen = generation ?? _loadGeneration;
    _lastRenderedStrokeCount = strokes.length;
    final composed = SubjectMaskEngine.applyBrushStrokesToMatte(base, strokes);
    final nextImage = await SubjectMaskEngine.matteObjToUiImage(composed);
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
    final previewImg = _proxy?.previewImage;
    final maskImg = _subjectMaskImage;

    if (slot.studioPhotoId != null) {
      if (onlyIfModified && !modified) return;
      final pid = slot.studioPhotoId!;
      ref.read(photoLibraryProvider.notifier).savePhotoConfig(
            pid,
            history.current,
            persist: prefs.autoSaveEditHistory,
          );
      if (previewImg != null) {
        FremEditedThumbCache.renderAndCacheFromGpu(
          photoId: pid,
          config: history.current,
          previewImage: previewImg,
          subjectMaskImage: maskImg,
        );
      }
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
        if (mounted && previewImg != null && previewImg == _proxy?.previewImage && maskImg == _subjectMaskImage) {
          FremEditedThumbCache.renderAndCacheFromGpu(
            photoId: studioCopy.id,
            config: cfgSnapshot,
            previewImage: previewImg,
            subjectMaskImage: maskImg,
          );
        }
      });
      _loadedConfigJson = jsonEncode(cfgSnapshot.toJson());
    }
  }

  Future<PhotoAsset?> _ensureActivePhotoInStudio() async {
    final slot = _currentSlot;
    final library = ref.read(photoLibraryProvider);
    final history = ref.read(editHistoryProvider);
    final prefs = ref.read(appPreferencesProvider);
    final previewImg = _proxy?.previewImage;
    final maskImg = _subjectMaskImage;

    if (slot.studioPhotoId != null) {
      final pid = slot.studioPhotoId!;
      ref.read(photoLibraryProvider.notifier).savePhotoConfig(
            pid,
            history.current,
            persist: prefs.autoSaveEditHistory,
          );
      if (previewImg != null) {
        await FremEditedThumbCache.renderAndCacheFromGpu(
          photoId: pid,
          config: history.current,
          previewImage: previewImg,
          subjectMaskImage: maskImg,
        );
      }
      _loadedConfigJson = jsonEncode(history.current.toJson());
      return ref.read(photoLibraryProvider).photoById(pid);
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
    if (_baseSubjectMatte != null) {
      FremSubjectMatteCache.put(studioCopy.id, _baseSubjectMatte!);
    }
    if (mounted && previewImg != null && previewImg == _proxy?.previewImage && maskImg == _subjectMaskImage) {
      await FremEditedThumbCache.renderAndCacheFromGpu(
        photoId: studioCopy.id,
        config: history.current,
        previewImage: previewImg,
        subjectMaskImage: maskImg,
      );
    }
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

  void _jumpToPage(int target) {
    if (target < 0 || target >= _slots.length || target == _currentIndex) {
      return;
    }
    _pageController.jumpToPage(target);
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

  void _showFloatingNotice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 72),
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openSnapshotsSheet() async {
    final ready = await _ensureActivePhotoInStudio();
    if (ready == null || !mounted) return;
    final l10n = AppLocalizations.of(context);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final snaps =
              sheetRef.watch(photoLibraryProvider).snapshotsFor(ready.id);
          final scheme = Theme.of(ctx).colorScheme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Symbols.history_rounded,
                        size: 20,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l10n.trSnapshotsTitle,
                        style: Theme.of(ctx).textTheme.titleSmall,
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () async {
                          final name = await showDialog<String>(
                            context: ctx,
                            builder: (_) => _QuickTextDialog(
                              title: l10n.trSaveSnapshot,
                              hint: 'Contoh: Versi Warm / Versi B&W',
                              cancelLabel: l10n.trCancel,
                              saveLabel: l10n.trSave,
                            ),
                          );
                          if (name == null || name.trim().isEmpty) return;
                          sheetRef
                              .read(photoLibraryProvider.notifier)
                              .saveEditSnapshot(
                                ready.id,
                                name.trim(),
                                sheetRef.read(editHistoryProvider).current,
                              );
                        },
                        icon: const Icon(Symbols.add_rounded, size: 15),
                        label: Text(l10n.trSaveSnapshot),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (snaps.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                        'Belum ada versi tersimpan. Simpan beberapa variasi edit (misal Warm, B&W) untuk 1 foto ini tanpa menggandakan file.',
                        textAlign: TextAlign.center,
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: snaps.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, i) {
                          final s = snaps[i];
                          final summary = PresetChangeSummary.compactSummary(
                            PresetChangeSummary.fromConfig(s.config),
                            maxItems: 3,
                          );
                          return ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(FremRadius.md),
                              side: BorderSide(color: scheme.outlineVariant),
                            ),
                            tileColor: scheme.surfaceContainer,
                            leading: Icon(
                              Symbols.bookmark_rounded,
                              size: 18,
                              color: scheme.primary,
                            ),
                            title: Text(s.name),
                            subtitle: Text(
                              summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(ctx)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontSize: 11),
                            ),
                            trailing: IconButton(
                              icon: const Icon(
                                Symbols.delete_outline_rounded,
                                size: 18,
                              ),
                              onPressed: () => sheetRef
                                  .read(photoLibraryProvider.notifier)
                                  .deleteEditSnapshot(ready.id, s.id),
                            ),
                            onTap: () {
                              ref
                                  .read(editHistoryProvider.notifier)
                                  .update(s.config);
                              Navigator.of(ctx).pop();
                              _showFloatingNotice('Versi "${s.name}" dipulihkan.');
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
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

      case _EditorMoreAction.snapshots:
        await _openSnapshotsSheet();

      case _EditorMoreAction.viewOptions:
        await _showViewOptionsSheet();

      case _EditorMoreAction.createPreset:
        final savedName = await showDialog<String>(
          context: context,
          builder: (_) => _QuickTextDialog(
            title: l10n.trSaveCustomPreset,
            hint: 'Contoh: Warm Studio',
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
        _showFloatingNotice('Preset "${created.name}" tersimpan.');

      case _EditorMoreAction.copySettings:
        final activePresetName = library.allPresets
                .where((p) => p.id == history.current.preset.presetId)
                .map((p) => p.name)
                .firstOrNull ??
            (photo?.presetLabel ?? 'Edit Aktif');
        libCtrl.copyPresetToClipboard(history.current, label: activePresetName);
        _showFloatingNotice('${l10n.trPresetCopiedPrefix} $activePresetName');

      case _EditorMoreAction.pasteSettings:
        final copied = library.copiedPresetConfig;
        if (copied == null) return;
        final merged = copied.copyWith(
          layers: history.current.layers,
          crop: history.current.crop,
          showOriginal: false,
        );
        historyCtrl.update(merged);
        _showFloatingNotice(
          '${l10n.trPastePreset}: ${library.copiedPresetName ?? ''}',
        );

      case _EditorMoreAction.resetEdits:
        setState(() => _splitCompareActive = false);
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
                  secondary: const Icon(Symbols.show_chart_rounded, size: 20),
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
                  leading: const Icon(Symbols.grid_on_rounded, size: 20),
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

  void _cycleCompareMode(EditHistoryController historyCtrl, EditConfig current) {
    if (!current.showOriginal && !_splitCompareActive) {
      _resetZoom();
      _splitCompareX.value = 0.50;
      setState(() => _splitCompareActive = true);
    } else if (_splitCompareActive) {
      setState(() => _splitCompareActive = false);
      historyCtrl.preview(current.copyWith(showOriginal: true));
    } else {
      historyCtrl.preview(current.copyWith(showOriginal: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    ref.listen(workspaceProvider, (_, mode) {
      setState(() {
        _showHistogram = mode == WorkspaceMode.studio;
        if (mode == WorkspaceMode.basic &&
            !_showBackgroundRemoval &&
            !_sharedTabs.contains(_activeTab)) {
          _draggingHorizon = false;
          _activeTab = EditorToolTab.presets;
          _brushModeActive = false;
        }
      });
    });
    final budget = ref.watch(adaptivePerformanceProvider).budget;
    final history = ref.watch(editHistoryProvider);
    final historyCtrl = ref.read(editHistoryProvider.notifier);
    final library = ref.watch(photoLibraryProvider);
    final currentSlot = _currentSlot;
    final photo = _resolveSlotPhoto(currentSlot, library);

    if (photo == null && !_loadingPhoto && currentSlot.deviceEntity == null) {
      return Scaffold(
        appBar: AppBar(backgroundColor: Colors.transparent),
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

    if (_proxy != null && _showHistogram && _activeTab != EditorToolTab.creative && _lastHistConfig != history.current) {
      _cachedHistogram = HistogramAnalyzer.computeFromRgbaProxy(
        _proxy!.histogramRgba,
        history.current,
        stride: budget.stride,
      );
      _lastHistConfig = history.current;
    }

    final brushPaintingActive = _activeTab == EditorToolTab.masking &&
        _showBackgroundRemoval &&
        _brushModeActive;
    final splitOverlayVisible =
        _splitCompareActive && !history.current.showOriginal;
    final isZoomed = _zoomScale > 1.03;
    final editingLayers = _activeTab == EditorToolTab.creative &&
        !history.current.showOriginal && !splitOverlayVisible;
    final canZoomPan = !editingLayers && _activeTab != EditorToolTab.crop &&
        !brushPaintingActive &&
        !splitOverlayVisible;
    final canSwipePhotos = !editingLayers && _slots.length > 1 &&
        _activeTab != EditorToolTab.crop &&
        !brushPaintingActive &&
        !_draggingHorizon &&
        !splitOverlayVisible &&
        !isZoomed;

    Future<void> previewOnly() async {
      final image = _proxy?.previewImage.clone();
      if (image == null) return;
      final mask = _subjectMaskImage?.clone();
      try {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
        await showGeneralDialog<void>(
          context: context,
          transitionDuration: Duration.zero,
          pageBuilder: (ctx, _, _) => Material(
            color: Colors.black,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.pop(ctx),
              child: InteractiveViewer(
                maxScale: 5,
                child: FremGpuPhotoView(
                  image: image,
                  subjectMaskImage: mask,
                  config: history.current.copyWith(showOriginal: false),
                  applyCrop: true,
                  borderRadius: 0,
                ),
              ),
            ),
          ),
        );
      } finally {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          image.dispose();
          mask?.dispose();
        });
      }
    }

    final compareLabel = history.current.showOriginal
        ? l10n.beforeLabel
        : (_splitCompareActive ? l10n.trSplitLabel : l10n.afterLabel);

    return PopScope(
      onPopInvokedWithResult: (_, _) => _syncToLibrary(onlyIfModified: true),
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          flexibleSpace: const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black54, Colors.transparent],
                ),
              ),
            ),
          ),
          leading: IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Symbols.arrow_back_rounded, size: 21),
            onPressed: () {
              _syncToLibrary(onlyIfModified: true);
              context.pop();
            },
          ),
          titleSpacing: 0,
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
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
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: const Icon(Symbols.undo_rounded, size: 20),
              onPressed: history.canUndo ? historyCtrl.undo : null,
            ),
            IconButton(
              tooltip: 'Redo',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: const Icon(Symbols.redo_rounded, size: 20),
              onPressed: history.canRedo ? historyCtrl.redo : null,
            ),
            IconButton(
              tooltip: l10n.trShare,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: const Icon(Symbols.share_rounded, size: 19),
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
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: const Icon(Symbols.download_rounded, size: 20),
              onPressed: () async {
                final ready = await _ensureActivePhotoInStudio();
                if (ready == null || !context.mounted) return;
                context.push('/export/${ready.id}');
              },
            ),
            PopupMenuButton<_EditorMoreAction>(
              tooltip: 'Menu',
              icon: const Icon(Symbols.more_vert_rounded, size: 21),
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
                    icon: Symbols.download_rounded,
                    label: l10n.trSaveCopyToDevice,
                  ),
                ),
                PopupMenuItem(
                  value: _EditorMoreAction.snapshots,
                  child: _MenuRow(
                    icon: Symbols.history_rounded,
                    label: l10n.trSnapshotsTitle,
                  ),
                ),
                PopupMenuItem(
                  value: _EditorMoreAction.viewOptions,
                  child: _MenuRow(
                    icon: Symbols.visibility_rounded,
                    label: l10n.trShowOptions,
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: _EditorMoreAction.createPreset,
                  child: _MenuRow(
                    icon: Symbols.add_photo_alternate_rounded,
                    label: l10n.trCreatePreset,
                  ),
                ),
                PopupMenuItem(
                  value: _EditorMoreAction.copySettings,
                  child: _MenuRow(
                    icon: Symbols.content_copy_rounded,
                    label: l10n.trCopySettings,
                  ),
                ),
                PopupMenuItem(
                  value: _EditorMoreAction.pasteSettings,
                  enabled: library.hasCopiedPreset,
                  child: _MenuRow(
                    icon: Symbols.content_paste_go_rounded,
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
                    icon: Symbols.restart_alt_rounded,
                    label: l10n.trResetAllEdits,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 2),
          ],
        ),
        body: Padding(
          padding: EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top),
          child: LayoutBuilder(builder: (context, bounds) {
            final deck = bounds.maxHeight * .4;
            final precise = editingLayers || _activeTab == EditorToolTab.crop || brushPaintingActive || splitOverlayVisible;
            final overlap = precise ? 0.0 : deck * .24;
            final topInset = precise ? 0.0 : kToolbarHeight;
            return Stack(
              children: [
            Positioned.fill(
              top: precise ? kToolbarHeight : 0,
              bottom: deck - overlap,
              child: ColoredBox(
                color: Colors.black,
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
                          Widget photoView = FremGpuPhotoView(
                            image: _proxy!.previewImage,
                            subjectMaskImage: _subjectMaskImage,
                            config: history.current,
                            borderRadius: FremRadius.md,
                            applyCrop: _activeTab != EditorToolTab.crop,
                            gridMode: _gridMode,
                            showHorizonGrid: _draggingHorizon,
                            splitCompareXListenable:
                                splitOverlayVisible ? _splitCompareX : null,
                            brushActive: brushPaintingActive,
                            brushSizeNormalized: _brushSize,
                            onBrushStroke: _handleBrushStroke,
                            editingLayers: editingLayers,
                            overlay: editingLayers
                                ? CreativeOverlay(
                                    selected: _layerFor(history.current),
                                    select: _selectLayer,
                                    onEmptyTap: previewOnly,
                                  )
                                : _activeTab == EditorToolTab.crop
                                ? CropOverlay(
                                    crop: history.current.crop,
                                    imageAspect: (() {
                                      final img = _proxy!.previewImage;
                                      final odd =
                                          (history.current.crop.quarterTurns %
                                                  2) ==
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
                                  )
                                : (splitOverlayVisible
                                    ? _SplitBeforeAfterOverlay(
                                        splitXNotifier: _splitCompareX,
                                        beforeLabel: l10n.trBeforeShort,
                                        afterLabel: l10n.trAfterShort,
                                      )
                                    : null),
                          );

                          // Keep InteractiveViewer mounted stably (never unmount mid-drag!)
                          // and cleanly gate pan/scale via flags so Split & Crop never glitch.
                          if (!editingLayers) {
                            photoView = GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: brushPaintingActive || splitOverlayVisible ? null : previewOnly,
                              onDoubleTap: canZoomPan ? _toggleDoubleTapZoom : null,
                              child: InteractiveViewer(
                                transformationController: _zoomController,
                                minScale: 1.0,
                                maxScale: 5.0,
                                panEnabled: canZoomPan && isZoomed,
                                scaleEnabled: canZoomPan,
                                child: photoView,
                              ),
                            );
                          }
                          return Stack(fit: StackFit.expand, children: [
                            photoView,
                            if (_showHistogram && !editingLayers && photo != null)
                              LiveHistogramOverlay(
                                topInset: topInset + (isZoomed ? 38 : 0),
                                edge: budget.histogramEdge,
                                delayMs: budget.delayMs,
                                image: _proxy!.previewImage,
                                mask: _subjectMaskImage,
                                config: history.current,
                                applyCrop: _activeTab != EditorToolTab.crop,
                                zoom: _zoomController,
                                histogram: _cachedHistogram,
                              ),
                          ]);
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
                        top: topInset + 8,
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
                            border: Border.all(color: Colors.white),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _brushRestoreMode
                                    ? Symbols.brush_rounded
                                    : Symbols.ink_eraser_rounded,
                                size: 13,
                                color: Colors.white,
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

                    if (isZoomed)
                      Positioned(
                        top: topInset + 8,
                        left: 8,
                        child: GestureDetector(
                          onTap: _resetZoom,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0C0E16)
                                  .withValues(alpha: 0.84),
                              borderRadius:
                                  BorderRadius.circular(FremRadius.full),
                              border: Border.all(color: Colors.white),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Symbols.zoom_in_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${_zoomScale.toStringAsFixed(1)}× · ${l10n.trReset}',
                                  style: FremTypography.mono(
                                    fontSize: 10.5,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Keep the full canvas available for object gestures.
                    if (!editingLayers) Positioned(
                      bottom: overlap + 8,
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
                                  : Colors.white,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _gridMode == EditorGridMode.off
                                    ? Symbols.grid_off_rounded
                                    : Symbols.grid_on_rounded,
                                size: 13,
                                color: _gridMode == EditorGridMode.off
                                    ? Colors.white70
                                    : Colors.white,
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

                    // Bottom-center: Swipe photo switcher pill
                    if (canSwipePhotos)
                      Positioned(
                        bottom: overlap + 8,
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
                                      ? () => _jumpToPage(_currentIndex - 1)
                                      : null,
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Symbols.chevron_left_rounded,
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
                                      ? () => _jumpToPage(_currentIndex + 1)
                                      : null,
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Symbols.chevron_right_rounded,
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

                    // Bottom-right: Cycle Hasil -> Split Before/After -> Asli (+ hold peek)
                    if (!editingLayers) Positioned(
                      bottom: overlap + 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () =>
                            _cycleCompareMode(historyCtrl, history.current),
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
                              color: _splitCompareActive
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _splitCompareActive
                                    ? Symbols.splitscreen_left_rounded
                                    : Symbols.compare_rounded,
                                size: 14,
                                color: _splitCompareActive
                                    ? Colors.white
                                    : Colors.white,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                compareLabel,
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

            Positioned(
              left: 0, right: 0, bottom: 0, height: deck,
              child: Theme(
                data: _controlsTheme(context),
                child: ColoredBox(
                  color: scheme.surfaceContainerLow.withValues(alpha: .91),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      children: [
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
                        Container(
                          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            border: Border(
                              top: BorderSide(
                                color:
                                    scheme.outlineVariant.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                          child: Row(children: [
                            _ToolTabButton(
                              icon: Symbols.auto_fix_high_rounded,
                              label: l10n.autoLabel,
                              selected: false,
                              onTap: _runAutoLight,
                            ),
                            SizedBox(height: 32, child: VerticalDivider(width: 5, color: scheme.outlineVariant)),
                            Expanded(child: _basic
                              ? _basicToolbar(l10n)
                              : SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    _ToolTabButton(
                                      icon: Symbols.wb_sunny_rounded,
                                      label: l10n.tabLight,
                                      selected: _activeTab == EditorToolTab.light,
                                      onTap: () => _selectTab(EditorToolTab.light),
                                    ),
                                    _ToolTabButton(
                                      icon: Symbols.palette_rounded,
                                      label: l10n.tabColor,
                                      selected: _activeTab == EditorToolTab.color,
                                      onTap: () => _selectTab(EditorToolTab.color),
                                    ),
                                    _ToolTabButton(
                                      icon: Symbols.blur_on_rounded,
                                      label: l10n.trTabEffects,
                                      selected: _activeTab == EditorToolTab.effects,
                                      onTap: () => _selectTab(EditorToolTab.effects),
                                    ),
                                    _ToolTabButton(
                                      icon: Symbols.details_rounded,
                                      label: l10n.trTabDetail,
                                      selected: _activeTab == EditorToolTab.detail,
                                      onTap: () => _selectTab(EditorToolTab.detail),
                                    ),
                                    _ToolTabButton(
                                      icon: Symbols.lens_blur_rounded,
                                      label: l10n.trTabBokeh,
                                      selected: _activeTab == EditorToolTab.lensBlur,
                                      onTap: () => _selectTab(EditorToolTab.lensBlur),
                                    ),
                                    _ToolTabButton(
                                      icon: Symbols.crop_rounded,
                                      label: l10n.trTabCrop,
                                      selected: _activeTab == EditorToolTab.crop,
                                      onTap: () => _selectTab(EditorToolTab.crop),
                                    ),
                                    _ToolTabButton(
                                      icon: Icons.text_fields,
                                      label: l10n.trTextLabel,
                                      selected: _activeTab == EditorToolTab.creative,
                                      onTap: () => _selectTab(EditorToolTab.creative),
                                    ),
                                    _ToolTabButton(
                                      icon: Symbols.face_retouching_natural_rounded,
                                      label: l10n.trTabRetouch,
                                      selected: _activeTab == EditorToolTab.retouch,
                                      onTap: () => _selectTab(EditorToolTab.retouch),
                                    ),
                                    _ToolTabButton(
                                      icon: Symbols.layers_rounded,
                                      label: l10n.tabMasking,
                                      selected: _activeTab == EditorToolTab.masking,
                                      onTap: () => _selectTab(EditorToolTab.masking),
                                    ),
                                    _ToolTabButton(
                                      icon: Symbols.camera_rounded,
                                      label: l10n.tabLens,
                                      selected: _activeTab == EditorToolTab.lens,
                                      onTap: () => _selectTab(EditorToolTab.lens),
                                    ),
                                    _ToolTabButton(
                                      icon: Symbols.style_rounded,
                                      label: l10n.tabPreset,
                                      selected: _activeTab == EditorToolTab.presets,
                                      onTap: () => _selectTab(EditorToolTab.presets),
                                    ),
                                  ],
                                ),
                              )),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
          }),
        ),
      ),
    );
  }

  Widget _basicToolbar(AppLocalizations l10n) {
    final tools = [
      (EditorToolTab.presets, Symbols.style_rounded, l10n.tabPreset),
      (EditorToolTab.light, Symbols.wb_sunny_rounded, l10n.tabLight),
      (EditorToolTab.color, Symbols.palette_rounded, l10n.tabColor),
      (EditorToolTab.crop, Symbols.crop_rounded, l10n.trTabCrop),
      (EditorToolTab.creative, Icons.text_fields, l10n.trTextLabel),
      (EditorToolTab.retouch, Symbols.face_retouching_natural_rounded, l10n.trTabRetouch),
      (EditorToolTab.masking, Symbols.content_cut_rounded, l10n.trToolBgRemoval),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (tab, icon, label) in tools)
            _ToolTabButton(
              icon: icon,
              label: label,
              selected: _activeTab == tab,
              onTap: tab == EditorToolTab.masking
                  ? _openBackgroundRemoval
                  : () => _selectTab(tab),
            ),
        ],
      ),
    );
  }

  ThemeData _controlsTheme(BuildContext context) {
    final base = Theme.of(context);
    final scheme = base.colorScheme;
    final ink = scheme.brightness == Brightness.dark ? Colors.white : Colors.black;
    return base.copyWith(
      colorScheme: scheme.copyWith(
        primary: ink,
        onPrimary: scheme.surface,
        primaryContainer: ink,
        onPrimaryContainer: scheme.surface,
        secondary: ink,
        onSecondary: scheme.surface,
        secondaryContainer: scheme.surfaceContainerHighest,
        onSecondaryContainer: ink,
        surfaceTint: Colors.transparent,
      ),
      sliderTheme: base.sliderTheme.copyWith(activeTrackColor: ink, thumbColor: ink),
      switchTheme: base.switchTheme.copyWith(
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? scheme.primary : null),
      ),
    );
  }

  void _openBackgroundRemoval() {
    setState(() {
      _activeTab = EditorToolTab.masking;
      _showBackgroundRemoval = true;
    });
    final current = ref.read(editHistoryProvider).current;
    if (current.backgroundRemoval.mode == BackgroundReplacementMode.none) {
      ref.read(editHistoryProvider.notifier).update(
        current.copyWith(
          backgroundRemoval: current.backgroundRemoval.copyWith(
            mode: BackgroundReplacementMode.transparent,
          ),
        ),
      );
    }
  }

  void _selectTab(EditorToolTab tab) {
    if (tab == EditorToolTab.creative) {
      final config = ref.read(editHistoryProvider).current;
      if (config.showOriginal) {
        ref.read(editHistoryProvider.notifier).preview(config.copyWith(showOriginal: false));
      }
    }
    if (tab == EditorToolTab.crop || tab == EditorToolTab.creative) {
      _resetZoom();
      _splitCompareActive = false;
    }
    setState(() {
      _showBackgroundRemoval = false;
      _brushModeActive = false;
      _activeTab = tab;
    });
  }

  Widget _buildActivePanel(PhotoAsset photo) {
    if (_activeTab == EditorToolTab.masking && _showBackgroundRemoval) {
      return BackgroundRemovalPanel(
        brushModeActive: _brushModeActive,
        brushRestoreMode: _brushRestoreMode,
        brushSize: _brushSize,
        onToggleBrushMode: (active) {
          if (active) _resetZoom();
          setState(() => _brushModeActive = active);
        },
        onToggleRestoreErase: (restore) =>
            setState(() => _brushRestoreMode = restore),
        onBrushSizeChanged: (s) => setState(() => _brushSize = s),
        onClose: () => setState(() {
          if (_basic) _activeTab = EditorToolTab.presets;
          _showBackgroundRemoval = false;
          _brushModeActive = false;
        }),
      );
    }

    return switch (_activeTab) {
      EditorToolTab.light => LightCurvePanel(basic: _basic),
      EditorToolTab.color => ColorHslPanel(basic: _basic),
      EditorToolTab.effects => const EffectsPanel(),
      EditorToolTab.detail => const DetailPanel(),
      EditorToolTab.lensBlur => LensBlurPanel(usedMlKitMask: _usedMlKitMask),
      EditorToolTab.creative => CreativePanel(
        frame: Size(1000 * (_proxy?.previewImage == null ? 1.0 :
            FremGpuPhotoView.previewAspect(_proxy!.previewImage,ref.read(editHistoryProvider).current.crop,true)),1000),
        selected: _layerFor(ref.read(editHistoryProvider).current),
        select: _selectLayer,
      ),
      EditorToolTab.crop => CropPanel(
          photo: photo,
          imageWidth: _proxy?.previewImage.width ?? photo.width,
          imageHeight: _proxy?.previewImage.height ?? photo.height,
        ),
      EditorToolTab.retouch => const RetouchPanel(),
      EditorToolTab.masking => MaskingPanel(
          onOpenBackgroundRemoval: _openBackgroundRemoval,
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

/// Glitch-free 60/120fps Interactive Split-Screen Before/After Curtain driven
/// directly via [ValueNotifier] so dragging NEVER triggers full-screen rebuilds
/// or unmounts [InteractiveViewer]. Supports dragging or tapping anywhere horizontally.
class _SplitBeforeAfterOverlay extends StatelessWidget {
  const _SplitBeforeAfterOverlay({
    required this.splitXNotifier,
    required this.beforeLabel,
    required this.afterLabel,
  });

  final ValueNotifier<double> splitXNotifier;
  final String beforeLabel;
  final String afterLabel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        if (w <= 0) return const SizedBox.shrink();

        void updateFromLocalX(double localDx) {
          splitXNotifier.value = (localDx / w).clamp(0.04, 0.96);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => updateFromLocalX(d.localPosition.dx),
          onHorizontalDragStart: (d) => updateFromLocalX(d.localPosition.dx),
          onHorizontalDragUpdate: (d) => updateFromLocalX(d.localPosition.dx),
          child: ValueListenableBuilder<double>(
            valueListenable: splitXNotifier,
            builder: (context, splitX, _) {
              final lineX = splitX.clamp(0.04, 0.96) * w;
              return Stack(
                fit: StackFit.expand,
                children: [
                  // Thin crisp glowing curtain divider
                  Positioned(
                    left: lineX - 1,
                    top: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Container(
                        width: 2,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.55),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Bottom corner micro labels (clear of top-right Live Histogram!)
                  Positioned(
                    bottom: 10,
                    left: 10,
                    child: IgnorePointer(child: _SplitTag(beforeLabel)),
                  ),
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: IgnorePointer(child: _SplitTag(afterLabel)),
                  ),
                  // Centered circular drag handle indicator
                  Positioned(
                    left: (lineX - 17).clamp(0.0, w - 34),
                    top: 0,
                    bottom: 0,
                    width: 34,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C0E16)
                                .withValues(alpha: 0.90),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Symbols.code_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _SplitTag extends StatelessWidget {
  const _SplitTag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0E16).withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(FremRadius.full),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Text(
        text,
        style: FremTypography.mono(fontSize: 9.5, color: Colors.white),
      ),
    );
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

class _QuickTextDialog extends StatefulWidget {
  const _QuickTextDialog({
    required this.title,
    required this.hint,
    required this.cancelLabel,
    required this.saveLabel,
  });

  final String title;
  final String hint;
  final String cancelLabel;
  final String saveLabel;

  @override
  State<_QuickTextDialog> createState() => _QuickTextDialogState();
}

class _QuickTextDialogState extends State<_QuickTextDialog> {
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
        decoration: InputDecoration(hintText: widget.hint),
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
    final color = selected ? (scheme.brightness==Brightness.dark ? Colors.white : scheme.onSurface) : scheme.onSurfaceVariant;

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
