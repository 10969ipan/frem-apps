import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/frem_engine_bridge.dart';
import 'package:frem/core/models/edit_config.dart';
import 'package:frem/features/editor/widgets/live_histogram_overlay.dart';

void main() {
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
                  iso: 100,
                  aperture: 'f/2.8',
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
    expect(tester.getTopRight(graph), view.topRight + const Offset(-107, 7));
    await tester.tapAt(tester.getCenter(graph));
    expect(taps, 1);
    zoom.value = Matrix4.diagonal3Values(2, 2, 1);
    await tester.pump();
    expect(tester.getTopRight(graph), view.topRight + const Offset(-7, 7));
    zoom.value = Matrix4.identity();
    await show(const EditConfig(crop: CropAdjustment(quarterTurns: 1)));
    expect(tester.getTopRight(graph), view.topRight + const Offset(-7, 107));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
