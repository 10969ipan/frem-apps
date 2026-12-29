import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/theme/frem_tokens.dart';
import '../l10n/app_localizations.dart';
import '../l10n/frem_l10n_ext.dart';
import '../services/photo_library_provider.dart';

/// Slim non-intrusive top banner shown whenever the user has copied a preset:
/// `Preset tersalin: <Name>` with a single `×` dismiss button (never navigates away).
class CopiedPresetBanner extends ConsumerWidget {
  const CopiedPresetBanner({
    this.subtitle,
    this.margin = const EdgeInsets.fromLTRB(
      FremSpacing.pageMargin,
      4,
      FremSpacing.pageMargin,
      6,
    ),
    super.key,
  });

  final String? subtitle;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final library = ref.watch(photoLibraryProvider);
    if (!library.hasCopiedPreset) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: margin,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(FremRadius.md),
          border: Border.all(color: scheme.primary),
        ),
        child: Row(
          children: [
            Icon(
              Symbols.content_paste_rounded,
              size: 16,
              color: scheme.primary,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${l10n.trPresetCopiedPrefix} ${library.copiedPresetName ?? l10n.filterCustom}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                        ),
                  ),
                  Text(
                    subtitle ?? l10n.trPresetCopiedHint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(FremRadius.full),
              onTap: () =>
                  ref.read(photoLibraryProvider.notifier).clearCopiedPreset(),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  Symbols.close_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
