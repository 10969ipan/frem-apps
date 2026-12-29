import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/l10n/frem_l10n_ext.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Effects studio panel (`Efek`) with full-width single-column vertical sliders:
/// Texture (`Tekstur`), Clarity (`Kejernihan`), Dehaze (`Efek Kabut`),
/// Vignette, Film Grain (`Grain`), and Highlight Glow (`Sinar`).
class EffectsPanel extends ConsumerStatefulWidget {
  const EffectsPanel({super.key});

  @override
  ConsumerState<EffectsPanel> createState() => _EffectsPanelState();
}

class _EffectsPanelState extends ConsumerState<EffectsPanel> {
  EditConfig? _dragStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final fx = config.effects;

    void beginDrag() => _dragStart = config;
    void endDrag() {
      if (_dragStart != null) {
        ctrl.pushUndoSnapshot(_dragStart!);
        _dragStart = null;
      }
    }

    String signedInt(double v) => '${v > 0 ? '+' : ''}${v.round()}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              l10n.trTabEffects,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => ctrl.update(
                config.copyWith(effects: const EffectsAdjustment()),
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
          label: l10n.trTexture,
          valueText: signedInt(fx.texture),
          value: fx.texture,
          min: -100.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(effects: fx.copyWith(texture: v)),
          ),
        ),
        const SizedBox(height: 8),
        FremSlider(
          label: l10n.trClarity,
          valueText: signedInt(fx.clarity),
          value: fx.clarity,
          min: -100.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(effects: fx.copyWith(clarity: v)),
          ),
        ),
        const SizedBox(height: 8),
        FremSlider(
          label: l10n.trDehaze,
          valueText: signedInt(fx.dehaze),
          value: fx.dehaze,
          min: -100.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(effects: fx.copyWith(dehaze: v)),
          ),
        ),
        const SizedBox(height: 8),
        FremSlider(
          label: l10n.trVignette,
          valueText: signedInt(fx.vignette),
          value: fx.vignette,
          min: -100.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(effects: fx.copyWith(vignette: v)),
          ),
        ),
        const SizedBox(height: 8),
        FremSlider(
          label: l10n.trGrain,
          valueText: '${fx.grain.round()}%',
          value: fx.grain,
          min: 0.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(effects: fx.copyWith(grain: v)),
          ),
        ),
        const SizedBox(height: 8),
        FremSlider(
          label: l10n.trGlow,
          valueText: '${fx.glow.round()}%',
          value: fx.glow,
          min: 0.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(effects: fx.copyWith(glow: v)),
          ),
        ),
      ],
    );
  }
}
