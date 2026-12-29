import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../app/theme/frem_typography.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/l10n/frem_l10n_ext.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// AI Portrait Lens Blur / Bokeh panel powered by On-Device ML Kit Selfie Segmentation.
class LensBlurPanel extends ConsumerStatefulWidget {
  const LensBlurPanel({required this.usedMlKitMask, super.key});

  final bool usedMlKitMask;

  @override
  ConsumerState<LensBlurPanel> createState() => _LensBlurPanelState();
}

class _LensBlurPanelState extends ConsumerState<LensBlurPanel> {
  EditConfig? _dragStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final blur = config.lensBlur;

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
            Text(
              l10n.trTabBokeh,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(FremRadius.full),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Symbols.camera_rounded,
                    size: 12,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    blur.apertureLabel,
                    style: FremTypography.mono(
                      fontSize: 10.5,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => ctrl.update(
                config.copyWith(lensBlur: const LensBlurAdjustment()),
              ),
              child: Text(
                l10n.trReset,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
          ],
        ),
        const SizedBox(height: FremSpacing.gutterSm),
        FremSlider(
          label: l10n.trBlurIntensity,
          valueText: '${blur.amount.round()}% · ${blur.apertureLabel}',
          value: blur.amount,
          min: 0.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(lensBlur: blur.copyWith(amount: v)),
          ),
        ),
        const SizedBox(height: 10),
        FremSlider(
          label: l10n.trBokehBoost,
          valueText: '${blur.bokehBoost.round()}%',
          value: blur.bokehBoost,
          min: 0.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(lensBlur: blur.copyWith(bokehBoost: v)),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 36,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.trInvertFocus,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              Transform.scale(
                scale: 0.84,
                child: Switch(
                  value: blur.invertFocus,
                  onChanged: (v) => ctrl.update(
                    config.copyWith(lensBlur: blur.copyWith(invertFocus: v)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
