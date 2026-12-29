import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/engine/on_device_ai_engine.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/l10n/frem_l10n_ext.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/models/photo_asset.dart';
import '../../../../core/models/preset_change_summary.dart';
import '../../../../core/services/photo_library_provider.dart';
import '../../../../core/widgets/frem_photo_thumb.dart';
import '../../../../core/widgets/frem_slider.dart';
import '../../../../core/widgets/preset_details_sheet.dart';

/// 3D LUT Presets panel (`workspace_editor_utama`) with AI Scene recommendations.
class PresetsPanel extends ConsumerStatefulWidget {
  const PresetsPanel({
    required this.photo,
    this.sceneAnalysis,
    super.key,
  });

  final PhotoAsset photo;
  final FremSceneAnalysis? sceneAnalysis;

  @override
  ConsumerState<PresetsPanel> createState() => _PresetsPanelState();
}

class _PresetsPanelState extends ConsumerState<PresetsPanel> {
  PresetCategory _category = PresetCategory.all;
  EditConfig? _dragStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final allPresets = ref.watch(photoLibraryProvider).allPresets;

    final filtered = allPresets.where((p) {
      if (_category == PresetCategory.all) return true;
      return p.category == _category;
    }).toList();

    final activePreset = allPresets
        .where((p) => p.id == config.preset.presetId)
        .firstOrNull;
    final activeChanges = activePreset != null
        ? PresetChangeSummary.forPreset(activePreset)
        : PresetChangeSummary.fromConfig(config);

