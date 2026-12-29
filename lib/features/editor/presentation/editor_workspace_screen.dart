import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/ai_enhance_engine.dart';
import '../../../core/engine/edit_history_controller.dart';
import '../../../core/engine/frem_engine_bridge.dart';
import '../../../core/engine/gpu_shader_renderer.dart';
import '../../../core/engine/histogram_analyzer.dart';
import '../../../core/engine/on_device_ai_engine.dart';
import '../../../core/engine/photo_proxy_loader.dart';
import '../../../core/engine/subject_mask_engine.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/models/preset_change_summary.dart';
import '../../../core/services/ai_text_edit_service.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/cloud_studio_ai_service.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/edited_thumb_cache.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import '../background_removal/presentation/background_removal_panel.dart';
import '../color_hsl/presentation/color_hsl_panel.dart';
import '../crop/presentation/crop_overlay.dart';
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
  retouch,
  masking,
  lens,
  presets,
}

enum _EditorMoreAction {
  saveCopy,
  aiTextEdit,
  aiEnhance2x,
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
/// - Horizontal Swipe photo switching
/// - On-Device ML Kit AI (Segmentation, Bokeh, Face Smart Crop, Scene Picks)
/// - AI Text-to-Edit (Offline + optional Gemini Cloud), 2x AI Enhance & Edit Snapshots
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
  bool _showHistogram = true;
  bool _draggingHorizon = false;
  bool _splitCompareActive = false;
  double _splitCompareX = 0.50;
  bool _draggingSplit = false;
  double _zoomScale = 1.0;

  late EditorGridMode _gridMode;
  bool _brushModeActive = false;
  bool _brushRestoreMode = true;
  double _brushSize = 0.07;

  int _loadGeneration = 0;
  bool _loadingPhoto = false;
  bool _runningEnhance = false;
  String? _loadedConfigJson;

  DecodedPhotoProxy? _proxy;
  Uint8List? _baseSubjectMatte;
  bool _usedMlKitMask = false;
  String _segmentationEngineLabel = 'Studio AI';
  bool _runningCloudBg = false;
  List<Rect> _detectedFaces = const <Rect>[];
  FremSceneAnalysis? _sceneAnalysis;
  ui.Image? _subjectMaskImage;
  int _lastRenderedStrokeCount = -1;

