import '../models/edit_config.dart';
import '../models/export_options.dart';

/// Dart interface over the shared C++17 / GPU native photo engine (`native/include/frem_engine.h`).
///
/// The preview renders directly into a zero-copy GPU texture (`textureId`) so
/// Flutter displays live slider changes at 60 fps without copying pixel buffers.
abstract interface class FremEngineBridge {
  Future<void> initialize({int maxPreviewEdgePx = 1280});
  Future<int?> loadImage(String filePath);
  Future<void> applyConfig(EditConfig config);
  Future<HistogramData> computeHistogram();
  Future<String> exportImage({
    required String outputPath,
    required ExportOptions options,
    void Function(double progress)? onProgress,
  });
  void cancelExport();
  Future<void> dispose();
}

class HistogramData {
  const HistogramData({
    required this.red,
    required this.green,
    required this.blue,
    required this.luma,
  });

  final List<int> red;
  final List<int> green;
  final List<int> blue;
  final List<int> luma;

  static final empty = HistogramData(
    red: List<int>.filled(256, 0),
    green: List<int>.filled(256, 0),
    blue: List<int>.filled(256, 0),
    luma: List<int>.filled(256, 0),
  );
}

/// Safe stub bridge used until the compiled C++ `.so`/`.framework` library is linked.
class StubFremEngineBridge implements FremEngineBridge {
  @override
  Future<void> initialize({int maxPreviewEdgePx = 1280}) async {}

  @override
  Future<int?> loadImage(String filePath) async => null;

  @override
  Future<void> applyConfig(EditConfig config) async {}

  @override
  Future<HistogramData> computeHistogram() async => HistogramData.empty;

  @override
  Future<String> exportImage({
    required String outputPath,
    required ExportOptions options,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(1.0);
    return outputPath;
  }

  @override
  void cancelExport() {}

  @override
  Future<void> dispose() async {}
}
