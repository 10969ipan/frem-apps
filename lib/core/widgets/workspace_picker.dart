import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../l10n/frem_l10n_ext.dart';
import '../services/app_startup.dart';

extension WorkspaceLabel on WorkspaceMode {
  String get label => this == WorkspaceMode.basic ? 'Basic' : 'Studio';
}

Future<bool> pickWorkspace(BuildContext context) async {
  return await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const _WorkspacePicker(),
      ) ??
      false;
}

class _WorkspacePicker extends ConsumerStatefulWidget {
  const _WorkspacePicker();

  @override
  ConsumerState<_WorkspacePicker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_WorkspacePicker> {
  bool saving = false;
  bool failed = false;

  Future<void> select(WorkspaceMode mode) async {
    if (saving) return;
    setState(() {
      saving = true;
      failed = false;
    });
    final ok = await ref.read(workspaceProvider.notifier).select(mode);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        saving = false;
        failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final current = ref.watch(workspaceProvider);
    return PopScope(
      canPop: !saving,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.trWorkspace, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(l.trWorkspaceHint),
              if (failed)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l.trWorkspaceFailed,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              const SizedBox(height: 12),
              for (final mode in WorkspaceMode.values)
                Semantics(
                  selected: current == mode,
                  inMutuallyExclusiveGroup: true,
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 24,
                      ),
                      selectedColor: theme.brightness == Brightness.dark
                          ? Colors.white
                          : theme.colorScheme.onSurface,
                      selectedTileColor:
                          theme.colorScheme.surfaceContainerHighest,
                      titleTextStyle: theme.textTheme.titleLarge,
                      leading: Icon(
                        mode == WorkspaceMode.basic
                            ? Icons.auto_awesome_outlined
                            : Icons.tune,
                        size: 30,
                      ),
                      title: Text(mode.label),
                      subtitle: Text(
                        mode == WorkspaceMode.basic
                            ? l.trBasicTools
                            : l.trStudioTools,
                      ),
                      selected: current == mode,
                      trailing: current == mode
                          ? const Icon(Icons.check_circle)
                          : const Icon(Icons.chevron_right),
                      onTap: saving ? null : () => select(mode),
                    ),
                  ),
                ),
              if (saving) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
