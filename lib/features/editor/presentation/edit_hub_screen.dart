import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/l10n/app_localizations.dart';

class EditHubScreen extends StatelessWidget {
  const EditHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navEdit),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_photo_alternate_outlined),
            onPressed: () => context.push('/editor/sample-0042'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        child: Card(
          child: ListTile(
            title: const Text('FREM_2026_0042.DNG'),
            subtitle: const Text('Ketuk untuk membuka studio editor'),
            trailing: const Icon(Icons.tune_rounded),
            onTap: () => context.push('/editor/sample-0042'),
          ),
        ),
      ),
    );
  }
}
