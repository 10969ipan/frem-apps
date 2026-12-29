import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/widgets/frem_slider.dart';

/// AI Background Removal panel (`editor_hapus_latar`).
class BackgroundRemovalPanel extends ConsumerWidget {
  const BackgroundRemovalPanel({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Hapus Latar Otomatis · AI',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            TextButton(onPressed: onClose, child: const Text('Tutup')),
          ],
        ),
        FremSlider(
          label: 'Kehalusan Tepi',
          valueText:
              '${(config.backgroundRemoval.edgeSmoothness * 100).round()}%',
          value: config.backgroundRemoval.edgeSmoothness,
          min: 0.0,
          max: 1.0,
          onChanged: (v) => ctrl.update(
            config.copyWith(
              backgroundRemoval:
                  config.backgroundRemoval.copyWith(edgeSmoothness: v),
            ),
          ),
        ),
      ],
    );
  }
}
