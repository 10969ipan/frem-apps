class PhotoAsset {
  const PhotoAsset({
    required this.id,
    required this.title,
    required this.fileName,
    required this.filePath,
    required this.updatedAt,
    this.isAsset = true,
    this.isRaw = false,
    this.isEdited = false,
    this.hasTransparentBackground = false,
    this.presetLabel = 'Natural',
    this.exportFormatTag = 'JPEG',
    this.width = 4000,
    this.height = 5333,
    this.dpi = 300,
    this.iso = 100,
    this.aperture = 'f/2.8',
    this.lensModel = 'FE 35mm f/1.4 GM',
  });

  final String id;
  final String title;
  final String fileName;
  final String filePath;
  final DateTime updatedAt;
  final bool isAsset;
  final bool isRaw;
  final bool isEdited;
  final bool hasTransparentBackground;
  final String presetLabel;
  final String exportFormatTag;
  final int width;
  final int height;
  final int dpi;
  final int iso;
  final String aperture;
  final String lensModel;

  PhotoAsset copyWith({
    String? id,
    String? title,
    String? fileName,
    String? filePath,
    DateTime? updatedAt,
    bool? isAsset,
    bool? isRaw,
    bool? isEdited,
    bool? hasTransparentBackground,
    String? presetLabel,
    String? exportFormatTag,
    int? width,
    int? height,
  }) {
    return PhotoAsset(
      id: id ?? this.id,
      title: title ?? this.title,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      updatedAt: updatedAt ?? this.updatedAt,
      isAsset: isAsset ?? this.isAsset,
      isRaw: isRaw ?? this.isRaw,
      isEdited: isEdited ?? this.isEdited,
      hasTransparentBackground:
          hasTransparentBackground ?? this.hasTransparentBackground,
      presetLabel: presetLabel ?? this.presetLabel,
      exportFormatTag: exportFormatTag ?? this.exportFormatTag,
      width: width ?? this.width,
      height: height ?? this.height,
      dpi: dpi,
      iso: iso,
      aperture: aperture,
      lensModel: lensModel,
    );
  }
}