    final scene = widget.sceneAnalysis;
    final isEn = l10n.localeName.startsWith('en');

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (scene != null) ...[
          SizedBox(
            height: 28,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                GestureDetector(
                  onTap: () => ctrl.update(scene.suggestedConfig),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(FremRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Symbols.auto_awesome_rounded,
                          size: 12,
                          color: scheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${l10n.trAiSceneRec} · ${isEn ? scene.labelEn : scene.labelId}',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                color: scheme.onPrimaryContainer,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                for (final pid in scene.recommendedPresetIds) ...[
                  Builder(builder: (_) {
                    final rec = allPresets.where((p) => p.id == pid).firstOrNull;
                    if (rec == null) return const SizedBox.shrink();
                    final active = config.preset.presetId == rec.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () {
                          final nextCfg = config.copyWith(
                            preset: PresetAdjustment(
                              presetId: rec.id,
                              intensity: config.preset.intensity,
                              shaderIndex: rec.shaderIndex,
                            ),
                          );
                          ctrl.update(nextCfg);
                          ref.read(photoLibraryProvider.notifier).recordPresetUsage(
                                presetId: rec.id,
                                name: rec.name,
                                shaderIndex: rec.shaderIndex,
                                config: nextCfg,
                              );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? scheme.surfaceContainerHighest
                                : scheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(FremRadius.full),
                            border: Border.all(
                              color: active
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                            ),
                          ),
                          child: Text(
                            rec.name,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  fontSize: 10.5,
                                  color: active
                                      ? scheme.primary
                                      : scheme.onSurface,
                                ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _CategoryPill(
                      label: l10n.filterAll,
                      selected: _category == PresetCategory.all,
                      onTap: () =>
                          setState(() => _category = PresetCategory.all),
                    ),
                    const SizedBox(width: 6),
                    _CategoryPill(
                      label: l10n.filterFilm,
                      selected: _category == PresetCategory.film,
                      onTap: () =>
                          setState(() => _category = PresetCategory.film),
                    ),
                    const SizedBox(width: 6),
                    _CategoryPill(
                      label: l10n.trCategoryPortrait,
                      selected: _category == PresetCategory.portrait,
                      onTap: () =>
                          setState(() => _category = PresetCategory.portrait),
                    ),
                    const SizedBox(width: 6),
                    _CategoryPill(
                      label: l10n.trCategoryCinema,
                      selected: _category == PresetCategory.cinema,
                      onTap: () =>
                          setState(() => _category = PresetCategory.cinema),
                    ),
                    const SizedBox(width: 6),
                    _CategoryPill(
                      label: l10n.filterMono,
                      selected: _category == PresetCategory.mono,
                      onTap: () =>
                          setState(() => _category = PresetCategory.mono),
                    ),
                    const SizedBox(width: 6),
                    _CategoryPill(
                      label: l10n.filterCustom,
                      selected: _category == PresetCategory.custom,
                      onTap: () =>
                          setState(() => _category = PresetCategory.custom),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(FremRadius.full),
              onTap: () => _promptSavePreset(context, config, ctrl),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  '+ ${l10n.savePreset}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: FremSpacing.gutterXs),

        SizedBox(
          height: 92,
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'Belum ada preset kustom — tekan + ${l10n.savePreset}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final preset = filtered[index];
                    final selected = config.preset.presetId == preset.id;
                    final isCustom = preset.category == PresetCategory.custom;
                    return GestureDetector(
                      onTap: () {
                        final EditConfig nextCfg;
                        if (preset.customConfig != null) {
                          nextCfg = preset.customConfig!.copyWith(
                            crop: config.crop,
                          );
                        } else {
                          nextCfg = config.copyWith(
                            preset: PresetAdjustment(
                              presetId: preset.id,
                              intensity: config.preset.intensity,
                              shaderIndex: preset.shaderIndex,
                            ),
                          );
                        }
                        ctrl.update(nextCfg);
                        ref.read(photoLibraryProvider.notifier).recordPresetUsage(
                              presetId: preset.id,
                              name: preset.name,
                              shaderIndex: preset.shaderIndex,
                              config: nextCfg,
                            );
                      },
                      onLongPress: isCustom
                          ? () => _confirmDeletePreset(
                                context,
                                preset,
                                config,
                                ctrl,
                              )
                          : null,
                      child: AnimatedContainer(
                        duration: FremMotion.stateChange,
                        width: 72,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(FremRadius.md),
                          border: Border.all(
                            color: selected
                                ? scheme.primary
                                : scheme.outlineVariant,
                            width: selected ? 1.8 : 1.0,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: ClipRect(
                                    child: SizedBox.expand(
                                      child: FremPhotoThumb(
                                        asset: widget.photo,
                                        cacheWidth: 180,
                                        fit: BoxFit.cover,
                                        presetId: preset.customConfig == null
                                            ? preset.id
                                            : null,
                                        config: preset.customConfig,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  height: 22,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  color: scheme.surfaceContainer,
                                  child: Text(
                                    preset.name,
                                    maxLines: 1,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontSize: 10,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: selected
                                              ? scheme.primary
                                              : scheme.onSurface,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            if (isCustom)
                              Positioned(
                                top: 3,
                                right: 3,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _confirmDeletePreset(
                                    context,
                                    preset,
                                    config,
                                    ctrl,
                                  ),
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.72),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Symbols.close_rounded,
                                      size: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: FremSpacing.gutterXs),

        // Live summary of what the selected preset changes + tap for full breakdown
        InkWell(
          borderRadius: BorderRadius.circular(FremRadius.base),
          onTap: () {
            if (activePreset != null) {
              showStudioPresetDetails(context, activePreset);
            } else {
              showPresetDetailsSheet(
                context: context,
                title: 'Detail Perubahan Aktif',
                changes: activeChanges,
              );
            }
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(FremRadius.base),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(
                  Symbols.info_rounded,
                  size: 13,
                  color: scheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    PresetChangeSummary.compactSummary(activeChanges, maxItems: 3),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontSize: 10.5),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.trDetail,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: scheme.primary,
                      ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),

        FremSlider(
          compact: true,
          label: l10n.filterIntensity,
          valueText: '${(config.preset.intensity * 100).round()}%',
          value: config.preset.intensity,
          min: 0.0,
          max: 1.0,
          onChangeStart: (_) => _dragStart = config,
          onChangeEnd: (_) {
            if (_dragStart != null) {
              ctrl.pushUndoSnapshot(_dragStart!);
              _dragStart = null;
            }
          },
          onChanged: (v) => ctrl.preview(
            config.copyWith(preset: config.preset.copyWith(intensity: v)),
          ),
        ),
      ],
    );
  }

  Future<void> _promptSavePreset(
    BuildContext context,
    EditConfig config,
    EditHistoryController ctrl,
  ) async {
    final savedName = await showDialog<String>(
      context: context,
      builder: (_) => const _SavePresetDialog(),
    );
    if (savedName == null || !mounted) return;

    final preset = ref
        .read(photoLibraryProvider.notifier)
        .saveCustomPreset(savedName, config);
    if (preset.customConfig != null) {
      ctrl.preview(preset.customConfig!);
      ref.read(photoLibraryProvider.notifier).recordPresetUsage(
            presetId: preset.id,
            name: preset.name,
            shaderIndex: preset.shaderIndex,
            config: preset.customConfig!,
          );
    }
    setState(() => _category = PresetCategory.custom);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Preset "${preset.name}" berhasil disimpan.')),
      );
    }
  }

  Future<void> _confirmDeletePreset(
    BuildContext context,
    StudioPreset preset,
    EditConfig config,
    EditHistoryController ctrl,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Preset'),
        content: Text(
          'Hapus preset kustom "${preset.name}"? Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    ref.read(photoLibraryProvider.notifier).deleteCustomPreset(preset.id);
    if (config.preset.presetId == preset.id) {
      ctrl.update(
        config.copyWith(
          preset: const PresetAdjustment(
            presetId: 'natural',
            intensity: 1.0,
            shaderIndex: 0,
          ),
        ),
      );
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Preset "${preset.name}" telah dihapus.')),
      );
    }
  }
}

/// Owns its [TextEditingController] lifecycle so dispose happens strictly AFTER
/// the dialog pop animation completes (fixes controller-used-after-dispose crash).
class _SavePresetDialog extends StatefulWidget {
  const _SavePresetDialog();

  @override
  State<_SavePresetDialog> createState() => _SavePresetDialogState();
}

class _SavePresetDialogState extends State<_SavePresetDialog> {
  final TextEditingController _textCtrl = TextEditingController();

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Simpan Preset Kustom'),
      content: TextField(
        controller: _textCtrl,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (val) => Navigator.of(context).pop(val),
        decoration: const InputDecoration(
          hintText: 'Contoh: Warm Studio',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_textCtrl.text),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: FremMotion.stateChange,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.full),
          border: Border.all(
            color: selected ? scheme.primaryContainer : scheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}
