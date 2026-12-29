import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/services/app_preferences_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final controller = ref.read(appPreferencesProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Simpan Salinan RAW (DNG)'),
                  value: prefs.saveRawCopy,
                  onChanged: controller.setSaveRawCopy,
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('Deteksi Subjek Otomatis'),
                  value: prefs.autoDetectSubject,
                  onChanged: controller.setAutoDetectSubject,
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('Simpan Riwayat Edit Otomatis'),
                  value: prefs.autoSaveEditHistory,
                  onChanged: controller.setAutoSaveEditHistory,
                ),
              ],
            ),
          ),
          const SizedBox(height: FremSpacing.gutterMd),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(FremSpacing.gutterSm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mode Tampilan',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: FremSpacing.gutterXs),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.dark, label: Text('Gelap')),
                      ButtonSegment(
                          value: ThemeMode.light, label: Text('Terang')),
                      ButtonSegment(
                          value: ThemeMode.system, label: Text('Sistem')),
                    ],
                    selected: {prefs.themeMode},
                    onSelectionChanged: (modes) =>
                        controller.setThemeMode(modes.first),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
