import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/app_startup.dart';
import '../../../core/widgets/workspace_picker.dart';
import 'welcome_layout.dart';

Future<void> enterStudio(BuildContext context) async {
  final result = await Navigator.of(
    context,
  ).push<bool>(MaterialPageRoute(builder: (_) => const _ModePage()));
  if (result == true && context.mounted) context.go('/home');
}

class _ModePage extends ConsumerStatefulWidget {
  const _ModePage();
  @override
  ConsumerState<_ModePage> createState() => _ModeState();
}

class _ModeState extends ConsumerState<_ModePage> {
  WorkspaceMode mode = WorkspaceMode.basic;
  bool saving = false, failed = false;
  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    final ok = await ref
        .read(workspaceProvider.notifier)
        .select(
          mode,
          onboardingLanguage: ref
              .read(appPreferencesProvider)
              .locale
              .languageCode,
        );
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
    final code = l.localeName.split('_').first;
    return PopScope(
      canPop: !saving,
      child: WelcomePage(
        title: l.trChooseWorkspace,
        description: words(
          code,
          'Keduanya gratis. Kamu bisa beralih kapan saja.',
          'Both are free. Switch any time.',
          'どちらも無料で、いつでも切り替えられます。',
          '两种模式均免费，可随时切换。',
          '둘 다 무료이며 언제든 전환할 수 있어요.',
        ),
        back: saving ? null : () => Navigator.pop(context),
        content: Column(
          children: [
            for (final option in WorkspaceMode.values) card(option, l),
          ],
        ),
        button: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (failed)
              Text(
                l.trWorkspaceFailed,
                style: const TextStyle(color: Colors.redAccent),
              ),
            WelcomeButton(
              words(
                code,
                'Mulai dengan ${mode.label}',
                'Start with ${mode.label}',
                '${mode.label} で始める',
                '使用 ${mode.label} 开始',
                '${mode.label} 시작하기',
              ),
              saving ? null : save,
            ),
          ],
        ),
      ),
    );
  }

  Widget card(WorkspaceMode option, AppLocalizations l) {
    final active = mode == option;
    final basic = option == WorkspaceMode.basic;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Semantics(
        selected: active,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: const Color(0xff101012),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              width: active ? 2 : 1,
              color: active ? Colors.white : Colors.white24,
            ),
          ),
          child: InkWell(
            onTap: saving ? null : () => setState(() => mode = option),
            child: Column(
              children: [
                Image.asset(
                  'assets/welcome/${option.name}.webp',
                  width: double.infinity,
                  height: (MediaQuery.sizeOf(context).height * .13).clamp(
                    65,
                    132,
                  ),
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 14,
                  ),
                  leading: Icon(
                    basic ? Icons.auto_awesome_outlined : Icons.tune,
                    color: Colors.white,
                  ),
                  title: Text(
                    option.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  subtitle: Text(basic ? l.trBasicTools : l.trStudioTools),
                  trailing: Icon(
                    active ? Icons.check_circle : Icons.circle_outlined,
                    color: active ? Colors.white : Colors.white60,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
