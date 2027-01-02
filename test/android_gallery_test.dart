import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/services/android_gallery.dart';
import 'package:photo_manager/photo_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = AndroidGallery.channel;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('opens the external gallery and handles missing handlers', () async {
    expect(await AndroidGallery.openGallery(), isFalse);
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'openGallery');
      return true;
    });
    expect(await AndroidGallery.openGallery(), isTrue);
  });

  test('reads the low RAM flag, album cover and thumbnail', () async {
    final gallery = AndroidGallery();
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'capabilities':
          return {'lowRam': true, 'mediaStore': true};
        case 'cover':
          expect(call.arguments, {'bucket': '-42'});
          return {
            'id': '8',
            'width': 96,
            'height': 48,
            'title': 'a.jpg',
            'modified': 99,
          };
        case 'thumbnail':
          expect(call.arguments, {'id': '8', 'size': 240});
          return Uint8List.fromList([1, 2]);
        default:
          fail(call.method);
      }
    });
    expect(await gallery.initialize(), isTrue);
    final cover = (await gallery.cover('-42'))!;
    expect(cover.type, AssetType.image);
    expect(cover.modifiedDateSecond, 99);
    expect(await gallery.thumbnail(cover.id, 240), [1, 2]);
  });

  test('skips native reads when unsupported or channel is missing', () async {
    final gallery = AndroidGallery();
    expect(await gallery.initialize(), isFalse);
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'capabilities');
      return {'mediaStore': false, 'lowRam': true};
    });
    expect(await gallery.initialize(), isTrue);
    expect(await gallery.cover('42'), isNull);
    expect(await gallery.thumbnail('8', 240), isNull);
  });

  test('returns null for fallback after MediaStore errors', () async {
    final gallery = AndroidGallery();
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'capabilities') return {'mediaStore': true};
      throw PlatformException(code: 'gallery_unavailable');
    });
    await gallery.initialize();
    expect(await gallery.cover('42'), isNull);
    expect(await gallery.thumbnail('8', 240), isNull);
  });
}
