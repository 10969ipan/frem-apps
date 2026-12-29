import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../app/theme/frem_typography.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Smooth Background Removal panel (`editor_hapus_latar`) with custom background
/// color swatches (including pasfoto blue/red, studio neutral, and custom HSV picker),
/// edge refinement, and interactive `Pulihkan Area` brush painting.
class BackgroundRemovalPanel extends ConsumerStatefulWidget {
  const BackgroundRemovalPanel({
    required this.brushModeActive,
    required this.brushRestoreMode,
    required this.brushSize,
    required this.onToggleBrushMode,
    required this.onToggleRestoreErase,
    required this.onBrushSizeChanged,
    required this.onClose,
    this.aiEngineLabel = 'ML Kit AI',
    this.cloudBusy = false,
    this.onRunCloudAiCutout,
    super.key,
  });

  final bool brushModeActive;
  final bool brushRestoreMode;
  final double brushSize;
  final ValueChanged<bool> onToggleBrushMode;
  final ValueChanged<bool> onToggleRestoreErase;
  final ValueChanged<double> onBrushSizeChanged;
  final VoidCallback onClose;
  final String aiEngineLabel;
  final bool cloudBusy;
  final VoidCallback? onRunCloudAiCutout;

  @override
  ConsumerState<BackgroundRemovalPanel> createState() =>
      _BackgroundRemovalPanelState();
}

