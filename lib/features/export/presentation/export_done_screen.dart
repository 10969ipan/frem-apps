import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/l10n/app_localizations.dart';

class ExportDoneScreen extends StatelessWidget {
  const ExportDoneScreen({required this.photoId, super.key});

  final String photoId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.exportDoneTitle)),
      body: Padding(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: 48,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: FremSpacing.gutterSm),
            Text(
              l10n.savedToGallery,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: FremSpacing.gutterLg),
            FilledButton(
              onPressed: () => context.go('/gallery'),
              child: Text(l10n.navGallery),
            ),
          ],
        ),
      ),
    );
  }
}
