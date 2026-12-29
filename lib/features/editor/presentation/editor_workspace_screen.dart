import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/engine/edit_history_controller.dart';
import '../../../core/l10n/app_localizations.dart';
import '../background_removal/presentation/background_removal_panel.dart';
import '../color_hsl/presentation/color_hsl_panel.dart';
import '../lens_raw/presentation/lens_raw_panel.dart';
import '../light_curve/presentation/light_curve_panel.dart';
import '../masking/presentation/masking_panel.dart';
import '../presets/presentation/presets_panel.dart';

enum EditorToolTab { light, color, masking, lens, presets }

class EditorWorkspaceScreen extends ConsumerStatefulWidget {
  const EditorWorkspaceScreen({required this.photoId, super.key});

  final String photoId;

  @override
  ConsumerState<EditorWorkspaceScreen> createState() =>
      _EditorWorkspaceScreenState();
}

class _EditorWorkspaceScreenState extends ConsumerState<EditorWorkspaceScreen> {
  EditorToolTab _activeTab = EditorToolTab.presets;
  bool _showBackgroundRemoval = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final history = ref.watch(editHistoryProvider);
    final historyCtrl = ref.read(editHistoryProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.appName),
            const SizedBox(width: FremSpacing.gutterXs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(FremRadius.sm),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text('DNG', style: FremTypography.mono(fontSize: 11)),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo_rounded, size: 20),
            onPressed: history.canUndo ? historyCtrl.undo : null,
          ),
          IconButton(
            icon: const Icon(Icons.redo_rounded, size: 20),
            onPressed: history.canRedo ? historyCtrl.redo : null,
          ),
          Padding(
            padding: const EdgeInsets.only(right: FremSpacing.gutterSm),
            child: FilledButton(
              onPressed: () => context.push('/export/${widget.photoId}'),
              child: Text(l10n.exportAction),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Central GPU Texture Canvas Stage
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(FremSpacing.pageMargin),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(FremRadius.lg),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Center(
                child: Text(
                  'GPU Texture Canvas · ${widget.photoId}',
                  style: FremTypography.mono(color: scheme.onSurfaceVariant),
                ),
              ),
            ),
          ),
          // Bottom Precision Control Deck
          Container(
            padding: const EdgeInsets.fromLTRB(
              FremSpacing.pageMargin,
              FremSpacing.gutterSm,
              FremSpacing.pageMargin,
              FremSpacing.gutterSm,
            ),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(FremRadius.lg),
              ),
              border: Border(top: BorderSide(color: scheme.outlineVariant)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildActivePanel(),
                  const SizedBox(height: FremSpacing.gutterSm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ToolTabButton(
                        icon: Icons.wb_sunny_outlined,
                        label: l10n.tabLight,
                        selected: _activeTab == EditorToolTab.light,
                        onTap: () => setState(() {
                          _showBackgroundRemoval = false;
                          _activeTab = EditorToolTab.light;
                        }),
                      ),
                      _ToolTabButton(
                        icon: Icons.palette_outlined,
                        label: l10n.tabColor,
                        selected: _activeTab == EditorToolTab.color,
                        onTap: () => setState(() {
                          _showBackgroundRemoval = false;
                          _activeTab = EditorToolTab.color;
                        }),
                      ),
                      _ToolTabButton(
                        icon: Icons.layers_outlined,
                        label: l10n.tabMasking,
                        selected: _activeTab == EditorToolTab.masking,
                        onTap: () => setState(() {
                          _showBackgroundRemoval = false;
                          _activeTab = EditorToolTab.masking;
                        }),
                      ),
                      _ToolTabButton(
                        icon: Icons.camera_outlined,
                        label: l10n.tabLens,
                        selected: _activeTab == EditorToolTab.lens,
                        onTap: () => setState(() {
                          _showBackgroundRemoval = false;
                          _activeTab = EditorToolTab.lens;
                        }),
                      ),
                      _ToolTabButton(
                        icon: Icons.style_outlined,
                        label: l10n.tabPreset,
                        selected: _activeTab == EditorToolTab.presets,
                        onTap: () => setState(() {
                          _showBackgroundRemoval = false;
                          _activeTab = EditorToolTab.presets;
                        }),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivePanel() {
    if (_activeTab == EditorToolTab.masking && _showBackgroundRemoval) {
      return BackgroundRemovalPanel(
        onClose: () => setState(() => _showBackgroundRemoval = false),
      );
    }

    return switch (_activeTab) {
      EditorToolTab.light => const LightCurvePanel(),
      EditorToolTab.color => const ColorHslPanel(),
      EditorToolTab.masking => MaskingPanel(
          onOpenBackgroundRemoval: () =>
              setState(() => _showBackgroundRemoval = true),
        ),
      EditorToolTab.lens => const LensRawPanel(),
      EditorToolTab.presets => const PresetsPanel(),
    };
  }
}

class _ToolTabButton extends StatelessWidget {
  const _ToolTabButton({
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
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;

    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.base),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
