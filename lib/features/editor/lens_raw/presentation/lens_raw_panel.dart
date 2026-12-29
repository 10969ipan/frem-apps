import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../app/theme/frem_typography.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Phase 2 Geometry, Horizon & Lens Optics Correction panel (`editor_lensa_raw`).
///
/// Supports Auto-Horizon Sobel leveling, Radial Barrel/Pincushion distortion
/// strength, Lens Vignette recovery, and Lateral Chromatic Aberration removal.
class LensRawPanel extends ConsumerStatefulWidget {
  const LensRawPanel({
    required this.lensModel,
    required this.onAutoHorizon,
    required this.onHorizonDragChanged,
    super.key,
  });

  final String lensModel;
  final VoidCallback onAutoHorizon;
  final ValueChanged<bool> onHorizonDragChanged;

  @override
  ConsumerState<LensRawPanel> createState() => _LensRawPanelState();
}

class _LensRawPanelState extends ConsumerState<LensRawPanel> {
  EditConfig? _dragStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final lens = config.lens;
    final deg = lens.horizonDegrees;

    void beginDrag() => _dragStart = config;
    void endDrag() {
      if (_dragStart != null) {
        ctrl.pushUndoSnapshot(_dragStart!);
        _dragStart = null;
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.geometryAndLens,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(
                    widget.lensModel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FremTypography.mono(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(FremRadius.full),
              onTap: widget.onAutoHorizon,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.screen_rotation_alt_rounded,
                      size: 13,
                      color: scheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      l10n.autoCenterRotate,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: FremSpacing.gutterXs),
        FremSlider(
          compact: true,
          label: l10n.horizonRotation,
          valueText: deg.abs() < 0.05
              ? '0.0° · ${l10n.straightLabel}'
              : '${deg > 0 ? '+' : ''}${deg.toStringAsFixed(1)}°',
          value: deg,
          min: -45.0,
          max: 45.0,
          onChangeStart: (_) {
            beginDrag();
            widget.onHorizonDragChanged(true);
          },
          onChangeEnd: (_) {
            widget.onHorizonDragChanged(false);
            endDrag();
          },
          onChanged: (v) => ctrl.preview(
            config.copyWith(lens: lens.copyWith(horizonDegrees: v)),
          ),
        ),
        const SizedBox(height: 2),
        _OpticsSwitchRow(
          label: l10n.lensDistortionFix,
          value: lens.lensDistortionEnabled,
          onChanged: (v) => ctrl.update(
            config.copyWith(lens: lens.copyWith(lensDistortionEnabled: v)),
          ),
        ),
        if (lens.lensDistortionEnabled)
          FremSlider(
            compact: true,
            label: 'Kekuatan Distorsi',
            valueText:
                '${lens.distortionStrength >= 0 ? '+' : ''}${lens.distortionStrength.round()}',
            value: lens.distortionStrength,
            min: -50.0,
            max: 50.0,
            onChangeStart: (_) => beginDrag(),
            onChangeEnd: (_) => endDrag(),
            onChanged: (v) => ctrl.preview(
              config.copyWith(lens: lens.copyWith(distortionStrength: v)),
            ),
          ),
        FremSlider(
          compact: true,
          label: 'Vignette Lensa',
          valueText:
              '${lens.vignetteCorrection >= 0 ? '+' : ''}${lens.vignetteCorrection.round()}',
          value: lens.vignetteCorrection,
          min: -100.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(lens: lens.copyWith(vignetteCorrection: v)),
          ),
        ),
        _OpticsSwitchRow(
          label: l10n.chromaticAberrationFix,
          value: lens.chromaticAberrationFix,
          onChanged: (v) => ctrl.update(
            config.copyWith(lens: lens.copyWith(chromaticAberrationFix: v)),
          ),
        ),
      ],
    );
  }
}

class _OpticsSwitchRow extends StatelessWidget {
  const _OpticsSwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.labelMedium),
          ),
          Transform.scale(
            scale: 0.84,
            child: Switch(value: value, onChanged: onChanged),
          ),
        ],
      ),
    );
  }
}
