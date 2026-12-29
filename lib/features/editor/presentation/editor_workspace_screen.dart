import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import '../background_removal/presentation/background_removal_panel.dart';
import '../color_hsl/presentation/color_hsl_panel.dart';
import '../crop/presentation/crop_overlay.dart';
import '../crop/presentation/crop_panel.dart';
import '../lens_raw/presentation/lens_raw_panel.dart';
import '../light_curve/presentation/light_curve_panel.dart';
import '../masking/presentation/masking_panel.dart';
import '../presets/presentation/presets_panel.dart';
import '../retouch/presentation/retouch_panel.dart';
import '../widgets/live_histogram_overlay.dart';

enum EditorToolTab { light, color, crop, retouch, masking, lens, presets }

/// Focused Edge-to-Edge Studio Editor (`workspace_editor_utama` & `workspace_editor_mode_terang`).
class EditorWorkspaceScreen extends ConsumerStatefulWidget {
  const EditorWorkspaceScreen({
    required this.photoId,
    this.initialTab,
    this.autoLight = false,
    super.key,
  });

  final String photoId;
  final String? initialTab;
  final bool autoLight;

  @override
  ConsumerState<EditorWorkspaceScreen> createState() =>
      _EditorWorkspaceScreenState();
}

class _EditorWorkspaceScreenState extends ConsumerState<EditorWorkspaceScreen> {
  late EditorToolTab _activeTab;
  bool _showBackgroundRemoval = false;
  bool _showHistogram = true;
  bool _draggingHorizon = false;
  late EditorGridMode _gridMode;
  bool _brushModeActive = false;
  bool _brushRestoreMode = true;
  double _brushSize = 0.07;

