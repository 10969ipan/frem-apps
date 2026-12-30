import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/services/photo_library_provider.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final canSave in [true, false]) {
    test('camera import with Studio storage available = $canSave', () async {
      final dir = await Directory.systemTemp.createTemp('frem_camera_test');
      addTearDown(() => dir.delete(recursive: true));
      SharedPreferences.setMockInitialValues({});
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (!canSave) throw PlatformException(code: 'storage');
        return dir.path;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final bytes = img.encodeJpg(img.Image(width: 32, height: 24));
      final input = await File('${dir.path}/Frem_test.jpg').writeAsBytes(bytes);
      final result = await container
          .read(photoLibraryProvider.notifier)
          .importCameraPhoto(input.path);
      expect(await input.exists(), !canSave);
      final library = container.read(photoLibraryProvider);
      if (canSave) {
        expect(result, isNotNull);
        expect(library.photos.single.id, result!.id);
        expect(await File(result.filePath).readAsBytes(), bytes);
        expect(result.width, 32);
        expect(result.height, 24);
        expect(library.configs.containsKey(result.id), true);
      } else {
        expect(result, isNull);
        expect(library.photos, isEmpty);
      }
    });
  }
}
