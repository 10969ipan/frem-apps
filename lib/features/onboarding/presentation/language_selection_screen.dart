import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/services/app_preferences_provider.dart';

class LanguageSelectionScreen extends ConsumerWidget {
  const LanguageSelectionScreen({super.key});

  static const _languages = [
    (code: 'id', title: 'Bahasa Indonesia', subtitle: 'Indonesia'),
    (code: 'en', title: 'English', subtitle: 'Inggris'),
    (code: 'ja', title: '日本語', subtitle: 'Jepang'),
    (code: 'zh', title: '简体中文', subtitle: 'China'),
    (code: 'ko', title: '한국어', subtitle: 'Korea'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final selectedCode = ref.watch(appPreferencesProvider).locale.languageCode;

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () => context.go('/home'),
            child: Text(l10n.skip),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(FremSpacing.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.selectLanguageTitle,
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: FremSpacing.gutterXs),
              Text(
                l10n.selectLanguageSubtitle,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: FremSpacing.gutterLg),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < _languages.length; i++) ...[
                      if (i > 0) const Divider(),
                      ListTile(
                        title: Text(_languages[i].title),
                        subtitle: Text(_languages[i].subtitle),
                        trailing: selectedCode == _languages[i].code
                            ? Icon(
                                Icons.check_circle_outline_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : null,
                        onTap: () => ref
                            .read(appPreferencesProvider.notifier)
                            .setLocale(Locale(_languages[i].code)),
                      ),
                    ],
                  ],
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: () => context.go('/home'),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text(l10n.continueToStudio),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
