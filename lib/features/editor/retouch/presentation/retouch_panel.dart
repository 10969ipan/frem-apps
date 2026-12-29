import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/l10n/frem_l10n_ext.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Poles Wajah (Face & Skin Retouch) studio panel powered by YCbCr skin-mask
/// edge-preserving bilateral smoothing in `frem_editor.frag`.
class RetouchPanel extends ConsumerStatefulWidget {
  const RetouchPanel({super.key});

  @override
  ConsumerState<RetouchPanel> createState() => _RetouchPanelState();
}

class _RetouchPanelState extends ConsumerState<RetouchPanel> {
  EditConfig? _dragStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final r = config.retouch;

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
            Text(l10n.trToolRetouch, style: Theme.of(context).textTheme.labelLarge),
            const Spacer(),
            GestureDetector(
              onTap: () => ctrl.update(
                config.copyWith(retouch: const RetouchAdjustment()),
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
        const SizedBox(height: FremSpacing.gutterXs),
        Row(
          children: [
            Expanded(
              child: FremSlider(
                compact: true,
                label: l10n.trSkinSmooth,
                valueText: '${(r.skinSmooth * 100).round()}%',
                value: r.skinSmooth,
                min: 0.0,
                max: 1.0,
                onChangeStart: (_) => beginDrag(),
                onChangeEnd: (_) => endDrag(),
                onChanged: (v) => ctrl.preview(
                  config.copyWith(retouch: r.copyWith(skinSmooth: v)),
                ),
              ),
            ),
            const SizedBox(width: FremSpacing.gutterSm),
            Expanded(
              child: FremSlider(
                compact: true,
                label: l10n.trFaceBrighten,
                valueText: '${(r.faceBrighten * 100).round()}%',
                value: r.faceBrighten,
                min: 0.0,
                max: 1.0,
                onChangeStart: (_) => beginDrag(),
                onChangeEnd: (_) => endDrag(),
                onChanged: (v) => ctrl.preview(
                  config.copyWith(retouch: r.copyWith(faceBrighten: v)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: FremSlider(
                compact: true,
                label: l10n.trWarmGlow,
                valueText: '${(r.warmGlow * 100).round()}%',
                value: r.warmGlow,
                min: 0.0,
                max: 1.0,
                onChangeStart: (_) => beginDrag(),
                onChangeEnd: (_) => endDrag(),
                onChanged: (v) => ctrl.preview(
                  config.copyWith(retouch: r.copyWith(warmGlow: v)),
                ),
              ),
            ),
            const SizedBox(width: FremSpacing.gutterSm),
            Expanded(
              child: FremSlider(
                compact: true,
                label: l10n.trSoftenShadows,
                valueText: '${(r.softenShadows * 100).round()}%',
                value: r.softenShadows,
                min: 0.0,
                max: 1.0,
                onChangeStart: (_) => beginDrag(),
                onChangeEnd: (_) => endDrag(),
                onChanged: (v) => ctrl.preview(
                  config.copyWith(retouch: r.copyWith(softenShadows: v)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
