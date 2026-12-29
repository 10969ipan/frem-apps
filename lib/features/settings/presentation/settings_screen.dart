import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/export_options.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/share_service.dart';

/// Studio Settings screen (`pengaturan_frem` & `pengaturan_mode_terang`).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _languageChips = [
    (code: 'id', label: 'Indonesia'),
    (code: 'en', label: 'English'),
    (code: 'ja', label: '日本語'),
    (code: 'zh', label: '中文'),
    (code: 'ko', label: '한국어'),
  ];

  String _formatLabel(ExportFormat f) => switch (f) {
        ExportFormat.pngTransparent => 'PNG Transparan',
        ExportFormat.jpeg => 'JPEG',
        ExportFormat.dngRaw => 'DNG RAW',
        ExportFormat.webp => 'WebP',
      };

  String _colorSpaceLabel(ExportColorSpace cs) => switch (cs) {
        ExportColorSpace.displayP3 => 'Display P3',
        ExportColorSpace.srgb => 'sRGB',
      };

  String _resolutionLabel(ExportResolution r) => switch (r) {
        ExportResolution.original => 'Asli',
        ExportResolution.uhd4k => '4K (3840px)',
        ExportResolution.qhd2k => '2K (2560px)',
        ExportResolution.web => 'Web (1600px)',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final prefs = ref.watch(appPreferencesProvider);
    final controller = ref.read(appPreferencesProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: FremSpacing.pageMargin,
        title: Text(
          l10n.settingsTitle,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: FremSpacing.pageMargin),
            child: Center(
              child: Text(
                'iOS & Android',
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        children: [
          // Section 1: Ekspor & Warna
          _SectionLabel(l10n.exportAndColor),
          const SizedBox(height: FremSpacing.gutterXs),
          _GroupedCard(
            children: [
              _NavRow(
                label: l10n.defaultExportFormat,
                value: _formatLabel(prefs.defaultExportFormat),
                highlightValue: true,
                onTap: () => _pickDefaultFormat(context, prefs, controller),
              ),
              const Divider(),
              _NavRow(
                label: 'Resolusi Ekspor Default',
                value: _resolutionLabel(prefs.defaultExportResolution),
                onTap: () => _pickDefaultResolution(context, prefs, controller),
              ),
              const Divider(),
              _NavRow(
                label: 'Kualitas Kompresi Default',
                value: '${prefs.defaultCompressionQuality}%',
                onTap: () => _pickDefaultQuality(context, prefs, controller),
              ),
              const Divider(),
              _NavRow(
                label: l10n.colorSpaceLabel,
                subtitle: prefs.defaultColorSpace == ExportColorSpace.displayP3
                    ? 'Rentang warna lebih luas (~25% di layar OLED/iPhone)'
                    : 'Standar universal aman untuk semua HP & media sosial',
                value: _colorSpaceLabel(prefs.defaultColorSpace),
                onTap: () => controller.setDefaultColorSpace(
                  prefs.defaultColorSpace == ExportColorSpace.displayP3
                      ? ExportColorSpace.srgb
                      : ExportColorSpace.displayP3,
                ),
              ),
              const Divider(),
              _SwitchRow(
                label: 'Sertakan Metadata EXIF (Privasi)',
                subtitle: prefs.defaultIncludeExif
                    ? 'Info kamera & tanggal tetap tersimpan di foto ekspor'
                    : 'Hapus metadata EXIF/GPS otomatis untuk privasi sosmed',
                value: prefs.defaultIncludeExif,
                onChanged: controller.setDefaultIncludeExif,
              ),
              const Divider(),
              _SwitchRow(
                label: l10n.saveRawCopy,
                value: prefs.saveRawCopy,
                onChanged: controller.setSaveRawCopy,
              ),
            ],
          ),

          const SizedBox(height: FremSpacing.gutterLg),

          // Section 2: AI & Otomatisasi
          _SectionLabel(l10n.aiAndAutomation),
          const SizedBox(height: FremSpacing.gutterXs),
          _GroupedCard(
            children: [
              _SwitchRow(
                label: l10n.autoDetectSubject,
                value: prefs.autoDetectSubject,
                onChanged: controller.setAutoDetectSubject,
              ),
              const Divider(),
              _SwitchRow(
                label: l10n.autoSaveHistory,
                value: prefs.autoSaveEditHistory,
                onChanged: controller.setAutoSaveEditHistory,
              ),
              const Divider(),
              _SwitchRow(
                label: 'Mode Hemat RAM (HP Entry-Level)',
                subtitle: prefs.lowRamPreviewMode
                    ? 'Aktif · Pratinjau 720p untuk kelancaran maksimal di RAM 2–3 GB'
                    : 'Standar · Pratinjau tajam 1080p real-time GPU',
                value: prefs.lowRamPreviewMode,
                onChanged: controller.setLowRamPreviewMode,
              ),
            ],
          ),

          const SizedBox(height: FremSpacing.gutterLg),

          // Section 3: Tampilan & Penyimpanan
          _SectionLabel(l10n.appearanceAndStorage),
          const SizedBox(height: FremSpacing.gutterXs),
          _GroupedCard(
            children: [
              // Theme Mode selector
              Padding(
                padding: const EdgeInsets.all(FremSpacing.gutterSm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l10n.displayMode,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        Text(
                          switch (prefs.themeMode) {
                            ThemeMode.dark => l10n.darkLabel,
                            ThemeMode.light => l10n.lightLabel,
                            ThemeMode.system => l10n.systemLabel,
                          },
                          style: FremTypography.mono(
                            fontSize: 11,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: FremSpacing.gutterXs),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(FremRadius.full),
                      ),
                      child: Row(
                        children: [
                          _ModePill(
                            icon: Icons.dark_mode_outlined,
                            label: l10n.darkLabel,
                            selected: prefs.themeMode == ThemeMode.dark,
                            onTap: () => controller.setThemeMode(ThemeMode.dark),
                          ),
                          _ModePill(
                            icon: Icons.light_mode_outlined,
                            label: l10n.lightLabel,
                            selected: prefs.themeMode == ThemeMode.light,
                            onTap: () =>
                                controller.setThemeMode(ThemeMode.light),
                          ),
                          _ModePill(
                            icon: Icons.contrast_rounded,
                            label: l10n.systemLabel,
                            selected: prefs.themeMode == ThemeMode.system,
                            onTap: () =>
                                controller.setThemeMode(ThemeMode.system),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),

              // Language selector
              Padding(
                padding: const EdgeInsets.all(FremSpacing.gutterSm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l10n.languageLabel,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        Text(
                          _languageChips
                              .firstWhere(
                                (c) => c.code == prefs.locale.languageCode,
                                orElse: () => _languageChips.first,
                              )
                              .label,
                          style: FremTypography.mono(
                            fontSize: 11,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: FremSpacing.gutterXs),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in _languageChips)
                          GestureDetector(
                            onTap: () =>
                                controller.setLocale(Locale(item.code)),
                            child: AnimatedContainer(
                              duration: FremMotion.stateChange,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: prefs.locale.languageCode == item.code
                                    ? scheme.primaryContainer
                                    : scheme.surfaceContainer,
                                borderRadius:
                                    BorderRadius.circular(FremRadius.full),
                                border: Border.all(
                                  color: prefs.locale.languageCode == item.code
                                      ? scheme.primaryContainer
                                      : scheme.outlineVariant,
                                ),
                              ),
                              child: Text(
                                item.label,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color:
                                          prefs.locale.languageCode == item.code
                                              ? scheme.onPrimaryContainer
                                              : scheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(),

              // Preview Cache row
              Padding(
                padding: const EdgeInsets.all(FremSpacing.gutterSm),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.previewCache,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${prefs.formattedCacheSize} terpakai',
                            style: FremTypography.mono(
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(FremRadius.full),
                        ),
                      ),
                      onPressed: () async {
                        await controller.clearPreviewCache();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Cache pratinjau berhasil dibersihkan.'),
                            ),
                          );
                        }
                      },
                      child: Text(l10n.clearLabel),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: FremSpacing.gutterLg),

          // Section 4: Tentang & Bagikan Aplikasi
          const _SectionLabel('Aplikasi & Utilitas'),
          const SizedBox(height: FremSpacing.gutterXs),
          _GroupedCard(
            children: [
              _NavRow(
                label: 'Bagikan Aplikasi Frem',
                subtitle: 'Kirim tautan Frem ke WhatsApp, Telegram, atau sosmed lain',
                value: 'Bagikan',
                highlightValue: true,
                onTap: () => FremShareService.shareLink(
                  subject: 'Frem — Studio Edit Foto Ringan',
                  text:
                      'Edit foto profesional ringan untuk Android & iOS dengan Frem Studio!\n${FremShareService.appShareUrl}',
                ),
              ),
              const Divider(),
              _NavRow(
                label: 'Reset Pengaturan ke Default',
                subtitle: 'Kembalikan format ekspor, warna, & preferensi awal',
                value: 'Reset',
                onTap: () async {
                  await controller.resetDefaults();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Pengaturan dikembalikan ke bawaan.'),
                      ),
                    );
                  }
                },
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(FremSpacing.gutterSm),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Frem Studio Engine',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    Text(
                      'v1.0 · GPU Shader + C++17',
                      style: FremTypography.mono(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickDefaultResolution(
    BuildContext context,
    AppPreferencesState prefs,
    AppPreferencesController controller,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final res in ExportResolution.values)
              ListTile(
                title: Text(_resolutionLabel(res)),
                trailing: prefs.defaultExportResolution == res
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () {
                  controller.setDefaultExportResolution(res);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDefaultQuality(
    BuildContext context,
    AppPreferencesState prefs,
    AppPreferencesController controller,
  ) async {
    const levels = [75, 85, 92, 100];
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final q in levels)
              ListTile(
                title: Text('$q%'),
                subtitle: Text(
                  q == 100
                      ? 'Maksimal tanpa kompresi berlebih'
                      : (q == 92
                          ? 'Direkomendasikan · tajam & ukuran seimbang'
                          : 'Ukuran berkas lebih hemat'),
                ),
                trailing: prefs.defaultCompressionQuality == q
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () {
                  controller.setDefaultCompressionQuality(q);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDefaultFormat(
    BuildContext context,
    AppPreferencesState prefs,
    AppPreferencesController controller,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final fmt in ExportFormat.values)
              ListTile(
                title: Text(_formatLabel(fmt)),
                trailing: prefs.defaultExportFormat == fmt
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () {
                  controller.setDefaultExportFormat(fmt);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(FremRadius.lg),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.subtitle,
    this.highlightValue = false,
  });

  final String label;
  final String? subtitle;
  final String value;
  final VoidCallback onTap;
  final bool highlightValue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: FremSpacing.gutterSm,
          vertical: FremSpacing.gutterSm,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.labelMedium),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              value,
              style: FremTypography.mono(
                fontSize: 12,
                color: highlightValue ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FremSpacing.gutterSm,
        vertical: 4,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: FremMotion.stateChange,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? scheme.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(FremRadius.full),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 4),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: fg,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
