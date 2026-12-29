import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../app/theme/frem_typography.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Multi-layer Selective Masking panel (`editor_masking_selektif`).
///
/// Supports adding Sky, Linear Gradient, Radial Gradient, or Background Removal
/// masks, toggling visibility, deleting added layers, and tuning local adjustments.
class MaskingPanel extends ConsumerStatefulWidget {
  const MaskingPanel({
    required this.onOpenBackgroundRemoval,
    super.key,
  });

  final VoidCallback onOpenBackgroundRemoval;

  @override
  ConsumerState<MaskingPanel> createState() => _MaskingPanelState();
}

class _MaskingPanelState extends ConsumerState<MaskingPanel> {
  String? _selectedMaskId;
  EditConfig? _dragStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);

    void updateMask(String maskId, MaskLayer Function(MaskLayer) transform,
        {bool previewOnly = false}) {
      final updated = config.masks
          .map((m) => m.id == maskId ? transform(m) : m)
          .toList();
      final next = config.copyWith(masks: updated);
      if (previewOnly) {
        ctrl.preview(next);
      } else {
        ctrl.update(next);
      }
    }

    void deleteMask(String maskId) {
      final updated = config.masks.where((m) => m.id != maskId).toList();
      if (_selectedMaskId == maskId) _selectedMaskId = null;
      ctrl.update(config.copyWith(masks: updated));
    }

    MaskLayer? selectedMask;
    for (final m in config.masks) {
      if (m.id == _selectedMaskId) {
        selectedMask = m;
        break;
      }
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
              onTap: () => _showAddMaskSheet(context, config, ctrl),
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
                      Symbols.add_rounded,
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

        // Selected mask local adjustment slider
        if (selectedMask != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: FremSpacing.gutterSm,
              vertical: FremSpacing.gutterXs,
            ),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(FremRadius.md),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.6)),
            ),
            child: selectedMask.type == MaskLayerType.linearGradient
                ? FremSlider(
                    compact: true,
                    label: '${selectedMask.label} · ${l10n.contrastLabel}',
                    valueText:
                        '${selectedMask.localContrast >= 0 ? '+' : ''}${selectedMask.localContrast.round()}',
                    value: selectedMask.localContrast,
                    min: -100,
                    max: 100,
                    onChangeStart: (_) => _dragStart = config,
                    onChangeEnd: (_) {
                      if (_dragStart != null) {
                        ctrl.pushUndoSnapshot(_dragStart!);
                        _dragStart = null;
                      }
                    },
                    onChanged: (v) => updateMask(
                      selectedMask!.id,
                      (m) => m.copyWith(enabled: true, localContrast: v),
                      previewOnly: true,
                    ),
                  )
                : FremSlider(
                    compact: true,
                    label: '${selectedMask.label} · ${l10n.exposureLabel}',
                    valueText:
                        '${selectedMask.localExposureEv >= 0 ? '+' : ''}${selectedMask.localExposureEv.toStringAsFixed(2)} EV',
                    value: selectedMask.localExposureEv,
                    min: -2.0,
                    max: 2.0,
                    onChangeStart: (_) => _dragStart = config,
                    onChangeEnd: (_) {
                      if (_dragStart != null) {
                        ctrl.pushUndoSnapshot(_dragStart!);
                        _dragStart = null;
                      }
                    },
                    onChanged: (v) => updateMask(
                      selectedMask!.id,
                      (m) => m.copyWith(enabled: true, localExposureEv: v),
                      previewOnly: true,
                    ),
                  ),
          ),
          const SizedBox(height: FremSpacing.gutterXs),
        ],

        // All mask layers (no .take(2) truncation!)
        for (final mask in config.masks) ...[
          _MaskLayerRow(
            icon: switch (mask.type) {
              MaskLayerType.skyAi => Symbols.auto_awesome_rounded,
              MaskLayerType.radialGradient => Symbols.blur_circular_rounded,
              _ => Symbols.gradient_rounded,
            },
            label: mask.id == 'mask_sky_ai'
                ? l10n.skyAiDetect
                : (mask.id == 'mask_grad_bottom'
                    ? l10n.linearGradientBottom
                    : mask.label),
            valueText: mask.type == MaskLayerType.linearGradient
                ? '${mask.localContrast >= 0 ? '+' : ''}${mask.localContrast.round()} ${l10n.contrastLabel}'
                : '${mask.localExposureEv >= 0 ? '+' : ''}${mask.localExposureEv.toStringAsFixed(2)} EV',
            active: mask.enabled,
            selected: _selectedMaskId == mask.id,
            canDelete: mask.id != 'mask_sky_ai' && mask.id != 'mask_grad_bottom',
            onToggleEnabled: () => updateMask(
              mask.id,
              (m) => m.copyWith(enabled: !m.enabled),
            ),
            onDelete: () => deleteMask(mask.id),
            onTap: () {
              if (!mask.enabled) {
                updateMask(mask.id, (m) => m.copyWith(enabled: true));
              }
              setState(() {
                _selectedMaskId = _selectedMaskId == mask.id ? null : mask.id;
              });
            },
          ),
          const SizedBox(height: 6),
        ],

        _MaskLayerRow(
          icon: Symbols.content_cut_rounded,
          label: l10n.autoBgRemovalAi,
          valueText: config.backgroundRemoval.mode ==
                  BackgroundReplacementMode.none
              ? l10n.readyLabel
              : config.backgroundRemoval.mode.name.toUpperCase(),
          active: config.backgroundRemoval.mode !=
              BackgroundReplacementMode.none,
          selected: false,
          canDelete: false,
          onToggleEnabled: widget.onOpenBackgroundRemoval,
          onTap: widget.onOpenBackgroundRemoval,
        ),
      ],
    );
  }

  Future<void> _showAddMaskSheet(
    BuildContext context,
    EditConfig config,
    EditHistoryController ctrl,
  ) async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Symbols.auto_awesome_rounded),
              title: Text(l10n.skyAiDetect),
              subtitle: const Text('Atur eksposur langit secara terpisah'),
              onTap: () {
                final id = 'mask_sky_${DateTime.now().millisecondsSinceEpoch}';
                ctrl.update(
                  config.copyWith(
                    masks: [
                      ...config.masks,
                      MaskLayer(
                        id: id,
                        type: MaskLayerType.skyAi,
                        label: 'Langit #${config.masks.length + 1}',
                        enabled: true,
                        localExposureEv: -0.45,
                      ),
                    ],
                  ),
                );
                setState(() => _selectedMaskId = id);
                Navigator.of(ctx).pop();
              },
            ),
            ListTile(
              leading: const Icon(Symbols.gradient_rounded),
              title: Text(l10n.linearGradientBottom),
              subtitle: const Text('Tambahkan kontras gradien bagian bawah'),
              onTap: () {
                final id = 'mask_lin_${DateTime.now().millisecondsSinceEpoch}';
                ctrl.update(
                  config.copyWith(
                    masks: [
                      ...config.masks,
                      MaskLayer(
                        id: id,
                        type: MaskLayerType.linearGradient,
                        label: 'Gradien Linear #${config.masks.length + 1}',
                        enabled: true,
                        localContrast: 16,
                      ),
                    ],
                  ),
                );
                setState(() => _selectedMaskId = id);
                Navigator.of(ctx).pop();
              },
            ),
            ListTile(
              leading: const Icon(Symbols.blur_circular_rounded),
              title: const Text('Gradien Radial · Fokus Subjek'),
              subtitle: const Text('Sorot atau gelapkan area tengah foto'),
              onTap: () {
                final id = 'mask_rad_${DateTime.now().millisecondsSinceEpoch}';
                ctrl.update(
                  config.copyWith(
                    masks: [
                      ...config.masks,
                      MaskLayer(
                        id: id,
                        type: MaskLayerType.radialGradient,
                        label: 'Gradien Radial',
                        enabled: true,
                        localExposureEv: 0.35,
                      ),
                    ],
                  ),
                );
                setState(() => _selectedMaskId = id);
                Navigator.of(ctx).pop();
              },
            ),
            ListTile(
              leading: const Icon(Symbols.content_cut_rounded),
              title: Text(l10n.autoBgRemovalAi),
              subtitle: const Text('Potong latar belakang & kuas pulihkan'),
              onTap: () {
                Navigator.of(ctx).pop();
                widget.onOpenBackgroundRemoval();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MaskLayerRow extends StatelessWidget {
  const _MaskLayerRow({
    required this.icon,
    required this.label,
    required this.valueText,
    required this.active,
    required this.selected,
    required this.canDelete,
    required this.onToggleEnabled,
    required this.onTap,
    this.onDelete,
  });

  final IconData icon;
  final String label;
  final String valueText;
  final bool active;
  final bool selected;
  final bool canDelete;
  final VoidCallback onToggleEnabled;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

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
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: selected
              ? scheme.surfaceContainerHigh
              : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.md),
          border: Border.all(
            color: (active || selected) ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: onToggleEnabled,
              child: Icon(
                active ? Symbols.visibility_rounded : Symbols.visibility_off_rounded,
                size: 16,
                color: active ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              icon,
              size: 15,
              color: active ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 7),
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
            if (canDelete && onDelete != null) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onDelete,
                child: Icon(
                  Symbols.close_rounded,
                  size: 15,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
