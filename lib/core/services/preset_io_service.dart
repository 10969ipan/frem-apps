import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme/frem_tokens.dart';
import '../../app/theme/frem_typography.dart';
import '../l10n/app_localizations.dart';
import '../l10n/frem_l10n_ext.dart';
import '../models/edit_config.dart';
import '../models/preset_change_summary.dart';
import 'photo_library_provider.dart';

enum PresetExportFormat { fremJson, lightroomXmp }

/// Handles selective custom-preset Backup (checklist + `.json` OR Adobe Lightroom `.xmp`)
/// and File Upload Import (`.json` / `.xmp`) via `file_picker`.
abstract final class FremPresetIoService {
  /// Opens a clean checklist dialog so the user chooses WHICH custom presets to export
  /// and whether to export as Frem `.json` or Adobe Lightroom `.xmp`.
  static Future<void> showSelectiveBackupDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = AppLocalizations.of(context);
    final library = ref.read(photoLibraryProvider);
    final custom = library.customPresets;

    if (custom.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${l10n.trCustomPresets}: 0'),
        ),
      );
      return;
    }

    final result = await showDialog<({Set<String> ids, PresetExportFormat format})>(
      context: context,
      builder: (_) => _SelectiveBackupDialog(presets: custom),
    );
    if (result == null || result.ids.isEmpty || !context.mounted) return;

    final chosen = custom.where((p) => result.ids.contains(p.id)).toList();
    final libCtrl = ref.read(photoLibraryProvider.notifier);

    try {
      final dir = await getTemporaryDirectory();
      final outFiles = <XFile>[];

      if (result.format == PresetExportFormat.fremJson) {
        final jsonStr = libCtrl.exportCustomPresetsJson(onlyIds: result.ids);
        final fileName = chosen.length == 1
            ? '${_safeFileName(chosen.first.name)}.frempreset.json'
            : 'frem_presets_${chosen.length}.frempreset.json';
        final f = File('${dir.path}${Platform.pathSeparator}$fileName');
        await f.writeAsString(jsonStr, flush: true);
        outFiles.add(XFile(f.path));
      } else {
        // Export each selected preset as an Adobe Lightroom `.xmp` file
        for (final preset in chosen) {
          final xmpStr = libCtrl.exportPresetToLightroomXmp(preset);
          final f = File(
            '${dir.path}${Platform.pathSeparator}${_safeFileName(preset.name)}.xmp',
          );
          await f.writeAsString(xmpStr, flush: true);
          outFiles.add(XFile(f.path));
        }
      }

      await Share.shareXFiles(
        outFiles,
        subject: result.format == PresetExportFormat.lightroomXmp
            ? 'Adobe Lightroom Preset (.xmp) — Frem Studio'
            : 'Frem Preset Backup (.json)',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup error: $e')),
        );
      }
    }
  }

  /// Opens the device File Picker to upload a `.json` (Frem) or `.xmp` (Adobe Lightroom) preset file.
  static Future<void> importPresetFromFile(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.any,
        allowMultiple: true,
        withData: true,
      );
      if (picked == null || picked.files.isEmpty || !context.mounted) return;

      final libCtrl = ref.read(photoLibraryProvider.notifier);
      var totalImported = 0;
      var invalidFiles = 0;

      for (final f in picked.files) {
        String? content;
        if (f.bytes != null) {
          content = utf8.decode(f.bytes!, allowMalformed: true);
        } else if (f.path != null && File(f.path!).existsSync()) {
          content = await File(f.path!).readAsString();
        }
        if (content == null || content.trim().isEmpty) {
          invalidFiles++;
          continue;
        }
        try {
          totalImported += libCtrl.importPresetFileContent(
            content: content,
            fileName: f.name,
          );
        } catch (_) {
          invalidFiles++;
        }
      }

      if (!context.mounted) return;
      final msg = totalImported > 0
          ? '$totalImported preset berhasil diimpor!'
          : (invalidFiles > 0
              ? 'File bukan format preset .json (Frem) atau .xmp (Lightroom) yang valid.'
              : 'Preset pada file tersebut sudah ada.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuka file preset: $e')),
        );
      }
    }
  }

  static String _safeFileName(String raw) {
    final clean = raw.trim().replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_');
    return clean.isEmpty ? 'frem_preset' : clean;
  }
}

class _SelectiveBackupDialog extends StatefulWidget {
  const _SelectiveBackupDialog({required this.presets});

  final List<StudioPreset> presets;

  @override
  State<_SelectiveBackupDialog> createState() => _SelectiveBackupDialogState();
}

class _SelectiveBackupDialogState extends State<_SelectiveBackupDialog> {
  late final Set<String> _selectedIds;
  PresetExportFormat _format = PresetExportFormat.fremJson;

  @override
  void initState() {
    super.initState();
    _selectedIds = widget.presets.map((p) => p.id).toSet();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final allSelected = _selectedIds.length == widget.presets.length;

    return AlertDialog(
      title: Text(l10n.trBackupPresetsTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Format selector: Frem (.json) vs Adobe Lightroom (.xmp)
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(FremRadius.full),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () =>
                          setState(() => _format = PresetExportFormat.fremJson),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _format == PresetExportFormat.fremJson
                              ? scheme.primaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(FremRadius.full),
                        ),
                        child: Text(
                          'Frem (.json)',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: _format == PresetExportFormat.fremJson
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(
                        () => _format = PresetExportFormat.lightroomXmp,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _format == PresetExportFormat.lightroomXmp
                              ? scheme.primaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(FremRadius.full),
                        ),
                        child: Text(
                          'Lightroom (.xmp)',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: _format == PresetExportFormat.lightroomXmp
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_selectedIds.length} / ${widget.presets.length} ${l10n.trSelectedCountSuffix}',
                  style: FremTypography.mono(
                    fontSize: 11,
                    color: scheme.primary,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (allSelected) {
                        _selectedIds.clear();
                      } else {
                        _selectedIds
                            .addAll(widget.presets.map((p) => p.id));
                      }
                    });
                  },
                  child: Text(l10n.selectAll),
                ),
              ],
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.presets.length,
                itemBuilder: (ctx, i) {
                  final p = widget.presets[i];
                  final checked = _selectedIds.contains(p.id);
                  return CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: checked,
                    title: Text(p.name),
                    subtitle: Text(
                      PresetChangeSummary.compactSummary(
                        PresetChangeSummary.forPreset(p),
                        maxItems: 2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selectedIds.add(p.id);
                        } else {
                          _selectedIds.remove(p.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.trCancel),
        ),
        FilledButton(
          onPressed: _selectedIds.isEmpty
              ? null
              : () => Navigator.of(context).pop((
                    ids: Set<String>.from(_selectedIds),
                    format: _format,
                  )),
          child: Text('${l10n.trExport} (${_selectedIds.length})'),
        ),
      ],
    );
  }
}
