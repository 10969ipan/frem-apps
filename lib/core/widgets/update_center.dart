import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/frem_updates.dart';
import '../services/app_startup.dart';
import 'frem_photo_thumb.dart';

enum _Text {
  title('Pembaruan Aplikasi', 'App updates', 'アプリの更新', '应用更新', '앱 업데이트'),
  news('Kabar dari Frem', 'Frem news', 'Fremからのお知らせ', 'Frem 动态', 'Frem 소식'),
  installed(
    'Pembaruan terpasang',
    'Update installed',
    '更新しました',
    '更新已安装',
    '업데이트 설치 완료',
  ),
  recommended(
    'Pembaruan direkomendasikan',
    'Update recommended',
    'アップデートを推奨',
    '建议更新',
    '업데이트 권장',
  ),
  download(
    'Unduh APK dari GitHub',
    'Download APK from GitHub',
    'GitHubからAPKをダウンロード',
    '从 GitHub 下载 APK',
    'GitHub에서 APK 다운로드',
  ),
  later('Nanti saja', 'Not now', 'あとで', '暂不更新', '나중에'),
  check('Periksa pembaruan', 'Check for updates', '更新を確認', '检查更新', '업데이트 확인'),
  current(
    'Frem sudah terbaru',
    'Frem is up to date',
    '最新バージョンです',
    '已是最新版本',
    '최신 버전입니다',
  ),
  failed(
    'Belum dapat memeriksa pembaruan.',
    'Could not check for updates.',
    '更新を確認できません。',
    '无法检查更新。',
    '업데이트를 확인할 수 없습니다.',
  ),
  browser(
    'Tidak dapat membuka unduhan.',
    'Unable to open download.',
    'ダウンロードできません。',
    '无法打开下载。',
    '다운로드를 열 수 없습니다.',
  );

  const _Text(this.id, this.en, this.ja, this.zh, this.ko);
  final String id, en, ja, zh, ko;
  String call(BuildContext context) =>
      switch (Localizations.localeOf(context).languageCode) {
        'id' => id,
        'ja' => ja,
        'zh' => zh,
        'ko' => ko,
        _ => en,
      };
}

class UpdateGate extends ConsumerStatefulWidget {
  const UpdateGate({required this.child, super.key});
  final Widget child;
  @override
  ConsumerState<UpdateGate> createState() => _GateState();
}

class _GateState extends ConsumerState<UpdateGate> with WidgetsBindingObserver {
  FremRelease? pending;
  GoRouter? router;
  bool showing = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || defaultTargetPlatform != TargetPlatform.android) return;
      router = GoRouter.of(context);
      router!.routerDelegate.addListener(schedule);
      final service = ref.read(updatesProvider);
      final returning = ref.read(startupProvider).completed;
      try {
        pending = await service.installedNews(returning: returning);
      } catch (_) {
        // Network checks remain available if bundled news cannot be loaded.
      }
      if (!mounted) return;
      final hasNews = pending != null;
      if (hasNews) present();
      await service.check();
      if (!mounted || !returning || hasNews || showing) return;
      if (service.release?.newer == true) {
        pending = service.release;
        present();
      }
    });
  }

  @override
  void dispose() {
    router?.routerDelegate.removeListener(schedule);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) schedule();
  }

  void schedule() {
    if (!mounted || pending == null || showing) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) present();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool get atHome =>
      mounted &&
      router?.routeInformationProvider.value.uri.path == '/home' &&
      ModalRoute.of(context)?.isCurrent == true &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  Future<void> present() async {
    final item = pending;
    if (item == null || showing || !atHome) return;
    showing = true;
    final service = ref.read(updatesProvider);
    try {
      if (item.newer && !await service.claimPrompt(item, ready: () => atHome)) {
        if (atHome) pending = null;
        return;
      }
      if (!mounted) return;
      pending = null;
      final sheet = showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Notice(item, popup: true),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    item.newer
                        ? _Text.later(ctx)
                        : MaterialLocalizations.of(ctx).closeButtonLabel,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (!item.newer) await service.markInstalled();
      await sheet;
    } finally {
      showing = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class UpdateRow extends ConsumerWidget {
  const UpdateRow({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(updatesProvider).release;
    final newer = item?.newer == true;
    return ListTile(
      leading: Badge(
        isLabelVisible: newer,
        backgroundColor: Theme.of(context).colorScheme.primary,
        child: Icon(
          Icons.system_update_rounded,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : Theme.of(context).colorScheme.onSurface,
        ),
      ),
      title: Text(_Text.title(context)),
      subtitle: Text(
        newer
            ? '${_Text.recommended(context)} · v${item!.version}'
            : 'v$installedVersion',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(
        context,
        rootNavigator: true,
      ).push(MaterialPageRoute<void>(builder: (_) => const _UpdatePage())),
    );
  }
}

class _UpdatePage extends ConsumerWidget {
  const _UpdatePage();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updates = ref.watch(updatesProvider);
    final item = updates.release;
    return Scaffold(
      appBar: AppBar(title: Text(_Text.title(context))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Center(child: FremLogo(height: 42)),
            const SizedBox(height: 12),
            const Center(child: Text('v$installedVersion')),
            const SizedBox(height: 24),
            if (updates.busy)
              const LinearProgressIndicator()
            else if (updates.failed)
              Text(_Text.failed(context), textAlign: TextAlign.center)
            else if (item != null && !item.newer)
              Text(_Text.current(context), textAlign: TextAlign.center),
            if (item != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: _Notice(item),
                ),
              ),
            TextButton.icon(
              onPressed: updates.busy
                  ? null
                  : () => updates.check(manual: true),
              icon: const Icon(Icons.refresh),
              label: Text(_Text.check(context)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.item, {this.popup = false});
  final FremRelease item;
  final bool popup;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (popup)
          const Padding(
            padding: EdgeInsets.only(bottom: 20),
            child: Center(child: FremLogo(height: 32)),
          ),
        if (popup && !item.newer)
          Text(_Text.installed(context), style: text.titleLarge),
        if (item.newer)
          Text(_Text.recommended(context), style: text.titleLarge),
        const SizedBox(height: 8),
        Text(
          '${_Text.news(context)} · v${item.version}',
          style: text.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(item.message(Localizations.localeOf(context).languageCode)),
        if (item.newer) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.download),
            label: Text(_Text.download(context)),
            onPressed: () async {
              var opened = false;
              try {
                opened =
                    await const MethodChannel(
                      'com.frem.frem/updates',
                    ).invokeMethod<bool>('download', item.version) ??
                    false;
              } on PlatformException {
                opened = false;
              } on MissingPluginException {
                opened = false;
              }
              if (!context.mounted) return;
              if (!opened) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(_Text.browser(context))));
              } else if (popup) {
                Navigator.pop(context);
              }
            },
          ),
        ],
      ],
    );
  }
}