  EditConfig? _lastHistConfig;
  EditConfig? _cropDragStart;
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
      'bokeh' || 'lensBlur' => EditorToolTab.lensBlur,
      'crop' => EditorToolTab.crop,
      'retouch' => EditorToolTab.retouch,
      'masking' => EditorToolTab.masking,
      'lens' => EditorToolTab.lens,
      _ => EditorToolTab.presets,
    };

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
    _resetZoom();

    final oldMask = _subjectMaskImage;
    setState(() {
      _loadingPhoto = true;
      _proxy = null;
      _baseSubjectMatte = null;
      _usedMlKitMask = false;
      _segmentationEngineLabel = 'Studio AI';
      _runningCloudBg = false;
      _detectedFaces = const <Rect>[];
      _sceneAnalysis = null;
      _subjectMaskImage = null;
      _lastRenderedStrokeCount = -1;
      _lastHistConfig = null;
      _cachedHistogram = HistogramData.empty;
      _showBackgroundRemoval = false;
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

    try {
      final proxy = await ref.read(photoProxyLoaderProvider).load(photo);
      if (!mounted || gen != _loadGeneration) return;

      // Instant baseline matte + scene analysis so frame renders immediately
      final baseMatte = SubjectMaskEngine.computeBaseMatte(proxy.maskProxyRgba);
      final quickScene = FremOnDeviceAiEngine.analyzeScene(
        histogramRgba96: proxy.histogramRgba,
        currentConfig: initialConfig,
      );
      setState(() {
        _proxy = proxy;
        _baseSubjectMatte = baseMatte;
        _sceneAnalysis = quickScene;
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

      // Async On-Device ML Kit upgrade (accurate hair segmentation + face boxes)
      if (ref.read(appPreferencesProvider).autoDetectSubject && !photo.isAsset) {
        _upgradeWithOnDeviceMlKit(photo, proxy, initialConfig, gen);
      }
    } catch (_) {
      if (mounted && gen == _loadGeneration) {
        setState(() => _loadingPhoto = false);
      }
    }
  }

  Future<void> _upgradeWithOnDeviceMlKit(
    PhotoAsset photo,
    DecodedPhotoProxy proxy,
    EditConfig initialConfig,
    int gen,
  ) async {
    final seg = await FremOnDeviceAiEngine.segmentSubjectMatte(
      filePath: photo.filePath,
      fallbackMaskRgba192: proxy.maskProxyRgba,
    );
    if (!mounted || gen != _loadGeneration) return;

    final faceRes = await FremOnDeviceAiEngine.detectFacesNormalized(
      filePath: photo.filePath,
      imageWidth: photo.width,
      imageHeight: photo.height,
      histogramRgba96: proxy.histogramRgba,
    );
    if (!mounted || gen != _loadGeneration) return;

    final refinedScene = FremOnDeviceAiEngine.analyzeScene(
      histogramRgba96: proxy.histogramRgba,
      currentConfig: ref.read(editHistoryProvider).current,
      detectedFaces: faceRes.faces,
      usedMlKit: seg.usedMlKit || faceRes.usedMlKit,
    );

    setState(() {
      _baseSubjectMatte = seg.matte;
      _usedMlKitMask = seg.usedMlKit;
      _segmentationEngineLabel = seg.engineLabel;
      _detectedFaces = faceRes.faces;
      _sceneAnalysis = refinedScene;
    });

    await _rebuildMaskTexture(
      ref.read(editHistoryProvider).current.backgroundRemoval.brushStrokes,
      generation: gen,
    );
  }

  Future<void> _runCloudBgCutout(PhotoAsset photo) async {
    final prefs = ref.read(appPreferencesProvider);
    if (!prefs.hasCloudBgRemovalKey) {
      final ctrl = TextEditingController();
      final key = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cloud AI Studio Cutout'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saat ini Frem memakai ML Kit Subject AI gratis di perangkat. Untuk potongan helai rambut tingkat studio (Cloud HD), masukkan API key Remove.bg (atau atur ClipDrop di Pengaturan → AI & Otomatisasi).',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                obscureText: true,
                decoration: const InputDecoration(
                  hintText: 'Remove.bg API Key...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text),
              child: const Text('Simpan & Jalankan'),
            ),
          ],
        ),
      );
      ctrl.dispose();
      if (key == null || key.trim().isEmpty || !mounted) return;
      ref.read(appPreferencesProvider.notifier).setRemoveBgApiKey(key.trim());
    }

    if (!mounted || _runningCloudBg) return;
    final activePrefs = ref.read(appPreferencesProvider);
    final gen = _loadGeneration;
    setState(() => _runningCloudBg = true);
    try {
      final res = await FremCloudStudioAiService.segmentWithCloudAi(
        filePath: photo.filePath,
        removeBgApiKey: activePrefs.removeBgApiKey,
        clipDropApiKey: activePrefs.clipDropApiKey,
      );
      if (!mounted || gen != _loadGeneration) return;
      if (res.matte != null) {
        setState(() {
          _baseSubjectMatte = res.matte;
          _usedMlKitMask = true;
          _segmentationEngineLabel = res.providerName;
        });
        await _rebuildMaskTexture(
          ref.read(editHistoryProvider).current.backgroundRemoval.brushStrokes,
          generation: gen,
        );
        _showFloatingNotice('Potongan latar ditingkatkan dengan ${res.providerName}.');
      } else if (res.errorMessage != null) {
        _showFloatingNotice(res.errorMessage!);
      }
    } finally {
      if (mounted) setState(() => _runningCloudBg = false);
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
        if (previewImg != null) {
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
    if (previewImg != null) {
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

  Future<void> _openAiTextEditSheet() async {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.read(appPreferencesProvider);
    final current = ref.read(editHistoryProvider).current;

    final result = await showModalBottomSheet<AiTextEditResult>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _AiTextEditSheet(
        title: l10n.trAiTextEdit,
        currentConfig: current,
        geminiApiKey: prefs.geminiApiKey,
      ),
    );
    if (result == null || !mounted) return;
    ref.read(editHistoryProvider.notifier).update(result.config);
    _showFloatingNotice(result.summary);
  }

  Future<void> _runAiEnhance2x() async {
    final ready = await _ensureActivePhotoInStudio();
    if (ready == null || !mounted || _runningEnhance) return;
    setState(() => _runningEnhance = true);
    try {
      final enhanced = await FremAiEnhanceEngine.enhanceAndUpscale2x(
        sourcePath: ready.filePath,
      );
      if (!mounted) return;
      final enhancedAsset = ready.copyWith(
        id: 'enh-${DateTime.now().microsecondsSinceEpoch}',
        title: '${ready.title} HD',
        fileName:
            '${ready.fileName.replaceAll(RegExp(r'\.[^.]+$'), '')}_2x.jpg',
        filePath: enhanced.outputPath,
        width: enhanced.enhancedWidth,
        height: enhanced.enhancedHeight,
        updatedAt: DateTime.now(),
        isEdited: true,
      );
      final currentCfg = ref.read(editHistoryProvider).current;
      final saved = await ref
          .read(photoLibraryProvider.notifier)
          .importDevicePhotoAsStudioCopy(
            enhancedAsset,
            initialConfig: currentCfg,
            presetLabel: '${ready.presetLabel} · 2× HD',
          );
      if (!mounted) return;
      _slots.insert(_currentIndex, _EditorPhotoSlot(studioPhotoId: saved.id));
      await _loadSlotAt(_currentIndex);
      _showFloatingNotice(
        'AI 2× HD selesai (${enhanced.originalWidth}×${enhanced.originalHeight} → ${enhanced.enhancedWidth}×${enhanced.enhancedHeight} px)',
      );
    } catch (_) {
      _showFloatingNotice('Gagal memperjelas foto.');
    } finally {
      if (mounted) setState(() => _runningEnhance = false);
    }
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

      case _EditorMoreAction.aiTextEdit:
        await _openAiTextEditSheet();

      case _EditorMoreAction.aiEnhance2x:
        await _runAiEnhance2x();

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
      setState(() {
        _splitCompareActive = true;
        _splitCompareX = 0.50;
      });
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
    final isZoomed = _zoomScale > 1.03;
    final canZoomPan = _activeTab != EditorToolTab.crop &&
        !brushPaintingActive &&
        !_draggingSplit;
    final canSwipePhotos = _slots.length > 1 &&
        _activeTab != EditorToolTab.crop &&
        !brushPaintingActive &&
        !_draggingHorizon &&
        !_draggingSplit &&
        !isZoomed;

    final compareLabel = history.current.showOriginal
        ? l10n.beforeLabel
        : (_splitCompareActive ? l10n.trSplitLabel : l10n.afterLabel);

    return PopScope(
      onPopInvokedWithResult: (_, _) => _syncToLibrary(onlyIfModified: true),
      child: Scaffold(
        appBar: AppBar(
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
              tooltip: l10n.trAiTextEdit,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: Icon(
                Symbols.auto_awesome_rounded,
                size: 19,
                color: scheme.primary,
              ),
              onPressed: _openAiTextEditSheet,
            ),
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
                  value: _EditorMoreAction.aiTextEdit,
                  child: _MenuRow(
                    icon: Symbols.auto_awesome_rounded,
                    label: l10n.trAiTextEdit,
                  ),
                ),
                PopupMenuItem(
                  value: _EditorMoreAction.aiEnhance2x,
                  child: _MenuRow(
                    icon: Symbols.hd_rounded,
                    label: l10n.trAiEnhance2x,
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
        body: Column(
          children: [
            if (_runningEnhance) const LinearProgressIndicator(minHeight: 2),
            // Top 60%: Edge-to-Edge Photo Canvas with Pinch-to-Zoom & Split Before/After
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
                          Widget photoView = FremGpuPhotoView(
                            image: _proxy!.previewImage,
                            subjectMaskImage: _subjectMaskImage,
                            config: history.current,
                            borderRadius: FremRadius.md,
                            applyCrop: _activeTab != EditorToolTab.crop,
                            gridMode: _gridMode,
                            showHorizonGrid: _draggingHorizon,
                            splitCompareX: _splitCompareActive &&
                                    !history.current.showOriginal
                                ? _splitCompareX
                                : null,
                            brushActive: brushPaintingActive,
                            brushSizeNormalized: _brushSize,
                            onBrushStroke: _handleBrushStroke,
                            overlay: _activeTab == EditorToolTab.crop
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
                                : (_splitCompareActive &&
                                        !history.current.showOriginal
                                    ? _SplitBeforeAfterOverlay(
                                        splitX: _splitCompareX,
                                        beforeLabel: l10n.trBeforeShort,
                                        afterLabel: l10n.trAfterShort,
                                        onDragStart: () =>
                                            setState(() => _draggingSplit = true),
                                        onDragEnd: () =>
                                            setState(() => _draggingSplit = false),
                                        onChanged: (x) =>
                                            setState(() => _splitCompareX = x),
                                      )
                                    : null),
                          );

                          if (canZoomPan) {
                            photoView = GestureDetector(
                              onDoubleTap: _toggleDoubleTapZoom,
                              child: InteractiveViewer(
                                transformationController: _zoomController,
                                minScale: 1.0,
                                maxScale: 5.0,
                                panEnabled: isZoomed,
                                scaleEnabled: true,
                                child: photoView,
                              ),
                            );
                          }
                          return photoView;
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
                                    ? Symbols.brush_rounded
                                    : Symbols.ink_eraser_rounded,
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

                    // Top-right: Zoom indicator pill when zoomed in (> 1.03x)
                    if (isZoomed)
                      Positioned(
                        top: 8,
                        right: 8,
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
                              border: Border.all(color: scheme.primary),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Symbols.zoom_in_rounded,
                                  size: 13,
                                  color: scheme.primary,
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
                                    ? Symbols.grid_off_rounded
                                    : Symbols.grid_on_rounded,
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

                    // Bottom-center: Swipe photo switcher pill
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
                                      ? () => _animateToPage(_currentIndex + 1)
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
                    Positioned(
                      bottom: 8,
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
                                  ? scheme.primary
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
                                    ? scheme.primary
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

            // Bottom 40%: Elevated Full-Width Vertical Precision Control Deck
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
                          color: scheme.surfaceContainerLow,
                          border: Border(
                            top: BorderSide(
                              color:
                                  scheme.outlineVariant.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                        child: SingleChildScrollView(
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
    if (tab == EditorToolTab.crop) {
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
        aiEngineLabel: _segmentationEngineLabel,
        cloudBusy: _runningCloudBg,
        onRunCloudAiCutout:
            photo.isAsset ? null : () => _runCloudBgCutout(photo),
        onToggleBrushMode: (active) {
          if (active) _resetZoom();
          setState(() => _brushModeActive = active);
        },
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
      EditorToolTab.lensBlur => LensBlurPanel(usedMlKitMask: _usedMlKitMask),
      EditorToolTab.crop => CropPanel(
          photo: photo,
          imageWidth: _proxy?.previewImage.width ?? photo.width,
          imageHeight: _proxy?.previewImage.height ?? photo.height,
          detectedFaces: _detectedFaces,
          histogramRgba96: _proxy?.histogramRgba,
        ),
      EditorToolTab.retouch => const RetouchPanel(),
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
      EditorToolTab.presets => PresetsPanel(
          photo: photo,
          sceneAnalysis: _sceneAnalysis,
        ),
    };
  }
}

/// Interactive draggable vertical Split-Screen Before/After curtain over live GPU canvas.
class _SplitBeforeAfterOverlay extends StatelessWidget {
  const _SplitBeforeAfterOverlay({
    required this.splitX,
    required this.beforeLabel,
    required this.afterLabel,
    required this.onDragStart,
    required this.onDragEnd,
    required this.onChanged,
  });

  final double splitX;
  final String beforeLabel;
  final String afterLabel;
  final VoidCallback onDragStart;
  final VoidCallback onDragEnd;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final lineX = (splitX.clamp(0.06, 0.94) * w);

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
                    color: Colors.white.withValues(alpha: 0.92),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Corner micro labels
            Positioned(
              top: 8,
              left: 8,
              child: IgnorePointer(child: _SplitTag(beforeLabel)),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IgnorePointer(child: _SplitTag(afterLabel)),
            ),
            // Wide ergonomic touch hit-zone along the divider bar
            Positioned(
              left: (lineX - 24).clamp(0.0, w - 48),
              top: 0,
              bottom: 0,
              width: 48,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) => onDragStart(),
                onHorizontalDragUpdate: (d) {
                  final next = (splitX + d.delta.dx / w).clamp(0.06, 0.94);
                  onChanged(next);
                },
                onHorizontalDragEnd: (_) => onDragEnd(),
                onHorizontalDragCancel: onDragEnd,
                child: Center(
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C0E16).withValues(alpha: 0.88),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.4),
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
            // Center vertical guide reference
            SizedBox(width: w, height: h),
          ],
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

class _AiTextEditSheet extends StatefulWidget {
  const _AiTextEditSheet({
    required this.title,
    required this.currentConfig,
    required this.geminiApiKey,
  });

  final String title;
  final EditConfig currentConfig;
  final String geminiApiKey;

  @override
  State<_AiTextEditSheet> createState() => _AiTextEditSheetState();
}

class _AiTextEditSheetState extends State<_AiTextEditSheet> {
  final TextEditingController _ctrl = TextEditingController();
  bool _running = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit([String? overrideText]) async {
    final text = (overrideText ?? _ctrl.text).trim();
    if (text.isEmpty || _running) return;
    setState(() => _running = true);
    final res = await FremAiTextEditService.applyPrompt(
      prompt: text,
      current: widget.currentConfig,
      geminiApiKey: widget.geminiApiKey,
    );
    if (!mounted) return;
    Navigator.of(context).pop(res);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasCloud = widget.geminiApiKey.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Symbols.auto_awesome_rounded,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(FremRadius.full),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Text(
                      hasCloud ? 'Cloud Gemini' : 'AI Offline',
                      style: FremTypography.mono(
                        fontSize: 10,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _ctrl,
                autofocus: true,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Contoh: buat lebih hangat seperti senja & tajam',
                  suffixIcon: _running
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          icon: const Icon(Symbols.send_rounded, size: 19),
                          onPressed: _submit,
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in FremAiTextEditService.quickSuggestionsId)
                    ActionChip(
                      label: Text(
                        s,
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(fontSize: 11),
                      ),
                      onPressed: _running ? null : () => _submit(s),
                    ),
                ],
              ),
            ],
          ),
        ),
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
