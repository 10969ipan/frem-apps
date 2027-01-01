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
