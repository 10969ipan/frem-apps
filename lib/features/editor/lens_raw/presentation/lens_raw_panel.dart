import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Geometry, Horizon & Lens Optics Correction panel (`editor_lensa_raw`).
class LensRawPanel extends ConsumerWidget {
  const LensRawPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FremSlider(
          label: 'Rotasi Horizon',
          valueText: '${config.lens.horizonDegrees.toStringAsFixed(1)}°',
          value: config.lens.horizonDegrees,
          min: -45.0,
          max: 45.0,
          onChanged: (v) => ctrl.update(
            config.copyWith(lens: config.lens.copyWith(horizonDegrees: v)),
          ),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Koreksi Distorsi Lensa'),
          value: config.lens.lensDistortionEnabled,
          onChanged: (v) => ctrl.update(
            config.copyWith(
              lens: config.lens.copyWith(lensDistortionEnabled: v),
            ),
          ),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Hapus Aberasi Kromatik'),
          value: config.lens.chromaticAberrationFix,
          onChanged: (v) => ctrl.update(
            config.copyWith(
              lens: config.lens.copyWith(chromaticAberrationFix: v),
            ),
          ),
        ),
      ],
    );
  }
}
