import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../app/theme/frem_typography.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/models/edit_config.dart';

/// Multi-layer Selective Masking panel (`editor_masking_selektif`).
class MaskingPanel extends ConsumerWidget {
  const MaskingPanel({
    required this.onOpenBackgroundRemoval,
    super.key,
  });

  final VoidCallback onOpenBackgroundRemoval;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);

    void toggleMask(String maskId) {
      final updated = config.masks.map((m) {
        if (m.id != maskId) return m;
        return m.copyWith(enabled: !m.enabled);
      }).toList();
      ctrl.update(config.copyWith(masks: updated));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.selectiveMaskingTitle,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            InkWell(
              borderRadius: BorderRadius.circular(FremRadius.full),
              onTap: () {
                final nextIndex = config.masks.length + 1;
                final newMask = MaskLayer(
                  id: 'mask_$nextIndex',
                  type: MaskLayerType.linearGradient,
                  label: 'Gradien Mask #$nextIndex',
                  enabled: true,
                  localContrast: 10,
                );
                ctrl.update(config.copyWith(masks: [...config.masks, newMask]));
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_rounded,
                      size: 14,
                      color: scheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l10n.addMask,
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
        for (final mask in config.masks.take(2)) ...[
          _MaskLayerRow(
            icon: mask.type == MaskLayerType.skyAi
                ? Icons.auto_awesome_outlined
                : Icons.gradient_rounded,
            label: mask.type == MaskLayerType.skyAi
                ? l10n.skyAiDetect
                : l10n.linearGradientBottom,
            valueText: mask.type == MaskLayerType.skyAi
                ? '${mask.localExposureEv.toStringAsFixed(2)} EV'
                : '+${mask.localContrast.round()} Kontras',
            active: mask.enabled,
            onTap: () => toggleMask(mask.id),
          ),
          const SizedBox(height: 6),
        ],
        _MaskLayerRow(
          icon: Icons.content_cut_rounded,
          label: l10n.autoBgRemovalAi,
          valueText: config.backgroundRemoval.mode ==
                  BackgroundReplacementMode.none
              ? l10n.readyLabel
              : config.backgroundRemoval.mode.name.toUpperCase(),
          active: config.backgroundRemoval.mode !=
              BackgroundReplacementMode.none,
          onTap: onOpenBackgroundRemoval,
        ),
      ],
    );
  }
}

class _MaskLayerRow extends StatelessWidget {
  const _MaskLayerRow({
    required this.icon,
    required this.label,
    required this.valueText,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String valueText;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.md),
      onTap: onTap,
      child: AnimatedContainer(
        duration: FremMotion.stateChange,
        padding: const EdgeInsets.symmetric(
          horizontal: FremSpacing.gutterSm,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.md),
          border: Border.all(
            color: active ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            Text(
              valueText,
              style: FremTypography.mono(
                fontSize: 11,
                color: active ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
