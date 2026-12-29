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
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../background_removal/presentation/background_removal_panel.dart';
import '../color_hsl/presentation/color_hsl_panel.dart';
import '../lens_raw/presentation/lens_raw_panel.dart';
import '../light_curve/presentation/light_curve_panel.dart';
import '../masking/presentation/masking_panel.dart';
import '../presets/presentation/presets_panel.dart';
import '../widgets/live_histogram_overlay.dart';

enum EditorToolTab { light, color, masking, lens, presets }

/// Focused Edge-to-Edge Studio Editor (`workspace_editor_utama` & `workspace_editor_mode_terang`).
class EditorWorkspaceScreen extends ConsumerStatefulWidget {
  const EditorWorkspaceScreen({required this.photoId, super.key});

  final String photoId;

  @override
  ConsumerState<EditorWorkspaceScreen> createState() =>
      _EditorWorkspaceScreenState();
}

class _EditorWorkspaceScreenState extends ConsumerState<EditorWorkspaceScreen> {
  EditorToolTab _activeTab = EditorToolTab.presets;
  bool _showBackgroundRemoval = false;
  bool _showHistogram = true;
  bool _draggingHorizon = false;
  DecodedPhotoProxy? _proxy;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initSession());
  }

  Future<void> _initSession() async {
    final library = ref.read(photoLibraryProvider);
    final photo = library.photoById(widget.photoId);
    final savedConfig = library.configFor(photo.id);
    ref.read(editHistoryProvider.notifier).loadSession(photo.id, savedConfig);

    try {
      final proxy = await ref.read(photoProxyLoaderProvider).load(photo);
      if (mounted) {
        setState(() => _proxy = proxy);
      }
    } catch (_) {
      // Safe fallback if asset loading fails in isolated widget test
    }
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final history = ref.watch(editHistoryProvider);
    final historyCtrl = ref.read(editHistoryProvider.notifier);
    final library = ref.watch(photoLibraryProvider);
    final photo = library.photoById(widget.photoId);

    final HistogramData liveHistogram = _proxy != null && _showHistogram
        ? HistogramAnalyzer.computeFromRgbaProxy(
            _proxy!.histogramRgba,
            history.current,
          )
        : HistogramData.empty;

    return PopScope(
      onPopInvokedWithResult: (_, _) => _syncToLibrary(),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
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
              Text(
                l10n.appName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (photo.isRaw) ...[
                const SizedBox(width: FremSpacing.gutterXs),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
              icon: const Icon(Icons.undo_rounded, size: 20),
              onPressed: history.canUndo ? historyCtrl.undo : null,
            ),
            IconButton(
              tooltip: 'Redo',
              icon: const Icon(Icons.redo_rounded, size: 20),
              onPressed: history.canRedo ? historyCtrl.redo : null,
            ),
            IconButton(
              tooltip: 'Live Histogram',
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _showHistogram
                      ? scheme.surfaceContainerHigh
                      : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.show_chart_rounded,
                  size: 18,
                  color: _showHistogram
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
              ),
              onPressed: () => setState(() => _showHistogram = !_showHistogram),
            ),
            Padding(
              padding: const EdgeInsets.only(right: FremSpacing.gutterSm),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 34),
                ),
                onPressed: () {
                  _syncToLibrary();
                  context.push('/export/${photo.id}');
                },
                icon: const Icon(Icons.upload_rounded, size: 15),
                label: Text(l10n.exportAction),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            // Central Matte Studio Stage + GPU Shader Canvas
            Expanded(
              child: Container(
                color: scheme.surfaceContainerLowest,
                padding: const EdgeInsets.all(FremSpacing.pageMargin),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FremGpuPhotoView(
                      image: _proxy?.previewImage,
                      config: history.current,
                      borderRadius: FremRadius.lg,
                      showHorizonGrid: _draggingHorizon,
                    ),
                    // Top-right Live RGB Histogram Overlay
                    if (_showHistogram)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: LiveHistogramOverlay(
                          histogram: liveHistogram,
                          iso: photo.iso,
                          aperture: photo.aperture,
                        ),
                      ),
                    // Bottom-right Before / After Pill
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: GestureDetector(
                        onTap: () => historyCtrl.preview(
                          history.current.copyWith(
                            showOriginal: !history.current.showOriginal,
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C0E16)
                                .withValues(alpha: 0.78),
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
                    _buildActivePanel(photo),
                    const SizedBox(height: FremSpacing.gutterSm),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(FremRadius.xl),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _ToolTabButton(
                            icon: Icons.wb_sunny_outlined,
                            label: l10n.tabLight,
                            selected: _activeTab == EditorToolTab.light,
                            onTap: () => setState(() {
                              _showBackgroundRemoval = false;
                              _activeTab = EditorToolTab.light;
                            }),
                          ),
                          _ToolTabButton(
                            icon: Icons.palette_outlined,
                            label: l10n.tabColor,
                            selected: _activeTab == EditorToolTab.color,
                            onTap: () => setState(() {
                              _showBackgroundRemoval = false;
                              _activeTab = EditorToolTab.color;
                            }),
                          ),
                          _ToolTabButton(
                            icon: Icons.layers_outlined,
                            label: l10n.tabMasking,
                            selected: _activeTab == EditorToolTab.masking,
                            onTap: () => setState(() {
                              _showBackgroundRemoval = false;
                              _activeTab = EditorToolTab.masking;
                            }),
                          ),
                          _ToolTabButton(
                            icon: Icons.camera_outlined,
                            label: l10n.tabLens,
                            selected: _activeTab == EditorToolTab.lens,
                            onTap: () => setState(() {
                              _showBackgroundRemoval = false;
                              _activeTab = EditorToolTab.lens;
                            }),
                          ),
                          _ToolTabButton(
                            icon: Icons.style_outlined,
                            label: l10n.tabPreset,
                            selected: _activeTab == EditorToolTab.presets,
                            onTap: () => setState(() {
                              _showBackgroundRemoval = false;
                              _activeTab = EditorToolTab.presets;
                            }),
                          ),
                        ],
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
        onClose: () => setState(() => _showBackgroundRemoval = false),
      );
    }

    return switch (_activeTab) {
      EditorToolTab.light => LightCurvePanel(onAutoLight: _runAutoLight),
      EditorToolTab.color => const ColorHslPanel(),
      EditorToolTab.masking => MaskingPanel(
          onOpenBackgroundRemoval: () =>
              setState(() => _showBackgroundRemoval = true),
        ),
      EditorToolTab.lens => LensRawPanel(
          lensModel: photo.lensModel,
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
