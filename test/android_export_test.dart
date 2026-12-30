import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/exif_reader.dart';
import 'package:frem/core/engine/export_pipeline.dart';
import 'package:frem/core/models/edit_config.dart';
import 'package:frem/core/models/export_options.dart';
import 'package:frem/core/models/photo_asset.dart';
import 'package:frem/core/services/android_gallery.dart';
import 'package:frem/core/services/background_export.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <String>[];
  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(BackgroundExport.channel, (call) async {
      calls.add(call.method);
      return call.method == 'begin' ? true : null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(BackgroundExport.channel, null);
    messenger.setMockMethodCallHandler(AndroidGallery.channel, null);
  });

  test('foreground service closes on success and render failure', () async {
    expect(await BackgroundExport.withService(() async => 42), 42);
    await expectLater(
      BackgroundExport.withService(() async => throw StateError('failed')),
      throwsStateError,
    );
    expect(calls, ['begin', 'end', 'begin', 'end']);
  });

  test('foreground restrictions leave normal export available', () async {
    messenger.setMockMethodCallHandler(BackgroundExport.channel, (call) async {
      calls.add(call.method);
      throw PlatformException(code: 'export_unavailable');
    });
    expect(await BackgroundExport.withService(() async => 12), 12);
    expect(calls, ['begin']);
  });

  test('cancelling a live worker finishes the service scope', () async {
    final dir = await Directory.systemTemp.createTemp('frem_cancel_');
    addTearDown(() => dir.delete(recursive: true));
    final file = await File(
      '${dir.path}/test.png',
    ).writeAsBytes(img.encodePng(img.Image(width: 320, height: 320)));
    final pipeline = FremExportPipeline();
    var cancelled = false;
    final work = BackgroundExport.withService(
      () => pipeline.export(
        asset: PhotoAsset(
          id: '1',
          title: 'test',
          fileName: 'test.png',
          filePath: file.path,
          updatedAt: DateTime.now(),
          isAsset: false,
        ),
        config: const EditConfig(),
        options: const ExportOptions(),
        saveToGallery: false,
        onProgress: (p, _) {
          if (p >= 0.14 && !cancelled) {
            cancelled = true;
            pipeline.cancel();
          }
        },
      ),
    );
    await expectLater(
      work.timeout(const Duration(seconds: 10)),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'reason',
          'Export cancelled',
        ),
      ),
    );
    expect(cancelled, isTrue);
    expect(calls, ['begin', 'end']);
  });

  test(
    'native EXIF maps camera fields without duplicating the maker',
    () async {
      messenger.setMockMethodCallHandler(AndroidGallery.channel, (call) async {
        expect(call.method, 'exif');
        expect(call.arguments, {'path': 'photo.jpg'});
        return {
          'iso': 640,
          'make': 'Frem',
          'model': 'Frem A',
          'aperture': 2.8,
          'seconds': 0.008,
          'focal': 50.0,
          'dpi': 1200.0,
        };
      });
      final info = PhotoExifSummary.fromAndroid(
        (await AndroidGallery.readExif('photo.jpg'))!,
      );
      expect(info.iso, 640);
      expect(info.shutterSpeed, '1/125');
      expect(info.lensModel, 'Frem A · 50mm f/2.8');
      expect(info.dpi, 600);
    },
  );
}
