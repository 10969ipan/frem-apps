import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:frem/core/services/app_startup.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frem/core/widgets/update_center.dart';
import 'package:frem/core/widgets/frem_photo_thumb.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/services/collage_projects.dart';
import 'package:frem/core/services/frem_updates.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'collage survives source deletion and reopen, replaces only its own draft',
    () async {
      final tmp = await Directory.systemTemp.createTemp('collage_test');
      addTearDown(() => tmp.delete(recursive: true));
      final source = await File(
        '${tmp.path}/photo.jpg',
      ).writeAsBytes([17, 32, 88]);
      final first = CollageProjects(() async => tmp);
      addTearDown(first.dispose);
      CollageProject make(String id, String path, double gap) => CollageProject(
        id: id,
        updatedAt: DateTime.now(),
        slots: [path, null, path, null],
        layout: CollageLayout.threeGrid,
        ratio: CollageRatio.portrait45,
        spacing: gap,
        radius: 9,
        color: 0xff112233,
      );
      await first.save(make('1', source.path, 3));
      await first.save(make('2', source.path, 4));
      await source.delete();
      final second = CollageProjects(() async => tmp);
      addTearDown(second.dispose);
      await second.ready;
      final restored = second.state.firstWhere((p) => p.id == '1');
      expect(restored.layout, CollageLayout.threeGrid);
      expect(restored.ratio, CollageRatio.portrait45);
      expect(restored.color, 0xff112233);
      expect(restored.slots[1], isNull);
      final path = restored.slots.first!;
      expect(await File(path).readAsBytes(), [17, 32, 88]);
      await Future.wait([
        second.save(make('1', path, 7)),
        second.save(make('1', path, 12)),
      ]);
      expect(second.state.length, 2);
      expect(second.state.first.spacing, 12);
      await expectLater(
        second.save(make('1', source.path, 2)),
        throwsA(isA<FileSystemException>()),
      );
      expect(second.state.first.spacing, 12);
      await second.remove('1');
      expect(await File(path).exists(), isFalse);
      expect(await File(second.state.single.slots.first!).exists(), isTrue);
    },
  );

  test(
    'update checks cache, retry manually, and show once per new build',
    () async {
      var count = 0;
      var build = installedBuild + 1;
      Future<String> fetch() async {
        count++;
        return jsonEncode({
          'version': '1.3.1-beta.$build',
          'build': build,
          'news': {'en': 'Hello', 'id': 'Halo'},
        });
      }

      final first = FremUpdates(fetch: fetch);
      await first.check();
      expect(first.failed, isFalse);
      expect(first.release!.message('id'), 'Halo');
      expect(await first.claimPrompt(first.release!), isTrue);
      final second = FremUpdates(fetch: fetch);
      await second.check();
      expect(count, 1);
      expect(await second.claimPrompt(second.release!), isFalse);
      build++;
      await second.check(manual: true);
      expect(count, 2);
      expect(await second.claimPrompt(second.release!), isTrue);
      final offline = FremUpdates(
        fetch: () async => throw const SocketException('offline'),
      );
      await offline.check(manual: true);
      expect(offline.failed, isTrue);
      expect(offline.release!.build, installedBuild + 2);
      expect(await offline.claimPrompt(offline.release!), isFalse);
    },
  );
  testWidgets('Returning users get a single offline notice at home', (
    tester,
  ) async {
    final service = FremUpdates(
      fetch: () async => throw const SocketException('offline'),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() => rootBundle.loadString(newsAsset));
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, state) =>
              const UpdateGate(child: Scaffold(body: Text('Home'))),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          updatesProvider.overrideWith((_) => service),
          startupProvider.overrideWithValue(const AppStartup(completed: true)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('Update installed'), findsOneWidget);
    expect(find.text('Download APK from GitHub'), findsNothing);
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();
    expect(await service.installedNews(returning: true), isNull);
  });
  test(
    'Offline upgrade news is separate from an already seen recommendation',
    () async {
      SharedPreferences.setMockInitialValues({
        FremUpdates.installedKey: installedBuild - 1,
        FremUpdates.seenKey: installedBuild,
      });
      final service = FremUpdates(
        fetch: () async => throw const SocketException('offline'),
      );
      expect(
        (await service.installedNews(returning: true))!.version,
        installedVersion,
      );
      await service.markInstalled();
      expect(await FremUpdates().installedNews(returning: true), isNull);
    },
  );
  test('Fresh install skips upgrade notice across restarts', () async {
    final service = FremUpdates();
    expect(await service.installedNews(returning: false), isNull);
    expect(await service.installedNews(returning: true), isNull);
  });
  test(
    'bundled news matches installed version and invalid tags are rejected',
    () async {
      final service = FremUpdates(fetch: () async => '{}');
      await service.check();
      expect(service.failed, isTrue);
      expect(service.release!.version, installedVersion);
      expect(service.release!.build, installedBuild);
      expect(service.release!.news.length, 5);
      expect(await service.claimPrompt(service.release!), isFalse);
      expect(
        () => FremRelease.fromJson({
          'build': 9,
          'version': 'bad/path',
          'news': {'en': 'Hi'},
        }),
        throwsFormatException,
      );
    },
  );
  testWidgets(
    'settings shows the complete logo and cached news after dismissal',
    (tester) async {
      final service = FremUpdates(
        fetch: () async => jsonEncode({
          'version': '1.3.1-beta.1',
          'build': installedBuild + 1,
          'news': {'en': 'New tools'},
        }),
      );
      await tester.runAsync(() async {
        await service.check();
        expect(await service.claimPrompt(service.release!), isTrue);
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [updatesProvider.overrideWith((_) => service)],
          child: const MaterialApp(home: Scaffold(body: UpdateRow())),
        ),
      );
      await tester.tap(find.text('App updates'));
      await tester.pumpAndSettle();
      expect(find.byType(FremLogo), findsOneWidget);
      expect(find.text('New tools'), findsOneWidget);
      expect(find.text('Download APK from GitHub'), findsOneWidget);
      expect(find.text('Check for updates'), findsOneWidget);
    },
  );
}