class _BackgroundRemovalPanelState
    extends ConsumerState<BackgroundRemovalPanel> {
  EditConfig? _dragStart;

  static const _bgSwatches = <({String name, int argb})>[
    (name: 'Putih', argb: 0xFFFFFFFF),
    (name: 'Hitam', argb: 0xFF0A0A0A),
    (name: 'Abu', argb: 0xFF71717A),
    (name: 'Biru', argb: 0xFF2563EB),
    (name: 'Merah', argb: 0xFFDC2626),
    (name: 'Krem', argb: 0xFFF5EFE6),
    (name: 'Sage', argb: 0xFF6B9080),
    (name: 'Pastel', argb: 0xFFFDE68A),
  ];

  bool _isSolidColorMode(BackgroundReplacementMode mode) =>
      mode == BackgroundReplacementMode.color ||
      mode == BackgroundReplacementMode.black ||
      mode == BackgroundReplacementMode.white;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final bg = config.backgroundRemoval;

    final isColorMode = _isSolidColorMode(bg.mode);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: widget.onClose,
              child: const Icon(Symbols.chevron_left_rounded, size: 20),
            ),
            const SizedBox(width: 4),
            Text(
              'Hapus Latar',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                widget.aiEngineLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FremTypography.mono(fontSize: 10.5, color: scheme.primary),
              ),
            ),
            const Spacer(),
            if (widget.onRunCloudAiCutout != null) ...[
              InkWell(
                borderRadius: BorderRadius.circular(FremRadius.full),
                onTap: widget.cloudBusy ? null : widget.onRunCloudAiCutout,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(FremRadius.full),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.cloudBusy)
                        const SizedBox(
                          width: 11,
                          height: 11,
                          child: CircularProgressIndicator(strokeWidth: 1.8),
                        )
                      else
                        Icon(
                          Symbols.auto_awesome_rounded,
                          size: 12,
                          color: scheme.primary,
                        ),
                      const SizedBox(width: 4),
                      Text(
                        'Cloud HD',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            GestureDetector(
              onTap: () {
                widget.onToggleBrushMode(false);
                ctrl.update(
                  config.copyWith(
                    backgroundRemoval: const BackgroundRemovalAdjustment(),
                  ),
                );
              },
              child: Text(
                l10n.resetLabel,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
          ],
        ),
        const SizedBox(height: FremSpacing.gutterXs),

        // 3 primary modes: Transparan | Ganti Warna | Blur
        Row(
          children: [
            Expanded(
              child: _ModeTab(
                label: l10n.bgTransparent,
                selected: bg.mode == BackgroundReplacementMode.transparent,
                onTap: () => ctrl.update(
                  config.copyWith(
                    backgroundRemoval: bg.copyWith(
                      mode: BackgroundReplacementMode.transparent,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _ModeTab(
                label: 'Ganti Warna',
                selected: isColorMode,
                onTap: () => ctrl.update(
                  config.copyWith(
                    backgroundRemoval: bg.copyWith(
                      mode: BackgroundReplacementMode.color,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _ModeTab(
                label: l10n.bgBlur,
                selected: bg.mode == BackgroundReplacementMode.blur,
                onTap: () => ctrl.update(
                  config.copyWith(
                    backgroundRemoval: bg.copyWith(
                      mode: BackgroundReplacementMode.blur,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        // Color Swatch Bar (always accessible when in Ganti Warna mode)
        if (isColorMode) ...[
          const SizedBox(height: FremSpacing.gutterXs),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _bgSwatches.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                if (index == _bgSwatches.length) {
                  return GestureDetector(
                    onTap: () => _openCustomColorPicker(context, config, ctrl),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const SweepGradient(
                          colors: [
                            Color(0xFFEF4444),
                            Color(0xFFF59E0B),
                            Color(0xFF22C55E),
                            Color(0xFF3B82F6),
                            Color(0xFFA855F7),
                            Color(0xFFEF4444),
                          ],
                        ),
                        border: Border.all(
                          color: scheme.outlineVariant,
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Symbols.colorize_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                  );
                }

                final swatch = _bgSwatches[index];
                final selected = bg.resolvedBgColorValue == swatch.argb;
                return GestureDetector(
                  onTap: () => ctrl.update(
                    config.copyWith(
                      backgroundRemoval: bg.copyWith(
                        mode: BackgroundReplacementMode.color,
                        backgroundColorValue: swatch.argb,
                      ),
                    ),
                  ),
                  child: AnimatedContainer(
                    duration: FremMotion.stateChange,
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(swatch.argb),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? scheme.primary : scheme.outlineVariant,
                        width: selected ? 2.5 : 1.2,
                      ),
                    ),
                    child: selected
                        ? Icon(
                            Symbols.check_rounded,
                            size: 15,
                            color: Color(swatch.argb).computeLuminance() > 0.55
                                ? Colors.black
                                : Colors.white,
                          )
                        : null,
                  ),
                );
              },
            ),
          ),
        ],

        const SizedBox(height: FremSpacing.gutterXs),
        Row(
          children: [
            Expanded(
              child: _RefineActionBtn(
                icon: Symbols.auto_fix_high_rounded,
                label: l10n.refineEdge,
                active: bg.edgeRefineEnabled && !widget.brushModeActive,
                onTap: () {
                  widget.onToggleBrushMode(false);
                  ctrl.update(
                    config.copyWith(
                      backgroundRemoval: bg.copyWith(
                        mode: bg.mode == BackgroundReplacementMode.none
                            ? BackgroundReplacementMode.transparent
                            : bg.mode,
                        edgeRefineEnabled: !bg.edgeRefineEnabled,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _RefineActionBtn(
                icon: Symbols.brush_rounded,
                label: l10n.restoreArea,
                active: widget.brushModeActive,
                onTap: () {
                  final nextActive = !widget.brushModeActive;
                  widget.onToggleBrushMode(nextActive);
                  if (nextActive && bg.mode == BackgroundReplacementMode.none) {
                    ctrl.update(
                      config.copyWith(
                        backgroundRemoval: bg.copyWith(
                          mode: BackgroundReplacementMode.transparent,
                        ),
                      ),
                    );
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: FremSpacing.gutterXs),

        if (widget.brushModeActive) ...[
          Row(
            children: [
              _MiniBrushPill(
                label: 'Pulihkan',
                selected: widget.brushRestoreMode,
                onTap: () => widget.onToggleRestoreErase(true),
              ),
              const SizedBox(width: 6),
              _MiniBrushPill(
                label: 'Hapus',
                selected: !widget.brushRestoreMode,
                onTap: () => widget.onToggleRestoreErase(false),
              ),
              const Spacer(),
              if (bg.brushStrokes.isNotEmpty)
                GestureDetector(
                  onTap: () => ctrl.update(
                    config.copyWith(
                      backgroundRemoval:
                          bg.copyWith(brushStrokes: const <MaskBrushStroke>[]),
                    ),
                  ),
                  child: Text(
                    'Hapus Kuas',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                        ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          FremSlider(
            compact: true,
            label: 'Ukuran Kuas',
            valueText: '${(widget.brushSize * 100).round()}%',
            value: widget.brushSize,
            min: 0.03,
            max: 0.16,
            onChanged: widget.onBrushSizeChanged,
          ),
        ] else
          FremSlider(
            compact: true,
            label: l10n.edgeSmoothness,
            valueText: '${(bg.edgeSmoothness * 100).round()}%',
            value: bg.edgeSmoothness,
            min: 0.0,
            max: 1.0,
            onChangeStart: (_) => _dragStart = config,
            onChangeEnd: (_) {
              if (_dragStart != null) {
                ctrl.pushUndoSnapshot(_dragStart!);
                _dragStart = null;
              }
            },
            onChanged: (v) => ctrl.preview(
              config.copyWith(
                backgroundRemoval: bg.copyWith(
                  mode: bg.mode == BackgroundReplacementMode.none
                      ? BackgroundReplacementMode.transparent
                      : bg.mode,
                  edgeSmoothness: v,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _openCustomColorPicker(
    BuildContext context,
    EditConfig config,
    EditHistoryController ctrl,
  ) async {
    final picked = await showDialog<int>(
      context: context,
      builder: (_) => _CustomColorDialog(
        initialColor: Color(config.backgroundRemoval.resolvedBgColorValue),
      ),
    );
    if (picked == null || !mounted) return;
    ctrl.update(
      config.copyWith(
        backgroundRemoval: config.backgroundRemoval.copyWith(
          mode: BackgroundReplacementMode.color,
          backgroundColorValue: picked,
        ),
      ),
    );
  }
}

class _CustomColorDialog extends StatefulWidget {
  const _CustomColorDialog({required this.initialColor});

  final Color initialColor;

  @override
  State<_CustomColorDialog> createState() => _CustomColorDialogState();
}

class _CustomColorDialogState extends State<_CustomColorDialog> {
  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initialColor);
  }

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();
    final hex =
        '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

    return AlertDialog(
      title: const Text('Pilih Warna Latar'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 44,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(FremRadius.md),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Text(
              hex,
              style: FremTypography.mono(
                color: color.computeLuminance() > 0.55
                    ? Colors.black
                    : Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 12),
          FremSlider(
            compact: true,
            label: 'Hue',
            valueText: '${_hsv.hue.round()}°',
            value: _hsv.hue,
            min: 0,
            max: 360,
            onChanged: (v) => setState(() => _hsv = _hsv.withHue(v)),
          ),
          FremSlider(
            compact: true,
            label: 'Saturasi',
            valueText: '${(_hsv.saturation * 100).round()}%',
            value: _hsv.saturation,
            min: 0,
            max: 1,
            onChanged: (v) => setState(() => _hsv = _hsv.withSaturation(v)),
          ),
          FremSlider(
            compact: true,
            label: 'Kecerahan',
            valueText: '${(_hsv.value * 100).round()}%',
            value: _hsv.value,
            min: 0,
            max: 1,
            onChanged: (v) => setState(() => _hsv = _hsv.withValue(v)),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(color.toARGB32()),
          child: const Text('Terapkan'),
        ),
      ],
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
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
        padding: const EdgeInsets.symmetric(vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.full),
          border: Border.all(
            color: selected ? scheme.primaryContainer : scheme.outlineVariant,
          ),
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
    );
  }
}

class _MiniBrushPill extends StatelessWidget {
  const _MiniBrushPill({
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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.full),
          border: Border.all(
            color: selected ? scheme.primaryContainer : scheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}

class _RefineActionBtn extends StatelessWidget {
  const _RefineActionBtn({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.base),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? scheme.primaryContainer.withValues(alpha: 0.16)
              : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.base),
          border: Border.all(
            color: active ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: active ? scheme.onSurface : scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
