/// Non-destructive editing state serialized as lightweight JSON.
///
/// Undo/Redo stores immutable [EditConfig] snapshots instead of full bitmaps
/// to keep RAM usage minimal on entry-level devices.
class EditConfig {
  const EditConfig({
    this.light = const LightAdjustment(),
    this.color = const ColorAdjustment(),
    this.lens = const LensAdjustment(),
    this.preset = const PresetAdjustment(),
    this.masks = const <MaskLayer>[],
    this.backgroundRemoval = const BackgroundRemovalAdjustment(),
    this.showOriginal = false,
  });

  final LightAdjustment light;
  final ColorAdjustment color;
  final LensAdjustment lens;
  final PresetAdjustment preset;
  final List<MaskLayer> masks;
  final BackgroundRemovalAdjustment backgroundRemoval;
  final bool showOriginal;

  EditConfig copyWith({
    LightAdjustment? light,
    ColorAdjustment? color,
    LensAdjustment? lens,
    PresetAdjustment? preset,
    List<MaskLayer>? masks,
    BackgroundRemovalAdjustment? backgroundRemoval,
    bool? showOriginal,
  }) {
    return EditConfig(
      light: light ?? this.light,
      color: color ?? this.color,
      lens: lens ?? this.lens,
      preset: preset ?? this.preset,
      masks: masks ?? this.masks,
      backgroundRemoval: backgroundRemoval ?? this.backgroundRemoval,
      showOriginal: showOriginal ?? this.showOriginal,
    );
  }

  Map<String, dynamic> toJson() => {
        'light': light.toJson(),
        'color': color.toJson(),
        'lens': lens.toJson(),
        'preset': preset.toJson(),
        'masks': masks.map((m) => m.toJson()).toList(),
        'backgroundRemoval': backgroundRemoval.toJson(),
      };
}

class LightAdjustment {
  const LightAdjustment({
    this.exposureEv = 0.0,
    this.contrast = 0.0,
    this.highlights = 0.0,
    this.shadows = 0.0,
    this.curvePoints = const [
      CurvePoint(0.0, 0.0),
      CurvePoint(0.5, 0.5),
      CurvePoint(1.0, 1.0),
    ],
  });

  final double exposureEv;
  final double contrast;
  final double highlights;
  final double shadows;
  final List<CurvePoint> curvePoints;

  LightAdjustment copyWith({
    double? exposureEv,
    double? contrast,
    double? highlights,
    double? shadows,
    List<CurvePoint>? curvePoints,
  }) {
    return LightAdjustment(
      exposureEv: exposureEv ?? this.exposureEv,
      contrast: contrast ?? this.contrast,
      highlights: highlights ?? this.highlights,
      shadows: shadows ?? this.shadows,
      curvePoints: curvePoints ?? this.curvePoints,
    );
  }

  Map<String, dynamic> toJson() => {
        'exposureEv': exposureEv,
        'contrast': contrast,
        'highlights': highlights,
        'shadows': shadows,
        'curvePoints': curvePoints.map((p) => [p.x, p.y]).toList(),
      };
}

class CurvePoint {
  const CurvePoint(this.x, this.y);
  final double x;
  final double y;
}

enum HslColorBand { red, orange, yellow, green, aqua, blue, purple, magenta }

class HslChannelAdjustment {
  const HslChannelAdjustment({
    this.hue = 0.0,
    this.saturation = 0.0,
    this.luminance = 0.0,
  });

  final double hue;
  final double saturation;
  final double luminance;

  Map<String, dynamic> toJson() => {
        'hue': hue,
        'saturation': saturation,
        'luminance': luminance,
      };
}

class ColorAdjustment {
  const ColorAdjustment({
    this.temperatureK = 5400,
    this.tint = 0.0,
    this.saturation = 0.0,
    this.vibrance = 0.0,
    this.hsl = const <HslColorBand, HslChannelAdjustment>{},
  });

  final int temperatureK;
  final double tint;
  final double saturation;
  final double vibrance;
  final Map<HslColorBand, HslChannelAdjustment> hsl;

  ColorAdjustment copyWith({
    int? temperatureK,
    double? tint,
    double? saturation,
    double? vibrance,
    Map<HslColorBand, HslChannelAdjustment>? hsl,
  }) {
    return ColorAdjustment(
      temperatureK: temperatureK ?? this.temperatureK,
      tint: tint ?? this.tint,
      saturation: saturation ?? this.saturation,
      vibrance: vibrance ?? this.vibrance,
      hsl: hsl ?? this.hsl,
    );
  }

  Map<String, dynamic> toJson() => {
        'temperatureK': temperatureK,
        'tint': tint,
        'saturation': saturation,
        'vibrance': vibrance,
        'hsl': hsl.map((k, v) => MapEntry(k.name, v.toJson())),
      };
}

class LensAdjustment {
  const LensAdjustment({
    this.horizonDegrees = 0.0,
    this.lensDistortionEnabled = false,
    this.chromaticAberrationFix = false,
  });

  final double horizonDegrees;
  final bool lensDistortionEnabled;
  final bool chromaticAberrationFix;

  LensAdjustment copyWith({
    double? horizonDegrees,
    bool? lensDistortionEnabled,
    bool? chromaticAberrationFix,
  }) {
    return LensAdjustment(
      horizonDegrees: horizonDegrees ?? this.horizonDegrees,
      lensDistortionEnabled:
          lensDistortionEnabled ?? this.lensDistortionEnabled,
      chromaticAberrationFix:
          chromaticAberrationFix ?? this.chromaticAberrationFix,
    );
  }

  Map<String, dynamic> toJson() => {
        'horizonDegrees': horizonDegrees,
        'lensDistortionEnabled': lensDistortionEnabled,
        'chromaticAberrationFix': chromaticAberrationFix,
      };
}

class PresetAdjustment {
  const PresetAdjustment({
    this.presetId = 'natural',
    this.intensity = 1.0,
  });

  final String presetId;
  final double intensity;

  PresetAdjustment copyWith({String? presetId, double? intensity}) {
    return PresetAdjustment(
      presetId: presetId ?? this.presetId,
      intensity: intensity ?? this.intensity,
    );
  }

  Map<String, dynamic> toJson() => {
        'presetId': presetId,
        'intensity': intensity,
      };
}

enum MaskLayerType { skyAi, subjectAi, linearGradient, radialGradient, brush }

class MaskLayer {
  const MaskLayer({
    required this.id,
    required this.type,
    required this.label,
    this.enabled = true,
    this.localExposureEv = 0.0,
    this.localContrast = 0.0,
  });

  final String id;
  final MaskLayerType type;
  final String label;
  final bool enabled;
  final double localExposureEv;
  final double localContrast;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'label': label,
        'enabled': enabled,
        'localExposureEv': localExposureEv,
        'localContrast': localContrast,
      };
}

enum BackgroundReplacementMode { none, transparent, black, white, blur }

class BackgroundRemovalAdjustment {
  const BackgroundRemovalAdjustment({
    this.mode = BackgroundReplacementMode.none,
    this.edgeSmoothness = 0.14,
  });

  final BackgroundReplacementMode mode;
  final double edgeSmoothness;

  BackgroundRemovalAdjustment copyWith({
    BackgroundReplacementMode? mode,
    double? edgeSmoothness,
  }) {
    return BackgroundRemovalAdjustment(
      mode: mode ?? this.mode,
      edgeSmoothness: edgeSmoothness ?? this.edgeSmoothness,
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'edgeSmoothness': edgeSmoothness,
      };
}
