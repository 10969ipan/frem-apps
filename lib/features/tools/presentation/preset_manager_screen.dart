import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/models/preset_change_summary.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/preset_details_sheet.dart';

/// Preset Manager screen (`/tools/presets`) — manage Custom Presets (rename,
/// delete, apply) and inspect Built-in Studio Presets.
class PresetManagerScreen extends ConsumerWidget {
  const PresetManagerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final library = ref.watch(photoLibraryProvider);
    final custom = library.customPresets;
    final builtIn = StudioPreset.builtIn;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Preset'),
        actions: [
          IconButton(
            tooltip: 'Backup Preset (Salin JSON)',
            icon: const Icon(Icons.upload_file_outlined, size: 20),
            onPressed: () async {
              if (custom.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Belum ada preset kustom untuk dibackup.'),
                  ),
                );
                return;
              }
              final jsonStr = ref
                  .read(photoLibraryProvider.notifier)
                  .exportCustomPresetsJson();
              await Clipboard.setData(ClipboardData(text: jsonStr));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Backup ${custom.length} preset kustom disalin ke clipboard.',
                    ),
                  ),
                );
              }
            },
          ),
          IconButton(
            tooltip: 'Impor Preset dari Clipboard',
            icon: const Icon(Icons.download_outlined, size: 20),
            onPressed: () async {
              final clip = await Clipboard.getData(Clipboard.kTextPlain);
              if (clip?.text == null || clip!.text!.trim().isEmpty) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Clipboard kosong. Salin JSON backup dulu.'),
                    ),
                  );
                }
                return;
              }
              try {
                final count = ref
                    .read(photoLibraryProvider.notifier)
                    .importCustomPresetsJson(clip.text!.trim());
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        count > 0
                            ? '$count preset kustom berhasil diimpor!'
                            : 'Semua preset pada cadangan sudah tersedia.',
                      ),
                    ),
                  );
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Isi clipboard bukan JSON preset Frem.'),
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(FremSpacing.pageMargin),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Preset Kustom',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                '${custom.length} Preset',
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: FremSpacing.gutterSm),
          if (custom.isEmpty)
            Container(
              padding: const EdgeInsets.all(FremSpacing.gutterLg),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(FremRadius.lg),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.style_outlined,
                    size: 28,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: FremSpacing.gutterXs),
                  Text(
                    'Belum ada preset kustom',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Simpan setelan edit Anda dari tab Preset di Studio Editor untuk menggunakannya kembali di foto lain.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(FremRadius.lg),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < custom.length; i++) ...[
                    if (i > 0) const Divider(),
                    ListTile(
                      leading: Icon(Icons.bookmark_outline_rounded,
                          color: scheme.primary),
                      title: Text(custom[i].name),
                      subtitle: Text(
                        _describePreset(custom[i]),
                        style: FremTypography.mono(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Detail Perubahan',
                            icon: const Icon(Icons.info_outline_rounded, size: 18),
                            onPressed: () =>
                                showStudioPresetDetails(context, custom[i]),
                          ),
                          IconButton(
                            tooltip: 'Ubah Nama',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () async {
                              final renamed = await showDialog<String>(
                                context: context,
                                builder: (_) => _RenamePresetDialog(
                                  initialName: custom[i].name,
                                ),
                              );
                              if (renamed != null) {
                                ref
                                    .read(photoLibraryProvider.notifier)
                                    .renameCustomPreset(custom[i].id, renamed);
                              }
                            },
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: scheme.error,
                            ),
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Hapus Preset'),
                                  content: Text(
                                    'Hapus preset kustom "${custom[i].name}"?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(false),
                                      child: const Text('Batal'),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            Theme.of(ctx).colorScheme.error,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(true),
                                      child: const Text('Hapus'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                final name = custom[i].name;
                                ref
                                    .read(photoLibraryProvider.notifier)
                                    .deleteCustomPreset(custom[i].id);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Preset "$name" telah dihapus.',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                        ],
                      ),
                      onTap: () => _applyPresetToPhoto(context, ref, custom[i]),
                    ),
                  ],
                ],
              ),
            ),

          const SizedBox(height: FremSpacing.gutterLg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Preset Bawaan Studio',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                '${builtIn.length} LUT',
                style: FremTypography.mono(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: FremSpacing.gutterSm),
          Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(FremRadius.lg),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              children: [
                for (var i = 0; i < builtIn.length; i++) ...[
                  if (i > 0) const Divider(),
                  ListTile(
                    leading: const Icon(Icons.auto_awesome_outlined, size: 19),
                    title: Text(builtIn[i].name),
                    subtitle: Text(
                      PresetChangeSummary.compactSummary(
                        PresetChangeSummary.forPreset(builtIn[i]),
                        maxItems: 2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                          ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Detail Perubahan',
                          icon: const Icon(Icons.info_outline_rounded, size: 18),
                          onPressed: () =>
                              showStudioPresetDetails(context, builtIn[i]),
                        ),
                        const Icon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                    onTap: () => _applyPresetToPhoto(context, ref, builtIn[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _describePreset(StudioPreset preset) {
    final items = PresetChangeSummary.forPreset(preset);
    return PresetChangeSummary.compactSummary(items, maxItems: 3);
  }

  Future<void> _applyPresetToPhoto(
    BuildContext context,
    WidgetRef ref,
    StudioPreset preset,
  ) async {
    final lib = ref.read(photoLibraryProvider);
    var target = lib.photos.firstOrNull;
    target ??= await ref.read(photoLibraryProvider.notifier).importFromGallery();
    if (target == null || !context.mounted) return;

    final nextCfg = preset.customConfig ??
        lib.configFor(target.id).copyWith(
              preset: PresetAdjustment(
                presetId: preset.id,
                intensity: 0.85,
                shaderIndex: preset.shaderIndex,
              ),
            );
    ref.read(photoLibraryProvider.notifier).savePhotoConfig(target.id, nextCfg);
    if (context.mounted) {
      context.push('/editor/${target.id}');
    }
  }
}

class _RenamePresetDialog extends StatefulWidget {
  const _RenamePresetDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenamePresetDialog> createState() => _RenamePresetDialogState();
}

class _RenamePresetDialogState extends State<_RenamePresetDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah Nama Preset'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(context).pop(v),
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
