import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/frem_engine_bridge.dart';
import 'package:frem/core/models/edit_config.dart';
import 'package:frem/features/editor/widgets/live_histogram_overlay.dart';

void main() {
  testWidgets(
    'graph stays inside portrait and landscape previews at every budget',
    (tester) async {
      final zoom = TransformationController();
      addTearDown(zoom.dispose);
      for (final edge in [540, 720, 1080]) {
        for (final portrait in [false, true]) {
          for (final color in [Colors.white, Colors.black]) {
            final recorder = ui.PictureRecorder();
            ui.Canvas(recorder).drawColor(color, BlendMode.src);
            final picture = recorder.endRecording();
            final image = picture.toImageSync(
              portrait ? edge ~/ 2 : edge,
              portrait ? edge : edge ~/ 2,
            );
            picture.dispose();
            final bins = List.filled(256, 0)
              ..[color == Colors.white ? 255 : 0] = 1;
            for (final brightness in Brightness.values) {
              await tester.pumpWidget(
                MaterialApp(
                  theme: ThemeData(brightness: brightness),
                  home: Center(
                    child: SizedBox.square(
                      dimension: 320,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          RawImage(image: image, fit: BoxFit.contain),
                          LiveHistogramOverlay(
                            image: image,
                            mask: null,
                            config: const EditConfig(),
                            applyCrop: true,
                            zoom: zoom,
                            histogram: HistogramData(
                              red: bins,
                              green: bins,
                              blue: bins,
                              luma: bins,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
              final center = tester.getCenter(
                find.byType(LiveHistogramOverlay),
              );
              final photo = Rect.fromCenter(
                center: center,
                width: portrait ? 160 : 320,
                height: portrait ? 320 : 160,
              );
              final graph = tester.getRect(
                find.byKey(const ValueKey('photo-histogram')),
              );
              expect(graph.topLeft, photo.topLeft + const Offset(7, 7));
              expect(photo.contains(graph.bottomLeft), isTrue);
            }
            await tester.pumpWidget(const SizedBox.shrink());
            image.dispose();
          }
        }
      }
    },
  );

  testWidgets('histogram follows the visible photo and passes taps through', (
    tester,
  ) async {
    final picture = ui.PictureRecorder();
    ui.Canvas(picture).drawColor(Colors.blue, BlendMode.src);
    final recording = picture.endRecording();
    final image = recording.toImageSync(200, 400);
    addTearDown(recording.dispose);
    addTearDown(image.dispose);
    final zoom = TransformationController();
    addTearDown(zoom.dispose);
    var taps = 0;
    Future<void> show(EditConfig config) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 400,
              height: 400,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: LiveHistogramOverlay(
                  image: image,
                  mask: null,
                  config: config,
                  applyCrop: true,
                  zoom: zoom,
                  histogram: HistogramData.empty,
                ),
              ),
            ),
          ),
        ),
      );
    }

    await show(const EditConfig());
    final graph = find.byKey(const ValueKey('photo-histogram'));
    final view = tester.getRect(find.byType(LiveHistogramOverlay));
    expect(tester.getTopLeft(graph), view.topLeft + const Offset(107, 7));
    await tester.tapAt(tester.getCenter(graph));
    expect(taps, 1);
    zoom.value = Matrix4.diagonal3Values(2, 2, 1);
    await tester.pump();
    // The image starts 100 px from the left and scales about the origin.
    expect(tester.getTopLeft(graph), view.topLeft + const Offset(207, 7));
    zoom.value = Matrix4.translationValues(-450, 0, 0)
      ..scaleByDouble(2, 2, 1, 1);
    await tester.pump();
    expect(tester.getTopLeft(graph), view.topLeft + const Offset(7, 7));
    expect(tester.getRect(graph).left, greaterThan(view.left));
    zoom.value = Matrix4.identity();
    await show(const EditConfig(crop: CropAdjustment(quarterTurns: 1)));
    expect(tester.getTopLeft(graph), view.topLeft + const Offset(7, 107));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