  DecodedPhotoProxy? _proxy;
  Uint8List? _baseSubjectMatte;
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
      'crop' => EditorToolTab.crop,
      'retouch' => EditorToolTab.retouch,
      'masking' => EditorToolTab.masking,
      'lens' => EditorToolTab.lens,
      _ => EditorToolTab.presets,
    };
    WidgetsBinding.instance.addPostFrameCallback((_) => _initSession());
  }

  @override
  void dispose() {
    _subjectMaskImage?.dispose();
    super.dispose();
  }

  Future<void> _initSession() async {
    final library = ref.read(photoLibraryProvider);
    final photo = library.photoById(widget.photoId);
    if (photo == null) return;
    final savedConfig = library.configFor(photo.id);
    ref.read(editHistoryProvider.notifier).loadSession(photo.id, savedConfig);

    try {
      final proxy = await ref.read(photoProxyLoaderProvider).load(photo);
      if (!mounted) return;
      final baseMatte = SubjectMaskEngine.computeBaseMatte(proxy.maskProxyRgba);
      setState(() {
        _proxy = proxy;
        _baseSubjectMatte = baseMatte;
        _lastHistConfig = null;
      });
      await _rebuildMaskTexture(savedConfig.backgroundRemoval.brushStrokes);
      if (widget.autoLight && mounted) {
        _runAutoLight();
      }
    } catch (_) {}
  }

  Future<void> _rebuildMaskTexture(List<MaskBrushStroke> strokes) async {
    final base = _baseSubjectMatte;
    if (base == null) return;
    _lastRenderedStrokeCount = strokes.length;
    final composed = SubjectMaskEngine.applyBrushStrokes(base, strokes);
    final nextImage = await SubjectMaskEngine.matteToUiImage(composed);
    if (!mounted) {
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

  void _syncToLibrary() {
    final prefs = ref.read(appPreferencesProvider);
    final history = ref.read(editHistoryProvider);
    ref.read(photoLibraryProvider.notifier).savePhotoConfig(
          widget.photoId,
          history.current,
          persist: prefs.autoSaveEditHistory,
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final history = ref.watch(editHistoryProvider);
    final historyCtrl = ref.read(editHistoryProvider.notifier);
    final library = ref.watch(photoLibraryProvider);
    final photo = library.photoById(widget.photoId);
    if (photo == null) {
      return Scaffold(
        appBar: AppBar(title: const FremLogo(height: 18)),
        body: Center(
          child: FilledButton(
            onPressed: () => context.go('/home'),
            child: const Text('Kembali ke Beranda'),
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

    final brushPaintingActive =
        _activeTab == EditorToolTab.masking && _showBackgroundRemoval && _brushModeActive;

    return PopScope(
      onPopInvokedWithResult: (_, _) => _syncToLibrary(),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
            onPressed: () {
              _syncToLibrary();
              context.pop();
            },
          ),
          titleSpacing: 0,
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FremLogo(height: 18),
              if (photo.isRaw) ...[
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
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: const Icon(Icons.undo_rounded, size: 19),
              onPressed: history.canUndo ? historyCtrl.undo : null,
            ),
            IconButton(
              tooltip: 'Redo',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: const Icon(Icons.redo_rounded, size: 19),
              onPressed: history.canRedo ? historyCtrl.redo : null,
            ),
            IconButton(
              tooltip: 'Live Histogram',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: _showHistogram
                      ? scheme.surfaceContainerHigh
                      : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.show_chart_rounded,
                  size: 17,
                  color: _showHistogram
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
              ),
              onPressed: () => setState(() => _showHistogram = !_showHistogram),
            ),
            IconButton(
              tooltip: 'Bagikan',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: const Icon(Icons.share_outlined, size: 18),
              onPressed: () {
                _syncToLibrary();
                FremShareService.showPhotoShareSheet(
                  context: context,
                  photo: photo,
                  config: history.current,
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, right: FremSpacing.gutterSm),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  _syncToLibrary();
                  context.push('/export/${photo.id}');
                },
                icon: const Icon(Icons.upload_rounded, size: 14),
                label: Text(l10n.exportAction),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Container(
                color: scheme.surfaceContainerLowest,
                padding: const EdgeInsets.all(FremSpacing.gutterSm),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FremGpuPhotoView(
                      image: _proxy?.previewImage,
                      subjectMaskImage: _subjectMaskImage,
                      config: history.current,
                      borderRadius: FremRadius.lg,
                      applyCrop: _activeTab != EditorToolTab.crop,
                      gridMode: _gridMode,
                      showHorizonGrid: _draggingHorizon,
                      brushActive: brushPaintingActive,
                      brushSizeNormalized: _brushSize,
                      onBrushStroke: _handleBrushStroke,
                      overlay: _activeTab == EditorToolTab.crop &&
                              _proxy?.previewImage != null
                          ? CropOverlay(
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
                            )
                          : null,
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
                            borderRadius: BorderRadius.circular(FremRadius.full),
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
                    if (_showHistogram)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: LiveHistogramOverlay(
                          histogram: _cachedHistogram,
                          iso: photo.iso,
                          aperture: photo.aperture,
                        ),
                      ),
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
                            vertical: 6,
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
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C0E16)
                                .withValues(alpha: 0.80),
                            borderRadius: BorderRadius.circular(FremRadius.full),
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

            // Bottom Docked Precision Control Deck
            Container(
              padding: const EdgeInsets.fromLTRB(
                FremSpacing.pageMargin,
                FremSpacing.gutterSm,
                FremSpacing.pageMargin,
                FremSpacing.gutterXs,
              ),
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
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 245),
                      child: SingleChildScrollView(
                        child: _buildActivePanel(photo),
                      ),
                    ),
                    const SizedBox(height: FremSpacing.gutterSm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(FremRadius.xl),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _ToolTabButton(
                              icon: Icons.wb_sunny_outlined,
                              label: l10n.tabLight,
                              selected: _activeTab == EditorToolTab.light,
                              onTap: () => setState(() {
                                _showBackgroundRemoval = false;
                                _brushModeActive = false;
                                _activeTab = EditorToolTab.light;
                              }),
                            ),
                            _ToolTabButton(
                              icon: Icons.palette_outlined,
                              label: l10n.tabColor,
                              selected: _activeTab == EditorToolTab.color,
                              onTap: () => setState(() {
                                _showBackgroundRemoval = false;
                                _brushModeActive = false;
                                _activeTab = EditorToolTab.color;
                              }),
                            ),
                            _ToolTabButton(
                              icon: Icons.crop_rounded,
                              label: l10n.trTabCrop,
                              selected: _activeTab == EditorToolTab.crop,
                              onTap: () => setState(() {
                                _showBackgroundRemoval = false;
                                _brushModeActive = false;
                                _activeTab = EditorToolTab.crop;
                              }),
                            ),
                            _ToolTabButton(
                              icon: Icons.face_retouching_natural_outlined,
                              label: l10n.trTabRetouch,
                              selected: _activeTab == EditorToolTab.retouch,
                              onTap: () => setState(() {
                                _showBackgroundRemoval = false;
                                _brushModeActive = false;
                                _activeTab = EditorToolTab.retouch;
                              }),
                            ),
                            _ToolTabButton(
                              icon: Icons.layers_outlined,
                              label: l10n.tabMasking,
                              selected: _activeTab == EditorToolTab.masking,
                              onTap: () => setState(() {
                                _showBackgroundRemoval = false;
                                _brushModeActive = false;
                                _activeTab = EditorToolTab.masking;
                              }),
                            ),
                            _ToolTabButton(
                              icon: Icons.camera_outlined,
                              label: l10n.tabLens,
                              selected: _activeTab == EditorToolTab.lens,
                              onTap: () => setState(() {
                                _showBackgroundRemoval = false;
                                _brushModeActive = false;
                                _activeTab = EditorToolTab.lens;
                              }),
                            ),
                            _ToolTabButton(
                              icon: Icons.style_outlined,
                              label: l10n.tabPreset,
                              selected: _activeTab == EditorToolTab.presets,
                              onTap: () => setState(() {
                                _showBackgroundRemoval = false;
                                _brushModeActive = false;
                                _activeTab = EditorToolTab.presets;
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
      EditorToolTab.crop => CropPanel(
          photo: photo,
          imageWidth: _proxy?.previewImage.width ?? photo.width,
          imageHeight: _proxy?.previewImage.height ?? photo.height,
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
      EditorToolTab.presets => PresetsPanel(photo: photo),
    };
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
      borderRadius: BorderRadius.circular(FremRadius.lg),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(fontSize: 11, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
