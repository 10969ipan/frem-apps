enum ExportFormat { pngTransparent, jpeg, dngRaw, webp }

enum ExportResolution { original, uhd4k, qhd2k, web }

enum ExportColorSpace { displayP3, srgb }

class ExportOptions {
  const ExportOptions({
    this.format = ExportFormat.pngTransparent,
    this.resolution = ExportResolution.original,
    this.compressionQuality = 92,
    this.keepTransparency = true,
    this.includeExif = true,
    this.colorSpace = ExportColorSpace.displayP3,
  });

  final ExportFormat format;
  final ExportResolution resolution;
  final int compressionQuality;
  final bool keepTransparency;
  final bool includeExif;
  final ExportColorSpace colorSpace;

  ExportOptions copyWith({
    ExportFormat? format,
    ExportResolution? resolution,
    int? compressionQuality,
    bool? keepTransparency,
    bool? includeExif,
    ExportColorSpace? colorSpace,
  }) {
    return ExportOptions(
      format: format ?? this.format,
      resolution: resolution ?? this.resolution,
      compressionQuality: compressionQuality ?? this.compressionQuality,
      keepTransparency: keepTransparency ?? this.keepTransparency,
      includeExif: includeExif ?? this.includeExif,
      colorSpace: colorSpace ?? this.colorSpace,
    );
  }
}
