import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/app/app.dart';
import 'package:frem/core/engine/detail_blur.dart';
import 'package:frem/core/engine/photo_proxy_loader.dart';
import 'package:frem/core/models/photo_asset.dart';
import 'package:frem/core/services/app_startup.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> launch(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final startup = await AppStartup.load();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [startupProvider.overrideWithValue(startup)],
        child: const FremApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets('reduced motion holds the first photo until a swipe', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await launch(tester);
    await tester.pump(const Duration(seconds: 12));
    expect(find.byKey(const ValueKey('mountain')), findsOneWidget);
    await tester.fling(find.byType(Scaffold).first, const Offset(140, 0), 600);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('meadow')), findsOneWidget);
  });

  for (final action in ['default', 'continue']) {
    testWidgets('onboarding runs once after $action', (tester) async {
      if (action == 'continue') {
        tester.view.physicalSize = const Size(480, 800);
        tester.view.devicePixelRatio = 1.5;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      }
      await launch(tester);
      expect(find.text('Mulai'), findsOneWidget);
      expect(find.byKey(const ValueKey('mountain')), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('city')), findsOneWidget);
      await tester.fling(
        find.byType(Scaffold).first,
        const Offset(-140, 0),
        600,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('portrait')), findsOneWidget);
      await tester.tap(find.text('Mulai'));
      await tester.pumpAndSettle();
      if (action == 'continue') {
        await tester.tap(find.text('English'));
        await tester.pumpAndSettle();
      }
      await tester.tap(
        find.text(action == 'continue' ? 'Continue' : 'Lanjutkan'),
      );
      await tester.pumpAndSettle();
      expect((await AppStartup.load()).completed, isFalse);
      await tester.tap(
        find.text(
          action == 'continue' ? 'Start with Basic' : 'Mulai dengan Basic',
        ),
      );
      await tester.pumpAndSettle();
      expect((await AppStartup.load()).workspace, WorkspaceMode.basic);
      final home = find.text(
        action == 'default' ? 'Hasil Edit Terakhir' : 'Recent Edits',
      );
      expect(home, findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(home, findsOneWidget);
      await launch(tester);
      expect(home, findsOneWidget);
      expect(
        find.text(action == 'default' ? 'Alat cepat' : 'Quick tools'),
        findsOneWidget,
      );
      expect(find.text('Mulai'), findsNothing);
    });
  }

  test('migrates old installs and honors unfinished onboarding', () async {
    SharedPreferences.setMockInitialValues({'frem_locale': 'en'});
    final previous = await AppStartup.load();
    expect(previous.completed, isTrue);
    expect(previous.workspace, WorkspaceMode.studio);
    expect(previous.locale.languageCode, 'en');
    SharedPreferences.setMockInitialValues({'frem_saved_configs': '{}'});
    expect((await AppStartup.load()).completed, isTrue);
    SharedPreferences.setMockInitialValues({
      'frem_locale': 'en',
      AppStartup.completionKey: false,
    });
    expect((await AppStartup.load()).completed, isFalse);
  });

  test(
    'portrait preview stays valid after eviction and shrinks under pressure',
    () async {
      final dir = await Directory.systemTemp.createTemp('frem_proxy');
      addTearDown(() => dir.delete(recursive: true));
      final photo = await File(
        '${dir.path}/photo.png',
      ).writeAsBytes(img.encodePng(img.Image(width: 600, height: 1200)));
      final asset = PhotoAsset(
        id: 'one',
        title: 'one',
        fileName: 'photo.png',
        filePath: photo.path,
        isAsset: false,
        updatedAt: DateTime.now(),
      );
      final loader = PhotoProxyLoader();
      addTearDown(loader.clear);
      final first = await loader.load(asset);
      addTearDown(first.dispose);
      expect(first.previewImage.height, 1080);
      expect(first.previewImage.width, 540);
      expect(first.histogramRgba.length, 96 * 96 * 4);
      final second = await loader.load(asset);
      expect(first.previewImage.isCloneOf(second.previewImage), isTrue);
      second.dispose();
      loader.reduceMemory();
      expect(await first.previewImage.toByteData(), isNotNull);
      final small = await loader.load(asset);
      addTearDown(small.dispose);
      expect(small.previewImage.height, 720);
      loader.setPreviewLimit(540);
      final light = await loader.load(asset);
      addTearDown(light.dispose);
      expect(light.previewImage.height, 540);
      loader.setPreviewLimit(1080);
      final restored = await loader.load(asset);
      addTearDown(restored.dispose);
      expect(restored.previewImage.height, 1080);
      expect(await light.previewImage.toByteData(), isNotNull);
      expect(small.maskHeight, 384);
      expect(small.maskProxyRgba.length, 384 * 192 * 4);
    },
  );

  test(
    'tiled detail matches full blur even after overwriting previous rows',
    () {
      final random = Random(123);
      for (final h in [35, 128, 129, 256, 301]) {
        for (final channels in [3, 4]) {
          final source = img.Image(width: 23, height: h, numChannels: channels);
          for (final p in source) {
            p.setRgba(
              random.nextInt(256),
              random.nextInt(256),
              random.nextInt(256),
              random.nextInt(256),
            );
          }
          final expected = img.gaussianBlur(source.clone(), radius: 1);
          final actual = source.clone();
          final blur = DetailBlur(source);
          for (var y = 0; y < h; y++) {
            blur.beginRow(y);
            for (var x = 0; x < source.width; x++) {
              actual.setPixel(x, y, blur.getPixel(x, y));
              source.setPixelRgba(x, y, 0, 0, 0, 0);
            }
          }
          expect(
            actual.getBytes(),
            expected.getBytes(),
            reason: 'height=$h channels=$channels',
          );
        }
      }
    },
  );
}
