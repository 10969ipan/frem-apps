import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';

class AndroidGallery {
  static Future<bool> openGallery() async =>
      await _invoke<bool>('openGallery') ?? false;
  static const channel = MethodChannel('com.frem.frem/gallery');
  bool _enabled = false;

  static Future<T?> _invoke<T>(
    String method, [
    Map<String, Object>? args,
  ]) async {
    try {
      return await channel.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<Map?> performance() => _invoke<Map>('performance');

  static Future<Map?> readExif(String path) =>
      _invoke<Map>('exif', {'path': path});

  Future<bool> initialize() async {
    final flags = await _invoke<Map>('capabilities');
    _enabled = flags?['mediaStore'] == true;
    return flags?['lowRam'] == true;
  }

  Future<AssetEntity?> cover(String bucket) async {
    if (!_enabled) return null;
    final row = await _invoke<Map>('cover', {'bucket': bucket});
    if (row == null) return null;
    return AssetEntity(
      id: row['id'] as String,
      typeInt: AssetType.image.index,
      width: row['width'] as int,
      height: row['height'] as int,
      title: row['title'] as String,
      modifiedDateSecond: row['modified'] as int,
    );
  }

  Future<Uint8List?> thumbnail(String id, int size) async {
    if (!_enabled) return null;
    return _invoke<Uint8List>('thumbnail', {'id': id, 'size': size});
  }
}
