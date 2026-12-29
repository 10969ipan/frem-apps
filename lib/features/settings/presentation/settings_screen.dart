import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/export_options.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/frem_slider.dart';

/// Studio Settings screen (`pengaturan_frem` & `pengaturan_mode_terang`) with
/// full export defaults, Watermark, Custom Save Album, Composition Grid,
/// Preset JSON Backup/Import, Low-RAM Mode, and Privacy Auto-Cleanup.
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

  String _watermarkPosLabel(WatermarkPosition pos) => switch (pos) {
        WatermarkPosition.bottomRight => 'Kanan Bawah',
        WatermarkPosition.bottomLeft => 'Kiri Bawah',
        WatermarkPosition.bottomCenter => 'Tengah Bawah',
        WatermarkPosition.topRight => 'Kanan Atas',
      };

  String _gridModeLabel(EditorGridMode mode) => switch (mode) {
        EditorGridMode.off => 'Mati',
        EditorGridMode.ruleOfThirds => 'Rule of Thirds (3×3)',
        EditorGridMode.goldenRatio => 'Golden Ratio',
        EditorGridMode.diagonal => 'Diagonal',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final prefs = ref.watch(appPreferencesProvider);
    final controller = ref.read(appPreferencesProvider.notifier);
    final library = ref.watch(photoLibraryProvider);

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
                label: 'Folder Tujuan Simpan',
                subtitle: 'Album galeri tempat hasil ekspor & kolase disimpan',
                value: prefs.saveAlbumName,
                highlightValue: true,
                onTap: () => _pickSaveAlbum(context, prefs, controller),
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

          // Section 2: Watermark / Tanda Air Otomatis
          const _SectionLabel('Watermark & Komposisi Studio'),
          const SizedBox(height: FremSpacing.gutterXs),
          _GroupedCard(
            children: [
              _SwitchRow(
                label: 'Watermark / Tanda Air Otomatis',
                subtitle: prefs.watermarkEnabled
                    ? 'Aktif · "${prefs.watermarkText}" disematkan saat ekspor & kolase'
                    : 'Tambahkan teks tanda air otomatis pada hasil ekspor',
                value: prefs.watermarkEnabled,
                onChanged: controller.setWatermarkEnabled,
              ),
              if (prefs.watermarkEnabled) ...[
                const Divider(),
                _NavRow(
                  label: 'Teks Watermark',
                  value: prefs.watermarkText,
                  highlightValue: true,
                  onTap: () => _editWatermarkText(context, prefs, controller),
                ),
                const Divider(),
                _NavRow(
                  label: 'Posisi Watermark',
                  value: _watermarkPosLabel(prefs.watermarkPosition),
                  onTap: () => _pickWatermarkPosition(context, prefs, controller),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: FremSlider(
                    compact: true,
                    label: 'Opasitas Watermark',
                    valueText: '${(prefs.watermarkOpacity * 100).round()}%',
                    value: prefs.watermarkOpacity,
                    min: 0.25,
                    max: 1.0,
                    onChanged: controller.setWatermarkOpacity,
                  ),
                ),
              ],
              const Divider(),
              _NavRow(
                label: 'Grid Komposisi Default Editor',
                subtitle: 'Garis panduan pembingkaian otomatis saat membuka editor',
                value: _gridModeLabel(prefs.defaultGridMode),
                onTap: () => _pickGridMode(context, prefs, controller),
              ),
            ],
          ),

          const SizedBox(height: FremSpacing.gutterLg),

          // Section 3: AI & Otomatisasi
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

          // Section 4: Backup & Impor Preset (.frempreset JSON)
          const _SectionLabel('Backup & Impor Preset'),
          const SizedBox(height: FremSpacing.gutterXs),
          _GroupedCard(
            children: [
              _NavRow(
                label: 'Backup Preset Kustom (.frempreset)',
                subtitle:
                    '${library.customPresets.length} preset kustom siap dicadangkan / dibagikan',
                value: 'Ekspor',
                highlightValue: true,
                onTap: () => _backupPresets(context, ref),
              ),
              const Divider(),
              _NavRow(
                label: 'Impor Preset dari JSON / Clipboard',
                subtitle: 'Pulihkan preset kustom dari cadangan atau kiriman teman',
                value: 'Impor',
                onTap: () => _importPresetsDialog(context, ref),
              ),
            ],
          ),

          const SizedBox(height: FremSpacing.gutterLg),

          // Section 5: Tampilan, Penyimpanan & Privasi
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

              _SwitchRow(
                label: 'Auto-Hapus Riwayat Lama (> 30 Hari)',
                subtitle: 'Jaga ruang penyimpanan tetap lega secara otomatis',
                value: prefs.autoCleanHistory30Days,
                onChanged: controller.setAutoCleanHistory30Days,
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
                            '${prefs.formattedCacheSize} terpakai · ${library.photos.length} riwayat edit',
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
                      onPressed: () => _confirmClearStorage(context, ref),
                      child: Text(l10n.clearLabel),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: FremSpacing.gutterLg),

          // Section 6: Aplikasi & Utilitas
          const _SectionLabel('Aplikasi & Utilitas'),
          const SizedBox(height: FremSpacing.gutterXs),
          _GroupedCard(
            children: [
              _NavRow(
                label: 'Bagikan Aplikasi Frem',
                subtitle:
                    'Kirim tautan Frem ke WhatsApp, Telegram, atau sosmed lain',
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
                subtitle: 'Kembalikan format ekspor, watermark, & preferensi awal',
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

  Future<void> _pickSaveAlbum(
    BuildContext context,
    AppPreferencesState prefs,
    AppPreferencesController controller,
  ) async {
    const presets = ['Frem', 'Frem Studio', 'Camera', 'Pictures'];
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final album in presets)
              ListTile(
                leading: const Icon(Icons.folder_outlined, size: 20),
                title: Text(album),
                trailing: prefs.saveAlbumName == album
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () {
                  controller.setSaveAlbumName(album);
                  Navigator.of(ctx).pop();
                },
              ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined, size: 20),
              title: const Text('Nama Folder Kustom...'),
              onTap: () async {
                Navigator.of(ctx).pop();
                final name = await showDialog<String>(
                  context: context,
                  builder: (_) => _TextInputDialog(
                    title: 'Folder Tujuan Simpan',
                    hint: 'Contoh: Frem Proyek',
                    initialValue: prefs.saveAlbumName,
                  ),
                );
                if (name != null) {
                  controller.setSaveAlbumName(name);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editWatermarkText(
    BuildContext context,
    AppPreferencesState prefs,
    AppPreferencesController controller,
  ) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _TextInputDialog(
        title: 'Teks Watermark',
        hint: 'Contoh: © Studio Anda',
        initialValue: prefs.watermarkText,
      ),
    );
    if (text != null) {
      controller.setWatermarkText(text);
    }
  }

  Future<void> _pickWatermarkPosition(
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
            for (final pos in WatermarkPosition.values)
              ListTile(
                title: Text(_watermarkPosLabel(pos)),
                trailing: prefs.watermarkPosition == pos
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () {
                  controller.setWatermarkPosition(pos);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickGridMode(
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
            for (final mode in EditorGridMode.values)
              ListTile(
                leading: Icon(
                  mode == EditorGridMode.off
                      ? Icons.grid_off_rounded
                      : Icons.grid_on_rounded,
                  size: 20,
                ),
                title: Text(_gridModeLabel(mode)),
                trailing: prefs.defaultGridMode == mode
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () {
                  controller.setDefaultGridMode(mode);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _backupPresets(BuildContext context, WidgetRef ref) async {
    final library = ref.read(photoLibraryProvider);
    if (library.customPresets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum ada preset kustom untuk dicadangkan.'),
        ),
      );
      return;
    }

    final jsonStr =
        ref.read(photoLibraryProvider.notifier).exportCustomPresetsJson();
    await Clipboard.setData(ClipboardData(text: jsonStr));

    try {
      final dir = await getTemporaryDirectory();
      final outFile = File(
        '${dir.path}${Platform.pathSeparator}frem_presets_backup.frempreset.json',
      );
      await outFile.writeAsString(jsonStr, flush: true);
      await Share.shareXFiles(
        [XFile(outFile.path)],
        subject: 'Backup Preset Frem Studio',
        text:
            'Cadangan ${library.customPresets.length} preset kustom Frem Studio (.frempreset.json)',
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('JSON backup preset berhasil disalin ke clipboard.'),
          ),
        );
      }
    }
  }

  Future<void> _importPresetsDialog(BuildContext context, WidgetRef ref) async {
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => const _ImportPresetsJsonDialog(),
    );
    if (raw == null || raw.trim().isEmpty || !context.mounted) return;
    try {
      final count = ref
          .read(photoLibraryProvider.notifier)
          .importCustomPresetsJson(raw.trim());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count > 0
                ? '$count preset kustom berhasil diimpor!'
                : 'Semua preset pada cadangan tersebut sudah ada.',
          ),
        ),
      );
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Format JSON cadangan preset tidak valid.'),
        ),
      );
    }
  }

  Future<void> _confirmClearStorage(BuildContext context, WidgetRef ref) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined),
              title: const Text('Bersihkan Cache Pratinjau Saja'),
              subtitle: const Text('Riwayat edit & preset kustom tetap aman'),
              onTap: () => Navigator.of(ctx).pop('cache'),
            ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(
                Icons.delete_sweep_outlined,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                'Bersihkan Cache + Semua Riwayat Edit',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              subtitle: const Text('Foto asli di galeri HP tidak terhapus'),
              onTap: () => Navigator.of(ctx).pop('all'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;

    await ref.read(appPreferencesProvider.notifier).clearPreviewCache();
    if (choice == 'all') {
      await ref
          .read(photoLibraryProvider.notifier)
          .purgeEditHistory(olderThanDays: 0);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            choice == 'all'
                ? 'Cache & seluruh riwayat edit lokal berhasil dibersihkan.'
                : 'Cache pratinjau berhasil dibersihkan.',
          ),
        ),
      );
    }
  }
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.hint,
    required this.initialValue,
  });

  final String title;
  final String hint;
  final String initialValue;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(context).pop(v),
        decoration: InputDecoration(hintText: widget.hint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _ImportPresetsJsonDialog extends StatefulWidget {
  const _ImportPresetsJsonDialog();

  @override
  State<_ImportPresetsJsonDialog> createState() =>
      _ImportPresetsJsonDialogState();
}

class _ImportPresetsJsonDialogState extends State<_ImportPresetsJsonDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Impor Preset JSON'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _ctrl,
            maxLines: 5,
            decoration: const InputDecoration(
              hintText: 'Tempel isi file .frempreset.json di sini...',
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                if (data?.text != null && mounted) {
                  _ctrl.text = data!.text!;
                }
              },
              icon: const Icon(Icons.content_paste_rounded, size: 16),
              label: const Text('Tempel dari Clipboard'),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('Impor'),
        ),
      ],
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
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FremTypography.mono(
                  fontSize: 12,
                  color:
                      highlightValue ? scheme.primary : scheme.onSurfaceVariant,
                ),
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
