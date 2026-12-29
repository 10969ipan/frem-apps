import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/l10n/app_localizations.dart';

class ExportOptionsScreen extends StatelessWidget {
  const ExportOptionsScreen({required this.photoId, super.key});

  final String photoId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.exportPhotoTitle)),
      body: Padding(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: ListTile(
                title: Text('FREM_$photoId'),
                subtitle: const Text('4000 × 5333 px · 300 DPI · Display P3'),
              ),
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: () => context.push('/export/$photoId/progress'),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(l10n.saveToGallery),
            ),
          ],
        ),
      ),
    );
  }
}
