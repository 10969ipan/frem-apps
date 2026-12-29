import 'package:flutter/material.dart';

import '../../app/theme/frem_typography.dart';

/// Precision technical slider with tabular monospaced numeric readout and
/// undo-checkpoint drag hooks.
class FremSlider extends StatelessWidget {
  const FremSlider({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.compact = false,
    super.key,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChangeEnd;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurface,
                    ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              valueText,
              style: FremTypography.mono(
                fontSize: compact ? 11 : 12,
                color: value == 0 ? scheme.onSurfaceVariant : scheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        SizedBox(
          height: compact ? 24 : 28,
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
            onChangeStart: onChangeStart,
            onChangeEnd: onChangeEnd,
          ),
        ),
      ],
    );
  }
}
