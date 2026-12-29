import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../app/theme/frem_typography.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// AI Background Removal panel (`editor_hapus_latar`) with live subject
/// segmentation, edge refinement toggle, and interactive finger brush painting.
class BackgroundRemovalPanel extends ConsumerStatefulWidget {
  const BackgroundRemovalPanel({
    required this.brushModeActive,
    required this.brushRestoreMode,
    required this.brushSize,
    required this.onToggleBrushMode,
    required this.onToggleRestoreErase,
    required this.onBrushSizeChanged,
    required this.onClose,
    super.key,
  });

  final bool brushModeActive;
  final bool brushRestoreMode;
  final double brushSize;
  final ValueChanged<bool> onToggleBrushMode;
  final ValueChanged<bool> onToggleRestoreErase;
  final ValueChanged<double> onBrushSizeChanged;
  final VoidCallback onClose;

  @override
  ConsumerState<BackgroundRemovalPanel> createState() =>
      _BackgroundRemovalPanelState();
}

class _BackgroundRemovalPanelState
    extends ConsumerState<BackgroundRemovalPanel> {
  EditConfig? _dragStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final bg = config.backgroundRemoval;

    final modes = [
      (mode: BackgroundReplacementMode.transparent, label: l10n.bgTransparent),
      (mode: BackgroundReplacementMode.black, label: l10n.bgBlack),
      (mode: BackgroundReplacementMode.white, label: l10n.bgWhite),
      (mode: BackgroundReplacementMode.blur, label: l10n.bgBlur),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: widget.onClose,
              child: const Icon(Icons.chevron_left_rounded, size: 20),
            ),
            const SizedBox(width: 4),
            Text(
              'Hapus Latar Otomatis',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(width: 6),
            Text(
              'AI',
              style: FremTypography.mono(fontSize: 11, color: scheme.primary),
            ),
            const Spacer(),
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
        Row(
          children: [
            for (var i = 0; i < modes.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: GestureDetector(
                  onTap: () => ctrl.update(
                    config.copyWith(
                      backgroundRemoval: bg.copyWith(mode: modes[i].mode),
                    ),
                  ),
                  child: AnimatedContainer(
                    duration: FremMotion.stateChange,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: bg.mode == modes[i].mode
                          ? scheme.primaryContainer
                          : scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(FremRadius.full),
                      border: Border.all(
                        color: bg.mode == modes[i].mode
                            ? scheme.primaryContainer
                            : scheme.outlineVariant,
                      ),
                    ),
                    child: Text(
                      modes[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: bg.mode == modes[i].mode
                                ? scheme.onPrimaryContainer
                                : scheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: FremSpacing.gutterXs),
        Row(
          children: [
            Expanded(
              child: _RefineActionBtn(
                icon: Icons.auto_fix_high_rounded,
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
                icon: Icons.brush_outlined,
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
