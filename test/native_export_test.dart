import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:frem/core/services/app_startup.dart';
import 'package:frem/core/engine/edit_history_controller.dart';
import 'package:frem/core/engine/curve_lut.dart';
import 'package:frem/core/engine/export_pipeline.dart';
import 'package:frem/core/engine/native_color_export.dart';
import 'package:frem/core/models/edit_config.dart';
import 'package:frem/core/models/creative_layer.dart';
import 'package:frem/core/models/export_options.dart';
import 'package:frem/core/models/photo_asset.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('frem_export');
  });
  tearDown(() => dir.delete(recursive: true));

  Future<File> render(
    img.Image input,
    EditConfig config,
    ExportOptions options, {
    void Function(double, String)? progress,
  }) async {
    final file = File('${dir.path}/test.png');
    await file.writeAsBytes(img.encodePng(input));
    final result = await FremExportPipeline().export(
      asset: PhotoAsset(
        id: 'test',
        title: 'test',
        fileName: 'test.png',
        filePath: file.path,
        isAsset: false,
        updatedAt: DateTime.now(),
      ),
      config: config,
      options: options,
      saveToGallery: false,
      onProgress: progress ?? (_, _) {},
    );
    final output = File(result.outputPath);
    addTearDown(() async {
      if (await output.exists()) await output.delete();
    });
    return output;
  }

  test(
    'creative layers export across tile boundaries and survive JSON',
    () async {
      const config = EditConfig(
        layers: [
          CreativeLayer(
            kind: LayerKind.box,
            color: 0xffff0000,
            x: .8,
            size: .5,
            filled: true,
          ),
          CreativeLayer(
            text: 'Frem',
            x: .2,
            color: 0xffffffff,
            size: .24,
            badge: TextBadge.pill,
            background: 0xff0000ff,
          ),
        ],
      );
      final restored = EditConfig.fromJson(config.toJson());
      expect(restored.toJson(), config.toJson());
      expect(EditConfig.fromJson({}).layers, isEmpty);
      final source = img.Image(width: 1280, height: 160);
      final result = await render(
        source,
        restored,
        const ExportOptions(
          format: ExportFormat.pngTransparent,
          includeExif: false,
        ),
      );
      final image = img.decodePng(await result.readAsBytes())!;
      for (final x in [1022, 1023, 1024, 1025]) {
        expect(image.getPixel(x, 80).r, 255);
        expect(image.getPixel(x, 80).g, 0);
      }
      expect(
        image.where((p) => p.x < 500 && p.b > 200 && p.r < 10),
        isNotEmpty,
      );
      expect(
        image.where((p) => p.x < 500 && p.r > 200 && p.g > 200),
        isNotEmpty,
      );
    },
  );

  test('mode switches preserve history and in-flight export pixels', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final modes = container.read(workspaceProvider.notifier);
    final edits = container.read(editHistoryProvider.notifier);
    const original = EditConfig(
      light: LightAdjustment(
        exposureEv: .4,
        curvePoints: [CurvePoint(0, 0), CurvePoint(.5, .65), CurvePoint(1, 1)],
      ),
      masks: [
        MaskLayer(
          id: 'grad',
          label: 'Gradient',
          enabled: true,
          type: MaskLayerType.linearGradient,
          localContrast: 12,
        ),
      ],
    );
    edits.loadSession('test', const EditConfig());
    edits.update(original);
    final before = container.read(editHistoryProvider);
    final input = img.Image(width: 80, height: 60);
    for (final pixel in input) {
      pixel.setRgb(pixel.x * 3, pixel.y * 4, 87);
    }
    const options = ExportOptions(
      format: ExportFormat.jpeg,
      includeExif: false,
    );
    final reference = await (await render(
      input,
      original,
      options,
    )).readAsBytes();
    for (var i = 0; i < 20; i++) {
      final mode = i.isEven ? WorkspaceMode.basic : WorkspaceMode.studio;
      expect(await modes.select(mode), isTrue);
      expect((await AppStartup.load()).workspace, mode);
      expect(container.read(editHistoryProvider), same(before));
    }
    Future<bool>? switching;
    final output = await render(
      input,
      before.current,
      options,
      progress: (p, _) {
        if (p > 0 && p < 1 && switching == null) {
          switching = modes.select(WorkspaceMode.basic);
          edits.update(const EditConfig());
        }
      },
    );
    expect(await switching, isTrue);
    expect(await output.readAsBytes(), orderedEquals(reference));
    edits.undo();
    final basic = await render(
      input,
      container.read(editHistoryProvider).current,
      options,
    );
    expect(await basic.readAsBytes(), orderedEquals(reference));
  });

  test(
    'WebP has a real RIFF container, ICC, transparency and requested EXIF',
    () async {
      final source = img.Image(width: 35, height: 27, numChannels: 4);
      img.fill(source, color: img.ColorRgba8(75, 120, 30, 130));
      source.exif.imageIfd.make = 'FremCamera';
      for (final include in [true, false]) {
        final output = await render(
          source,
          const EditConfig(),
          ExportOptions(format: ExportFormat.webp, includeExif: include),
        );
        expect(output.path, endsWith('.webp'));
        final bytes = await output.readAsBytes();
        expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
        final chunks = String.fromCharCodes(bytes);
        expect(chunks, contains('ICCP'));
        expect(chunks.contains('EXIF'), include);
        final decoded = img.decodeWebP(bytes)!;
        expect(decoded.width, 35);
        expect(decoded.height, 27);
        expect(decoded.getPixel(0, 0).a, 130);
      }
    },
  );

  final path = Platform.environment['FREM_EXPORT_TEST_LIBRARY'];
  test(
    'native color matches Dart including block boundaries and alpha',
    () async {
      final native = NativeColorExport(DynamicLibrary.open(path!));
      for (final filmic in [false, true]) {
        final source = img.Image(
          width: filmic ? 1031 : 113,
          height: filmic ? 513 : 59,
          numChannels: filmic ? 4 : 3,
        );
        final rng = math.Random(48);
        for (final p in source) {
          p.setRgba(
            rng.nextInt(256),
            rng.nextInt(256),
            rng.nextInt(256),
            rng.nextInt(256),
          );
        }
        final config = EditConfig(
          light: LightAdjustment(
            exposureEv: 0.5,
            contrast: 12,
            shadows: filmic ? 20 : 0,
            highlights: filmic ? -12 : 0,
          ),
          color: ColorAdjustment(
            temperatureK: 6300,
            tint: 10,
            saturation: filmic ? 20 : 0,
            vibrance: filmic ? 30 : 0,
          ),
          preset: PresetAdjustment(
            presetId: filmic ? 'filmic' : 'natural',
            intensity: 0.65,
          ),
        );
        final reference = img.decodePng(
          await (await render(
            source,
            config,
            const ExportOptions(),
          )).readAsBytes(),
        )!;
        final gain = math.pow(2, 0.5).toDouble();
        final progress = <double>[];
        expect(
          native.apply(source, [
            gain * (1 + 0.25 * 0.18),
            gain * (1 - 0.1 * 0.10),
            gain * (1 - 0.25 * 0.18),
            filmic ? 0.2 : 0.0,
            filmic ? -0.12 : 0.0,
            1 + 0.12 * 0.65,
            filmic ? 0.2 : 0.0,
            filmic ? 0.3 : 0.0,
            for (var i = 0; i < 3; i++)
              ...ToneCurveLut.sampleChannelBias4(config.light.redCurvePoints),
            ...ToneCurveLut.buildLut256(
              config.light.curvePoints,
            ).map((n) => n.toDouble()),
            filmic ? 0.65 : 0.0,
          ], progress.add),
          isTrue,
        );
        expect(progress.last, 1.0);
        if (filmic) expect(progress.length, 2);
        var error = 0;
        for (final p in source) {
          final q = reference.getPixel(p.x, p.y);
          for (var i = 0; i < 3; i++) {
            error = math.max(error, (p[i] - q[i]).abs().toInt());
          }
          if (p.a != q.a) fail('Alpha changed at ${p.x}, ${p.y}');
        }
        expect(error, lessThanOrEqualTo(1));
      }
    },
    skip: path == null
        ? 'Set FREM_EXPORT_TEST_LIBRARY to the host C++ library'
        : false,
  );
}
