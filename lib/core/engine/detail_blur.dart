import 'dart:math' as math;

import 'package:image/image.dart' as img;

/// Streams a radius-one blur alongside the in-place, top-to-bottom export pass.
class DetailBlur {
  DetailBlur(this._source);

  static const rows = 128;
  final img.Image _source;
  img.Image? _previous;
  late img.Image _tile;
  int _top = 0;

  void beginRow(int y) {
    if (y % rows != 0) return;
    _top = math.max(0, y - 1);
    final end = math.min(_source.height, y + rows);
    final bottom = math.min(_source.height, end + 1);
    final tile = img.copyCrop(
      _source,
      x: 0,
      y: _top,
      width: _source.width,
      height: bottom - _top,
    );
    // The exporter has already overwritten the row just above this tile.
    final previous = _previous;
    if (previous != null) {
      for (var x = 0; x < tile.width; x++) {
        tile.setPixel(x, 0, previous.getPixel(x, 0));
      }
    }
    _previous = end < _source.height
        ? img.copyCrop(
            _source,
            x: 0,
            y: end - 1,
            width: _source.width,
            height: 1,
          )
        : null;
    _tile = img.gaussianBlur(tile, radius: 1);
  }

  img.Pixel getPixel(int x, int y) => _tile.getPixel(x, y - _top);
}
