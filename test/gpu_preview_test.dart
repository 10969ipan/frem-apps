import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/gpu_shader_renderer.dart';
import 'package:frem/core/models/edit_config.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'neutral HSL and adjusted bands produce stable offscreen previews',
    () async {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      for (var y = 0; y < 32; y++) {
        for (var x = 0; x < 32; x++) {
          canvas.drawRect(
            ui.Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1),
            ui.Paint()
              ..color = ui.Color.fromARGB(
                255,
                x * 8,
                y * 8,
                (x * 31 + y * 9) % 256,
              ),
          );
        }
      }
      final picture = recorder.endRecording();
      final source = await picture.toImage(32, 32);
      addTearDown(source.dispose);
      addTearDown(picture.dispose);
      Future<List<int>> render(EditConfig config) async {
        final png = await FremGpuPhotoView.renderOffscreenThumbnail(
          image: source,
          config: config,
        );
        expect(png, isNotNull);
        return img.decodePng(png!)!.getBytes(order: img.ChannelOrder.rgba);
      }

      const neutral = EditConfig();
      final original = await render(neutral);
      final adjusted = await render(
        const EditConfig(
          color: ColorAdjustment(
            hsl: {HslColorBand.magenta: HslChannelAdjustment(hue: 90)},
          ),
        ),
      );
      expect(adjusted, isNot(equals(original)));
      expect(await render(neutral), original);
      for (final band in HslColorBand.values) {
        final result = await render(
          EditConfig(
            color: ColorAdjustment(
              hsl: {band: const HslChannelAdjustment(saturation: -90)},
            ),
          ),
        );
        expect(result, isNot(equals(original)), reason: band.name);
      }
    },
  );
}
