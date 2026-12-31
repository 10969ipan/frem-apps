import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/widgets/frem_photo_thumb.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import 'enter_studio.dart';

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
    final scheme = Theme.of(context).colorScheme;
    final selectedCode = ref.watch(appPreferencesProvider).locale.languageCode;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Symbols.arrow_back_rounded, size: 20),
          onPressed: () => context.go('/splash'),
        ),
        centerTitle: true,
        title: const FremWordmark(fontSize: 20),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: FremSpacing.pageMargin),
            child: InkWell(
              borderRadius: BorderRadius.circular(FremRadius.full),
              onTap: () => enterStudio(context, ref),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  l10n.skip,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(FremSpacing.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  children: [
                    const SizedBox(height: FremSpacing.gutterLg),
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
                    Container(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(FremRadius.lg),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = 0; i < _languages.length; i++) ...[
                            if (i > 0) const Divider(),
                            InkWell(
                              onTap: () => ref
                                  .read(appPreferencesProvider.notifier)
                                  .setLocale(Locale(_languages[i].code)),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: FremSpacing.gutterMd,
                                  vertical: FremSpacing.gutterSm + 2,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _languages[i].title,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleSmall,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _languages[i].subtitle,
                                            style: FremTypography.mono(
                                              fontSize: 11,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (selectedCode == _languages[i].code)
                                      Icon(
                                        Symbols.check_circle_rounded,
                                        size: 20,
                                        color: scheme.primary,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FremSpacing.gutterSm),
              SizedBox(
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(FremRadius.full),
                    ),
                  ),
                  onPressed: () => enterStudio(context, ref),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            l10n.trChooseWorkspace,
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(color: scheme.onPrimaryContainer),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Symbols.arrow_forward_rounded,
                        size: 18,
                        color: scheme.onPrimaryContainer,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
