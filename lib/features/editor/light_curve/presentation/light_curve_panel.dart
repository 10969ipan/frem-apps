import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';
import 'tone_curve_editor.dart';

/// Light & RGB Tone Curve panel (`editor_cahaya_kurva`).
class LightCurvePanel extends ConsumerStatefulWidget {
  const LightCurvePanel({
    this.basic = false,
    required this.onAutoLight,
    super.key,
  });

  final bool basic;
  final VoidCallback onAutoLight;

  @override
  ConsumerState<LightCurvePanel> createState() => _LightCurvePanelState();
}

class _LightCurvePanelState extends ConsumerState<LightCurvePanel> {
  bool _curveMode = false;
  ToneCurveChannel _curveChannel = ToneCurveChannel.rgb;
  EditConfig? _dragStartSnapshot;

  String _signedInt(double v) {
    final n = v.round();
    return n > 0 ? '+$n' : '$n';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);

    void beginDrag() => _dragStartSnapshot = config;
    void endDrag() {
      if (_dragStartSnapshot != null) {
        ctrl.pushUndoSnapshot(_dragStartSnapshot!);
        _dragStartSnapshot = null;
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Mode switcher (Slider | Kurva RGB) + Auto + Reset
        Row(
          children: [
            if (widget.basic)
              Text(l10n.tabLight)
            else
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.base),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniTab(
                      label: l10n.sliderMode,
                      selected: !_curveMode,
                      onTap: () => setState(() => _curveMode = false),
                    ),
                    _MiniTab(
                      label: l10n.rgbCurveMode,
                      selected: _curveMode,
                      onTap: () => setState(() => _curveMode = true),
                    ),
                  ],
                ),
              ),
            const Spacer(),
            InkWell(
              borderRadius: BorderRadius.circular(FremRadius.full),
              onTap: widget.onAutoLight,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Symbols.auto_fix_high_rounded,
                      size: 13,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      l10n.autoLabel,
                      style: Theme.of(
                        context,
                      ).textTheme.labelSmall?.copyWith(color: scheme.onSurface),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => ctrl.update(
                config.copyWith(
                  light: widget.basic
                      ? config.light.copyWith(
                          exposureEv: 0,
                          contrast: 0,
                          highlights: 0,
                          shadows: 0,
                        )
                      : const LightAdjustment(),
                ),
              ),
              child: Text(
                l10n.resetLabel,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: FremSpacing.gutterSm),

        if (!widget.basic && _curveMode)
          ToneCurveEditor(
            channel: _curveChannel,
            points: config.light.pointsForChannel(_curveChannel),
            onChannelChanged: (ch) => setState(() => _curveChannel = ch),
            onDragStart: () => ctrl.pushUndoSnapshot(config),
            onPointsChanged: (pts) => ctrl.preview(
              config.copyWith(
                light: config.light.withChannelPoints(_curveChannel, pts),
              ),
            ),
          )
        else ...[
          FremSlider(
            label: l10n.exposureLabel,
            valueText:
                '${config.light.exposureEv >= 0 ? '+' : ''}${config.light.exposureEv.toStringAsFixed(2)} EV',
            value: config.light.exposureEv,
            min: -3.0,
            max: 3.0,
            onChangeStart: (_) => beginDrag(),
            onChangeEnd: (_) => endDrag(),
            onChanged: (v) => ctrl.preview(
              config.copyWith(light: config.light.copyWith(exposureEv: v)),
            ),
          ),
          const SizedBox(height: 8),
          FremSlider(
            label: l10n.contrastLabel,
            valueText: _signedInt(config.light.contrast),
            value: config.light.contrast,
            min: -100,
            max: 100,
            onChangeStart: (_) => beginDrag(),
            onChangeEnd: (_) => endDrag(),
            onChanged: (v) => ctrl.preview(
              config.copyWith(light: config.light.copyWith(contrast: v)),
            ),
          ),
          const SizedBox(height: 8),
          FremSlider(
            label: l10n.highlightsLabel,
            valueText: _signedInt(config.light.highlights),
            value: config.light.highlights,
            min: -100,
            max: 100,
            onChangeStart: (_) => beginDrag(),
            onChangeEnd: (_) => endDrag(),
            onChanged: (v) => ctrl.preview(
              config.copyWith(light: config.light.copyWith(highlights: v)),
            ),
          ),
          const SizedBox(height: 8),
          FremSlider(
            label: l10n.shadowsLabel,
            valueText: _signedInt(config.light.shadows),
            value: config.light.shadows,
            min: -100,
            max: 100,
            onChangeStart: (_) => beginDrag(),
            onChangeEnd: (_) => endDrag(),
            onChanged: (v) => ctrl.preview(
              config.copyWith(light: config.light.copyWith(shadows: v)),
            ),
          ),
        ],
      ],
    );
  }
}

class _MiniTab extends StatelessWidget {
  const _MiniTab({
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? scheme.surfaceContainerHighest : Colors.transparent,
          borderRadius: BorderRadius.circular(FremRadius.sm + 2),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
