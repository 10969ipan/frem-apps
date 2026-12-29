import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Light & RGB Tone Curve panel (`editor_cahaya_kurva`).
class LightCurvePanel extends ConsumerWidget {
  const LightCurvePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FremSlider(
          label: 'Eksposur',
          valueText:
              '${config.light.exposureEv >= 0 ? '+' : ''}${config.light.exposureEv.toStringAsFixed(2)} EV',
          value: config.light.exposureEv,
          min: -3.0,
          max: 3.0,
          onChanged: (v) => ctrl.update(
            config.copyWith(light: config.light.copyWith(exposureEv: v)),
          ),
        ),
        FremSlider(
          label: 'Kontras',
          valueText: config.light.contrast.round().toString(),
          value: config.light.contrast,
          min: -100,
          max: 100,
          onChanged: (v) => ctrl.update(
            config.copyWith(light: config.light.copyWith(contrast: v)),
          ),
        ),
      ],
    );
  }
}
