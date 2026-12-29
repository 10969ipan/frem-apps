import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/widgets/frem_slider.dart';

/// 3D LUT Presets panel (`workspace_editor_utama`).
class PresetsPanel extends ConsumerWidget {
  const PresetsPanel({super.key});

  static const _presets = ['Natural', 'Filmic', 'Noir', 'Nordic', 'Cobalt'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _presets.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final name = _presets[index];
              final id = name.toLowerCase();
              return ChoiceChip(
                label: Text(name),
                selected: config.preset.presetId == id,
                onSelected: (_) => ctrl.update(
                  config.copyWith(preset: config.preset.copyWith(presetId: id)),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        FremSlider(
          label: 'Intensitas Filter',
          valueText: '${(config.preset.intensity * 100).round()}%',
          value: config.preset.intensity,
          min: 0.0,
          max: 1.0,
          onChanged: (v) => ctrl.update(
            config.copyWith(preset: config.preset.copyWith(intensity: v)),
          ),
        ),
      ],
    );
  }
}
