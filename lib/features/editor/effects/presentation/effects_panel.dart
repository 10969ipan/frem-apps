import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/l10n/frem_l10n_ext.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Pro Effects studio panel (`Efek`):
/// - Basic (`Dasar`): Texture (`Tekstur`), Clarity (`Kejernihan`), Dehaze (`Efek Kabut`)
/// - Advanced (`Kompleks`): Vignette, Organic Film Grain, Highlight Glow (`Sinar`)
class EffectsPanel extends ConsumerStatefulWidget {
  const EffectsPanel({super.key});

  @override
  ConsumerState<EffectsPanel> createState() => _EffectsPanelState();
}

class _EffectsPanelState extends ConsumerState<EffectsPanel> {
  bool _showAdvanced = false;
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

    final basicActive =
        fx.texture.abs() > 0.5 || fx.clarity.abs() > 0.5 || fx.dehaze.abs() > 0.5;
    final advActive =
        fx.vignette.abs() > 0.5 || fx.grain > 0.5 || fx.glow > 0.5;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              l10n.trTabEffects,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(FremRadius.full),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text(
                l10n.trProControlBadge,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 9.5,
                      color: scheme.onSurfaceVariant,
                    ),
              ),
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
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(FremRadius.full),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            children: [
              Expanded(
                child: _SegmentPill(
                  label: l10n.trEffectsBasic,
                  selected: !_showAdvanced,
                  hasActiveValue: basicActive,
                  onTap: () => setState(() => _showAdvanced = false),
                ),
              ),
              Expanded(
                child: _SegmentPill(
                  label: l10n.trEffectsAdvanced,
                  selected: _showAdvanced,
                  hasActiveValue: advActive,
                  onTap: () => setState(() => _showAdvanced = true),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: FremSpacing.gutterXs),
        if (!_showAdvanced) ...[
          FremSlider(
            compact: true,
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
          const SizedBox(height: 2),
          FremSlider(
            compact: true,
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
          const SizedBox(height: 2),
          FremSlider(
            compact: true,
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
        ] else ...[
          FremSlider(
            compact: true,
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
          const SizedBox(height: 2),
          FremSlider(
            compact: true,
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
          const SizedBox(height: 2),
          FremSlider(
            compact: true,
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
      ],
    );
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
    required this.label,
    required this.selected,
    required this.hasActiveValue,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool hasActiveValue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(FremRadius.full),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: selected
                        ? scheme.onPrimary
                        : scheme.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
            ),
            if (hasActiveValue) ...[
              const SizedBox(width: 5),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? scheme.onPrimary : scheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
