import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/l10n/app_localizations.dart';

class GalleryScreen extends StatelessWidget {
  const GalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navGallery),
        actions: [
          IconButton(
            tooltip: 'Batch Edit',
            icon: const Icon(Icons.checklist_rounded),
            onPressed: () => context.push('/gallery/batch'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        children: [
          Card(
            child: ListTile(
              title: const Text('FREM_2026_0042'),
              subtitle: const Text('DNG RAW · Siap Ekspor'),
              trailing: FilledButton(
                onPressed: () => context.push('/export/sample-0042'),
                child: Text(l10n.exportAction),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
