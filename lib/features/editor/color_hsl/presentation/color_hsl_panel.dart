import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Color Grading & Selective HSL panel (`editor_warna_hsl`).
class ColorHslPanel extends ConsumerWidget {
  const ColorHslPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FremSlider(
          label: 'Temperatur',
          valueText: '${config.color.temperatureK}K',
          value: config.color.temperatureK.toDouble(),
          min: 2000,
          max: 10000,
          onChanged: (v) => ctrl.update(
            config.copyWith(
              color: config.color.copyWith(temperatureK: v.round()),
            ),
          ),
        ),
        FremSlider(
          label: 'Saturasi / Vibrance',
          valueText: config.color.vibrance.round().toString(),
          value: config.color.vibrance,
          min: -100,
          max: 100,
          onChanged: (v) => ctrl.update(
            config.copyWith(color: config.color.copyWith(vibrance: v)),
          ),
        ),
      ],
    );
  }
}
