import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../app/theme/frem_typography.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Geometry, Horizon & Lens Optics Correction panel (`editor_lensa_raw`).
class LensRawPanel extends ConsumerStatefulWidget {
  const LensRawPanel({
    required this.lensModel,
    required this.onHorizonDragChanged,
    super.key,
  });

  final String lensModel;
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
    final deg = config.lens.horizonDegrees;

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
                    style: FremTypography.mono(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(FremRadius.full),
              onTap: () => ctrl.update(
                config.copyWith(
                  lens: config.lens.copyWith(horizonDegrees: 0.0),
                ),
              ),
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
            _dragStart = config;
            widget.onHorizonDragChanged(true);
          },
          onChangeEnd: (_) {
            widget.onHorizonDragChanged(false);
            if (_dragStart != null) {
              ctrl.pushUndoSnapshot(_dragStart!);
              _dragStart = null;
            }
          },
          onChanged: (v) => ctrl.preview(
            config.copyWith(lens: config.lens.copyWith(horizonDegrees: v)),
          ),
        ),
        const SizedBox(height: 4),
        _OpticsSwitchRow(
          label: l10n.lensDistortionFix,
          value: config.lens.lensDistortionEnabled,
          onChanged: (v) => ctrl.update(
            config.copyWith(
              lens: config.lens.copyWith(lensDistortionEnabled: v),
            ),
          ),
        ),
        _OpticsSwitchRow(
          label: l10n.chromaticAberrationFix,
          value: config.lens.chromaticAberrationFix,
          onChanged: (v) => ctrl.update(
            config.copyWith(
              lens: config.lens.copyWith(chromaticAberrationFix: v),
            ),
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
      height: 36,
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.labelMedium),
          ),
          Transform.scale(
            scale: 0.85,
            child: Switch(value: value, onChanged: onChanged),
          ),
        ],
      ),
    );
  }
}
