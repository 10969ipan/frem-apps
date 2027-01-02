import 'package:flutter/services.dart';
import 'package:frem/core/widgets/color_wheel.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:frem/core/models/creative_layer.dart';
import 'package:frem/core/models/edit_config.dart';
import 'package:frem/core/engine/creative_renderer.dart';
import 'package:frem/core/engine/edit_history_controller.dart';
import 'package:frem/features/editor/creative/canvas_project.dart';
import 'package:frem/features/editor/creative/canvas_studio.dart';
import 'package:frem/features/editor/creative/creative_tools.dart';
import 'package:frem/core/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const layers = [
    CreativeLayer(
      kind: LayerKind.box,
      size: .5,
      group: 1,
      filled: true,
      color: 0xffff0000,
    ),
    CreativeLayer(
      kind: LayerKind.circle,
      x: .7,
      group: 1,
      hidden: true,
      blend: LayerBlend.multiply,
    ),
    CreativeLayer(kind: LayerKind.box, locked: true, opacity: 0),
  ];
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('frem_canvas');
  });
  tearDown(() {
    dir.deleteSync(recursive: true);
  });
  test(
    'Autosave and reopen preserves order, grouping, locks and blend modes',
    () async {
      final p = CanvasProject(dir, 100, 200, [0xff000000, 0xffffffff], layers);
      p.save([]);
      p.save(layers);
      final loaded = await CanvasProject.load(dir);
      expect(
        loaded.layers.map((l) => l.toJson()),
        layers.map((l) => l.toJson()),
      );
      expect(loaded.colors, p.colors);
      expect(CreativePainter.hits(layers, p.size, const Offset(50, 100)), [0]);
      expect(() => p.asset('../id'), throwsFormatException);
      expect(
        () => CanvasProject(dir, 4096, 4096, [], []),
        throwsFormatException,
      );
    },
  );
  test('Rotate a group around the active layer in a portrait frame', () {
    const a = CreativeLayer(group: 1);
    const b = CreativeLayer(group: 1, x: .7);
    final result = transformGroup(
      const EditConfig(layers: [a, b]),
      0,
      a.change({'angle': 90}),
      const Size(100, 200),
    );
    expect(result.layers.last.y, closeTo(.6, .001));
    expect(result.layers.last.x, closeTo(.5, .001));
  });
  test('PNG, JPEG and WebP render the canvas without handles', () async {
    final p = CanvasProject(dir, 100, 200, [], layers);
    for (final format in ['png', 'jpg', 'webp']) {
      final bytes = await p.encode(layers, {}, format);
      final image = img.decodeImage(bytes)!;
      expect(image.width, 100);
      expect(image.height, 200);
      expect(image.getPixel(50, 100).r, greaterThan(240));
      expect(image.getPixel(50, 100).g, lessThan(15));
      expect(image.getPixel(0, 0).a, format == 'jpg' ? 255 : 0);
    }
  });
  test('Reopen a copied photo and blend it into a solid canvas', () async {
    const layer = CreativeLayer(
      kind: LayerKind.box,
      photo: '101',
      aspect: 2,
      size: .8,
      blend: LayerBlend.multiply,
    );
    final project = CanvasProject(dir, 100, 100, [0xffffff00], [layer]);
    final source = img.Image(width: 20, height: 10);
    img.fill(source, color: img.ColorRgb8(255, 0, 255));
    await project.asset('101').writeAsBytes(img.encodePng(source));
    project.save([layer]);
    final restored = await CanvasProject.load(dir);
    final image = await restored.decode('101');
    addTearDown(image.dispose);
    final pixels = img.decodePng(
      await restored.encode(restored.layers, {'101': image}, 'png'),
    )!;
    expect(pixels.getPixel(50, 50).g, 0);
    expect(pixels.getPixel(50, 50).r, 255);
    expect(pixels.getPixel(50, 50).b, 0);
    expect(pixels.getPixel(50, 15).g, 255);
  });
  test(
    'Canvas effects and drawn paths survive save, reopen and export',
    () async {
      const items = [
        CreativeLayer(
          kind: LayerKind.line,
          bezier: true,
          path: [-.4, .2, 0, -.5, .4, .2],
          size: .9,
          stroke: .06,
          y: .75,
        ),
        CreativeLayer(
          text: 'Frem',
          size: .18,
          y: .32,
          texture: true,
          curve: .2,
          depth: .12,
          tilt: .15,
          perspective: .2,
          cast: true,
          castX: .15,
          castY: .5,
          castAngle: 26,
          castScale: .45,
          castAlpha: .6,
          castBlur: .07,
          castSkew: -.2,
          castColor: 0xff00ff00,
          tiltX: .15,
          depthAngle: -32,
          depthColor: 0xff00ffff,
          depthAlpha: .55,
          inner: true,
          emboss: true,
          skew: .1,
        ),
      ];
      final project = CanvasProject(dir, 400, 400, [], items);
      project.save(items);
      final loaded = await CanvasProject.load(dir);
      expect(
        loaded.layers.map((item) => item.toJson()),
        items.map((item) => item.toJson()),
      );
      final pixels = img.decodePng(
        await loaded.encode(loaded.layers, {}, 'png'),
      )!;
      expect(pixels.getPixel(200, 246).a, greaterThan(0));
      expect(
        pixels.any(
          (pixel) =>
              pixel.y < 200 && pixel.y > 50 && pixel.x > 100 && pixel.a > 0,
        ),
        isTrue,
      );
    },
  );

  test('Removing a project deletes only its folder and local copies', () async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final root = await CanvasProject.root();
    final a = CanvasProject(
      Directory('${root.path}/100'),
      300,
      300,
      [],
      layers,
    );
    final b = CanvasProject(
      Directory('${root.path}/101'),
      300,
      300,
      [],
      layers,
    );
    final outside = CanvasProject(
      Directory('${dir.path}/102'),
      300,
      300,
      [],
      layers,
    );
    for (final p in [a, b, outside]) {
      p.save(layers);
    }
    a.asset('123').writeAsStringSync('copy');
    await expectLater(outside.delete(), throwsA(isA<FileSystemException>()));
    await a.delete();
    expect(a.directory.existsSync(), isFalse);
    expect(outside.file.existsSync(), isTrue);
    expect(
      (await CanvasProject.recent()).single.directory.path.replaceAll(
        '\\',
        '/',
      ),
      b.directory.path.replaceAll('\\', '/'),
    );
  });
  testWidgets(
    'Ratio follows dimensions and manual colors allow wheel and HEX',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 730));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CanvasSetup(current: CanvasProject(dir, 1080, 1080, [], [])),
          ),
        ),
      );
      bool chosen(String ratio) => tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, ratio))
          .selected;
      expect(chosen('1:1'), isTrue);
      await tester.tap(find.text('4:5'));
      await tester.pumpAndSettle();
      expect(chosen('4:5'), isTrue);
      expect(chosen('1:1'), isFalse);
      await tester.enterText(find.byType(TextField).first, '1350');
      await tester.pumpAndSettle();
      expect(chosen('1:1'), isTrue);
      await tester.tap(find.text('Solid'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();
      expect(find.byType(FremColorWheel), findsOneWidget);
      final wheel = find.byKey(const ValueKey('color-wheel'));
      await tester.tapAt(tester.getCenter(wheel) + const Offset(45, 0));
      await tester.pumpAndSettle();
      expect(find.text('HEX  #FFFFFF'), findsNothing);
      await tester.tap(find.textContaining('HEX'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '#1a2b3c');
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(FremColorWheel), findsNothing);
    },
  );
  test('Every font loads and every shape renders', () async {
    expect(layerFamilies.length, LayerFont.values.length);
    for (final family in layerFamilies.skip(5)) {
      expect(
        (await rootBundle.load(
          'assets/fonts/${family.toLowerCase()}/$family.ttf',
        )).lengthInBytes,
        greaterThan(1000),
      );
    }
    final project = CanvasProject(dir, 96, 96, [], []);
    for (final kind in LayerKind.values.skip(1)) {
      final bytes = await project.encode(
        [CreativeLayer(kind: kind, size: .6, stroke: .05)],
        {},
        'png',
      );
      expect(
        img.decodePng(bytes)!.any((p) => p.a > 0),
        isTrue,
        reason: kind.name,
      );
    }
  });
  testWidgets('Narrow canvas adds, rotates, reorders and deletes objects', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scope = ProviderContainer();
    addTearDown(scope.dispose);
    final project = CanvasProject(dir, 300, 300, [], []);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          home: CanvasStudio(project),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shapes').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Box'));
    await tester.pumpAndSettle();
    final handle = find.byKey(const ValueKey('canvas-rotate'));
    final center = tester.getCenter(find.byType(CreativeOverlay));
    final finger = await tester.startGesture(tester.getCenter(handle));
    await finger.moveBy(const Offset(25, 0));
    await tester.pump();
    await finger.moveTo(center + const Offset(75, 0));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    final state = scope.read(editHistoryProvider);
    expect(state.current.layers.first.angle, closeTo(-90, 1));
    expect(find.text('-90.0°'), findsOneWidget);
    expect(find.byIcon(Icons.rotate_right), findsOneWidget);
    expect(state.undoStack.length, 2);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Date'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byIcon(Icons.flip_to_back));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.flip_to_back));
    await tester.pumpAndSettle();
    expect(
      scope.read(editHistoryProvider).current.layers.first.kind,
      LayerKind.text,
    );
    await tester.tap(find.text('Layers (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline).hitTestable().first);
    await tester.pumpAndSettle();
    expect(scope.read(editHistoryProvider).current.layers.length, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Layer actions autosave and undo in isolated canvas history', (
    tester,
  ) async {
    final project = CanvasProject(dir, 100, 200, [], layers);
    final outer = ProviderContainer();
    addTearDown(outer.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: outer,
        child: MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          home: ProviderScope(
            overrides: [
              editHistoryProvider.overrideWith(EditHistoryController.new),
            ],
            child: CanvasStudio(project),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.copy));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 550));
    expect(find.text('Layers (4)'), findsOneWidget);
    expect(outer.read(editHistoryProvider).current.layers, isEmpty);
    expect(jsonDecode(project.file.readAsStringSync())['layers'], hasLength(4));
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pumpAndSettle();
    expect(find.text('Layers (3)'), findsOneWidget);
    await tester.tap(find.text('Layers (3)'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.lock), findsOneWidget);
    await tester.tap(find.byIcon(Icons.lock));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.lock), findsNothing);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.group_work_outlined));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    final saved = jsonDecode(project.file.readAsStringSync())['layers'];
    expect(saved.first['group'], isNotNull);
    expect(saved.first['group'], saved.last['group']);
    await tester.pumpWidget(const SizedBox());
  });
}
