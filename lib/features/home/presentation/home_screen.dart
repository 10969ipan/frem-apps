import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/l10n/app_localizations.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appName),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_photo_alternate_outlined),
            onPressed: () => context.push('/editor/sample-0042'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        children: [
          Text(
            l10n.recentEdits,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: FremSpacing.gutterSm),
          Card(
            child: ListTile(
              title: const Text('FREM_2026_0042.DNG'),
              subtitle: const Text('Preset Filmic'),
              trailing: FilledButton(
                onPressed: () => context.push('/editor/sample-0042'),
                child: Text(l10n.navEdit),
              ),
            ),
          ),
          const SizedBox(height: FremSpacing.gutterLg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.recentGalleryPhotos,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              TextButton(
                onPressed: () => context.go('/gallery'),
                child: Text(l10n.viewAll),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
