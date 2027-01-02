import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/services/app_preferences_provider.dart';
import 'enter_studio.dart';
import 'welcome_layout.dart';

class LanguageSelectionScreen extends ConsumerWidget {
  const LanguageSelectionScreen({super.key});
  static const languages = {
    'id': 'Bahasa Indonesia',
    'en': 'English',
    'ja': '日本語',
    'zh': '简体中文',
    'ko': '한국어',
  };
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(appPreferencesProvider).locale.languageCode;
    final l = AppLocalizations.of(context);
    return WelcomePage(
      title: l.selectLanguageTitle,
      description: l.selectLanguageSubtitle,
      back: () => context.go('/splash'),
      button: WelcomeButton(
        words(code, 'Lanjutkan', 'Continue', '続ける', '继续', '계속'),
        () => enterStudio(context),
      ),
      content: Material(
        color: const Color(0xff141416),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Colors.white24),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final entry in languages.entries) ...[
              if (entry.key != 'id')
                const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: Colors.white12,
                ),
              Semantics(
                selected: code == entry.key,
                inMutuallyExclusiveGroup: true,
                child: ListTile(
                  title: Text(
                    entry.value,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: code == entry.key
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  subtitle: code == 'id'
                      ? Text(
                          const {
                            'id': 'Indonesia',
                            'en': 'Inggris',
                            'ja': 'Jepang',
                            'zh': 'Mandarin',
                            'ko': 'Korea',
                          }[entry.key]!,
                        )
                      : null,
                  minTileHeight: 66,
                  trailing: Icon(
                    code == entry.key
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    color: code == entry.key ? Colors.white : Colors.white54,
                  ),
                  onTap: () => ref
                      .read(appPreferencesProvider.notifier)
                      .setLocale(Locale(entry.key)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
