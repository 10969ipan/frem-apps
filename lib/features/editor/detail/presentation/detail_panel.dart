import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/l10n/frem_l10n_ext.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Pro Detail studio panel (`Detail`):
/// - Sharpen (`Menajamkan`)
/// - Luminance Noise Reduction (`Noise`)
/// - Chroma Color Noise Reduction (`Noise Warna`)
class DetailPanel extends ConsumerStatefulWidget {
  const DetailPanel({super.key});

  @override
  ConsumerState<DetailPanel> createState() => _DetailPanelState();
}

class _DetailPanelState extends ConsumerState<DetailPanel> {
  EditConfig? _dragStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final d = config.detail;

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
              l10n.trTabDetail,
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
                config.copyWith(detail: const DetailAdjustment()),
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
        const SizedBox(height: FremSpacing.gutterXs),
        FremSlider(
          compact: true,
          label: l10n.trSharpen,
          valueText: '${d.sharpen.round()}',
          value: d.sharpen,
          min: 0.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(detail: d.copyWith(sharpen: v)),
          ),
        ),
        const SizedBox(height: 4),
        FremSlider(
          compact: true,
          label: l10n.trNoiseReduction,
          valueText: '${d.noiseReduction.round()}',
          value: d.noiseReduction,
          min: 0.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(detail: d.copyWith(noiseReduction: v)),
          ),
        ),
        const SizedBox(height: 4),
        FremSlider(
          compact: true,
          label: l10n.trColorNoiseReduction,
          valueText: '${d.colorNoiseReduction.round()}',
          value: d.colorNoiseReduction,
          min: 0.0,
          max: 100.0,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(detail: d.copyWith(colorNoiseReduction: v)),
          ),
        ),
      ],
    );
  }
}
