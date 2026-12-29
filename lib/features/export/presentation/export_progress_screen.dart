import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/l10n/app_localizations.dart';

class ExportProgressScreen extends StatelessWidget {
  const ExportProgressScreen({required this.photoId, super.key});

  final String photoId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.exportingTitle)),
      body: Padding(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const LinearProgressIndicator(value: 0.78),
            const SizedBox(height: FremSpacing.gutterMd),
            const Text('Merender warna Display P3...'),
            const SizedBox(height: FremSpacing.gutterLg),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: () => context.pop(),
                  child: Text(l10n.cancel),
                ),
                const SizedBox(width: FremSpacing.gutterSm),
                FilledButton(
                  onPressed: () => context.go('/export/$photoId/done'),
                  child: Text(l10n.exportDoneTitle),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
