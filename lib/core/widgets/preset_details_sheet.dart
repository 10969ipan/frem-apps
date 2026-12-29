import 'package:flutter/material.dart';

import '../../app/theme/frem_tokens.dart';
import '../../app/theme/frem_typography.dart';
import '../models/edit_config.dart';
import '../models/preset_change_summary.dart';

/// Shows a clean bottom sheet detailing every parameter changed by a [StudioPreset]
/// (or a specific [EditConfig]) grouped by category (Cahaya, Warna, Filter, Poles, Lensa, Masking).
Future<void> showPresetDetailsSheet({
  required BuildContext context,
  required String title,
  required List<PresetChangeItem> changes,
  String? subtitle,
}) {
  final scheme = Theme.of(context).colorScheme;
  final grouped = <String, List<PresetChangeItem>>{};
  for (final item in changes) {
    (grouped[item.category] ??= <PresetChangeItem>[]).add(item);
  }

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: scheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(FremRadius.lg)),
    ),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.68,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(ctx).textTheme.titleMedium,
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(FremRadius.full),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Text(
                      '${changes.length} ubahan',
                      style: FremTypography.mono(
                        fontSize: 11,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                children: [
                  for (final entry in grouped.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 6),
                      child: Text(
                        entry.key.toUpperCase(),
                        style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                              letterSpacing: 0.9,
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(FremRadius.md),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < entry.value.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      entry.value[i].label,
                                      style:
                                          Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                                color: scheme.onSurface,
                                              ),
                                    ),
                                  ),
                                  Text(
                                    entry.value[i].value,
                                    style: FremTypography.mono(
                                      fontSize: 11.5,
                                      color: scheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Convenience helper for showing details directly from a [StudioPreset].
Future<void> showStudioPresetDetails(
  BuildContext context,
  StudioPreset preset,
) {
  final changes = PresetChangeSummary.forPreset(preset);
  return showPresetDetailsSheet(
    context: context,
    title: 'Detail Preset · ${preset.name}',
    subtitle: preset.category == PresetCategory.custom
        ? 'Preset Kustom · daftar parameter yang diubah'
        : 'Preset Bawaan (${preset.category.name.toUpperCase()})',
    changes: changes,
  );
}
