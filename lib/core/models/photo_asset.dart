class PhotoAsset {
  const PhotoAsset({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.updatedAt,
    this.isRaw = false,
    this.isEdited = false,
    this.hasTransparentBackground = false,
    this.width = 4000,
    this.height = 5333,
    this.dpi = 300,
    this.iso = 100,
    this.aperture = 'f/2.8',
    this.lensModel = 'FE 35mm f/1.4 GM',
  });

  final String id;
  final String fileName;
  final String filePath;
  final DateTime updatedAt;
  final bool isRaw;
  final bool isEdited;
  final bool hasTransparentBackground;
  final int width;
  final int height;
  final int dpi;
  final int iso;
  final String aperture;
  final String lensModel;
}
