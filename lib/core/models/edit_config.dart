import 'creative_layer.dart';

/// Non-destructive editing state serialized as lightweight JSON.
///
/// Undo/Redo stores immutable [EditConfig] snapshots instead of full bitmaps
/// to keep RAM usage minimal on entry-level devices.
class EditConfig {
  const EditConfig({
    this.layers = const <CreativeLayer>[],
    this.light = const LightAdjustment(),
    this.color = const ColorAdjustment(),
    this.colorGrading = const ColorGradingAdjustment(),
    this.effects = const EffectsAdjustment(),
    this.detail = const DetailAdjustment(),
    this.lensBlur = const LensBlurAdjustment(),
    this.lens = const LensAdjustment(),
    this.crop = const CropAdjustment(),
    this.retouch = const RetouchAdjustment(),
    this.preset = const PresetAdjustment(),
    this.masks = const <MaskLayer>[
      MaskLayer(
        id: 'mask_sky_ai',
        type: MaskLayerType.skyAi,
        label: 'Langit · AI Deteksi',
        enabled: false,
        localExposureEv: -0.40,
      ),
      MaskLayer(
        id: 'mask_grad_bottom',
        type: MaskLayerType.linearGradient,
        label: 'Gradien Linear Bawah',
        enabled: false,
        localContrast: 12.0,
      ),
    ],
    this.backgroundRemoval = const BackgroundRemovalAdjustment(),
    this.showOriginal = false,
  });

  final List<CreativeLayer> layers;
  final LightAdjustment light;
  final ColorAdjustment color;
  final ColorGradingAdjustment colorGrading;
  final EffectsAdjustment effects;
  final DetailAdjustment detail;
  final LensBlurAdjustment lensBlur;
  final LensAdjustment lens;
  final CropAdjustment crop;
  final RetouchAdjustment retouch;
  final PresetAdjustment preset;
  final List<MaskLayer> masks;
  final BackgroundRemovalAdjustment backgroundRemoval;
  final bool showOriginal;

  EditConfig copyWith({
    List<CreativeLayer>? layers,
    LightAdjustment? light,
    ColorAdjustment? color,
    ColorGradingAdjustment? colorGrading,
    EffectsAdjustment? effects,
    DetailAdjustment? detail,
    LensBlurAdjustment? lensBlur,
    LensAdjustment? lens,
    CropAdjustment? crop,
    RetouchAdjustment? retouch,
    PresetAdjustment? preset,
    List<MaskLayer>? masks,
    BackgroundRemovalAdjustment? backgroundRemoval,
    bool? showOriginal,
  }) {
    return EditConfig(
      layers: layers ?? this.layers,
      light: light ?? this.light,
      color: color ?? this.color,
      colorGrading: colorGrading ?? this.colorGrading,
      effects: effects ?? this.effects,
      detail: detail ?? this.detail,
      lensBlur: lensBlur ?? this.lensBlur,
      lens: lens ?? this.lens,
      crop: crop ?? this.crop,
      retouch: retouch ?? this.retouch,
      preset: preset ?? this.preset,
      masks: masks ?? this.masks,
      backgroundRemoval: backgroundRemoval ?? this.backgroundRemoval,
      showOriginal: showOriginal ?? this.showOriginal,
    );
  }

  Map<String, dynamic> toJson() => {
        if (layers.isNotEmpty) 'layers': layers.map((l)=>l.toJson()).toList(),
        'light': light.toJson(),
        'color': color.toJson(),
        'colorGrading': colorGrading.toJson(),
        'effects': effects.toJson(),
        'detail': detail.toJson(),
        'lensBlur': lensBlur.toJson(),
        'lens': lens.toJson(),
        'crop': crop.toJson(),
        'retouch': retouch.toJson(),
        'preset': preset.toJson(),
        'masks': masks.map((m) => m.toJson()).toList(),
        'backgroundRemoval': backgroundRemoval.toJson(),
      };

  factory EditConfig.fromJson(Map<String, dynamic> json) {
    final masksRaw = json['masks'] as List<dynamic>?;
    return EditConfig(
      layers: (json['layers'] as List? ?? const []).whereType<Map<String,dynamic>>()
          .map(CreativeLayer.fromJson).toList(growable:false),
      light: json['light'] is Map<String, dynamic>
          ? LightAdjustment.fromJson(json['light'] as Map<String, dynamic>)
          : const LightAdjustment(),
      color: json['color'] is Map<String, dynamic>
          ? ColorAdjustment.fromJson(json['color'] as Map<String, dynamic>)
          : const ColorAdjustment(),
      colorGrading: json['colorGrading'] is Map<String, dynamic>
          ? ColorGradingAdjustment.fromJson(
              json['colorGrading'] as Map<String, dynamic>,
            )
          : const ColorGradingAdjustment(),
      effects: json['effects'] is Map<String, dynamic>
          ? EffectsAdjustment.fromJson(json['effects'] as Map<String, dynamic>)
          : const EffectsAdjustment(),
      detail: json['detail'] is Map<String, dynamic>
          ? DetailAdjustment.fromJson(json['detail'] as Map<String, dynamic>)
          : const DetailAdjustment(),
      lensBlur: json['lensBlur'] is Map<String, dynamic>
          ? LensBlurAdjustment.fromJson(
              json['lensBlur'] as Map<String, dynamic>,
            )
          : const LensBlurAdjustment(),
      lens: json['lens'] is Map<String, dynamic>
          ? LensAdjustment.fromJson(json['lens'] as Map<String, dynamic>)
          : const LensAdjustment(),
      crop: json['crop'] is Map<String, dynamic>
          ? CropAdjustment.fromJson(json['crop'] as Map<String, dynamic>)
          : const CropAdjustment(),
      retouch: json['retouch'] is Map<String, dynamic>
          ? RetouchAdjustment.fromJson(json['retouch'] as Map<String, dynamic>)
          : const RetouchAdjustment(),
      preset: json['preset'] is Map<String, dynamic>
          ? PresetAdjustment.fromJson(json['preset'] as Map<String, dynamic>)
          : const PresetAdjustment(),
      masks: masksRaw != null
          ? masksRaw
              .whereType<Map<String, dynamic>>()
              .map(MaskLayer.fromJson)
              .toList()
          : const EditConfig().masks,
      backgroundRemoval: json['backgroundRemoval'] is Map<String, dynamic>
          ? BackgroundRemovalAdjustment.fromJson(
              json['backgroundRemoval'] as Map<String, dynamic>,
            )
          : const BackgroundRemovalAdjustment(),
    );
  }
}

enum ToneCurveChannel { rgb, red, green, blue }

class LightAdjustment {
  const LightAdjustment({
    this.exposureEv = 0.0,
    this.contrast = 0.0,
    this.highlights = 0.0,
    this.shadows = 0.0,
    this.curvePoints = defaultCurve,
    this.redCurvePoints = defaultCurve,
    this.greenCurvePoints = defaultCurve,
    this.blueCurvePoints = defaultCurve,
  });

  static const List<CurvePoint> defaultCurve = [
    CurvePoint(0.0, 0.0),
    CurvePoint(0.25, 0.25),
    CurvePoint(0.5, 0.5),
    CurvePoint(0.75, 0.75),
    CurvePoint(1.0, 1.0),
  ];

  final double exposureEv;
  final double contrast;
  final double highlights;
  final double shadows;
  final List<CurvePoint> curvePoints;
  final List<CurvePoint> redCurvePoints;
  final List<CurvePoint> greenCurvePoints;
  final List<CurvePoint> blueCurvePoints;

  List<CurvePoint> pointsForChannel(ToneCurveChannel channel) =>
      switch (channel) {
        ToneCurveChannel.rgb => curvePoints,
        ToneCurveChannel.red => redCurvePoints,
        ToneCurveChannel.green => greenCurvePoints,
        ToneCurveChannel.blue => blueCurvePoints,
      };

  LightAdjustment withChannelPoints(
    ToneCurveChannel channel,
    List<CurvePoint> points,
  ) =>
      switch (channel) {
        ToneCurveChannel.rgb => copyWith(curvePoints: points),
        ToneCurveChannel.red => copyWith(redCurvePoints: points),
        ToneCurveChannel.green => copyWith(greenCurvePoints: points),
        ToneCurveChannel.blue => copyWith(blueCurvePoints: points),
      };

  LightAdjustment copyWith({
    double? exposureEv,
    double? contrast,
    double? highlights,
    double? shadows,
    List<CurvePoint>? curvePoints,
    List<CurvePoint>? redCurvePoints,
    List<CurvePoint>? greenCurvePoints,
    List<CurvePoint>? blueCurvePoints,
  }) {
    return LightAdjustment(
      exposureEv: exposureEv ?? this.exposureEv,
      contrast: contrast ?? this.contrast,
      highlights: highlights ?? this.highlights,
      shadows: shadows ?? this.shadows,
      curvePoints: curvePoints ?? this.curvePoints,
      redCurvePoints: redCurvePoints ?? this.redCurvePoints,
      greenCurvePoints: greenCurvePoints ?? this.greenCurvePoints,
      blueCurvePoints: blueCurvePoints ?? this.blueCurvePoints,
    );
  }

  Map<String, dynamic> toJson() => {
        'exposureEv': exposureEv,
        'contrast': contrast,
        'highlights': highlights,
        'shadows': shadows,
        'curvePoints': curvePoints.map((p) => [p.x, p.y]).toList(),
        'redCurvePoints': redCurvePoints.map((p) => [p.x, p.y]).toList(),
        'greenCurvePoints': greenCurvePoints.map((p) => [p.x, p.y]).toList(),
        'blueCurvePoints': blueCurvePoints.map((p) => [p.x, p.y]).toList(),
      };

  static List<CurvePoint> _parseCurve(dynamic raw) {
    if (raw is! List) return defaultCurve;
    final parsed = <CurvePoint>[];
    for (final item in raw) {
      if (item is List && item.length >= 2) {
        parsed.add(
          CurvePoint(
            (item[0] as num).toDouble(),
            (item[1] as num).toDouble(),
          ),
        );
      }
    }
    return parsed.length >= 2 ? parsed : defaultCurve;
  }

  factory LightAdjustment.fromJson(Map<String, dynamic> json) {
    return LightAdjustment(
      exposureEv: (json['exposureEv'] as num?)?.toDouble() ?? 0.0,
      contrast: (json['contrast'] as num?)?.toDouble() ?? 0.0,
      highlights: (json['highlights'] as num?)?.toDouble() ?? 0.0,
      shadows: (json['shadows'] as num?)?.toDouble() ?? 0.0,
      curvePoints: _parseCurve(json['curvePoints']),
      redCurvePoints: _parseCurve(json['redCurvePoints']),
      greenCurvePoints: _parseCurve(json['greenCurvePoints']),
      blueCurvePoints: _parseCurve(json['blueCurvePoints']),
    );
  }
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

  HslChannelAdjustment copyWith({
    double? hue,
    double? saturation,
    double? luminance,
  }) {
    return HslChannelAdjustment(
      hue: hue ?? this.hue,
      saturation: saturation ?? this.saturation,
      luminance: luminance ?? this.luminance,
    );
  }

  Map<String, dynamic> toJson() => {
        'hue': hue,
        'saturation': saturation,
        'luminance': luminance,
      };

  factory HslChannelAdjustment.fromJson(Map<String, dynamic> json) {
    return HslChannelAdjustment(
      hue: (json['hue'] as num?)?.toDouble() ?? 0.0,
      saturation: (json['saturation'] as num?)?.toDouble() ?? 0.0,
      luminance: (json['luminance'] as num?)?.toDouble() ?? 0.0,
    );
  }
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

  HslChannelAdjustment channelFor(HslColorBand band) =>
      hsl[band] ?? const HslChannelAdjustment();

  ColorAdjustment withChannel(HslColorBand band, HslChannelAdjustment value) {
    final next = Map<HslColorBand, HslChannelAdjustment>.from(hsl);
    next[band] = value;
    return copyWith(hsl: next);
  }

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

  factory ColorAdjustment.fromJson(Map<String, dynamic> json) {
    final hslMap = <HslColorBand, HslChannelAdjustment>{};
    final rawHsl = json['hsl'];
    if (rawHsl is Map<String, dynamic>) {
      for (final band in HslColorBand.values) {
        final v = rawHsl[band.name];
        if (v is Map<String, dynamic>) {
          hslMap[band] = HslChannelAdjustment.fromJson(v);
        }
      }
    }
    return ColorAdjustment(
      temperatureK: (json['temperatureK'] as num?)?.toInt() ?? 5400,
      tint: (json['tint'] as num?)?.toDouble() ?? 0.0,
      saturation: (json['saturation'] as num?)?.toDouble() ?? 0.0,
      vibrance: (json['vibrance'] as num?)?.toDouble() ?? 0.0,
      hsl: hslMap,
    );
  }
}

class EffectsAdjustment {
  const EffectsAdjustment({
    this.texture = 0.0,
    this.clarity = 0.0,
    this.dehaze = 0.0,
    this.vignette = 0.0,
    this.grain = 0.0,
    this.glow = 0.0,
  });

  /// Fine micro-contrast & surface texture (`-100..+100`).
  final double texture;

  /// Midtone local contrast (`-100..+100`).
  final double clarity;

  /// Atmospheric haze removal (+) or soft mist/fog (-) (`-100..+100`).
  final double dehaze;

  /// Creative edge vignette (`-100` darkens corners, `+100` brightens corners).
  final double vignette;

  /// Organic film grain (`0..100`).
  final double grain;

  /// Luminous highlight bloom / halation glow ("Sinar") (`0..100`).
  final double glow;

  bool get isActive =>
      texture.abs() > 0.1 ||
      clarity.abs() > 0.1 ||
      dehaze.abs() > 0.1 ||
      vignette.abs() > 0.1 ||
      grain > 0.1 ||
      glow > 0.1;

  EffectsAdjustment copyWith({
    double? texture,
    double? clarity,
    double? dehaze,
    double? vignette,
    double? grain,
    double? glow,
  }) {
    return EffectsAdjustment(
      texture: texture ?? this.texture,
      clarity: clarity ?? this.clarity,
      dehaze: dehaze ?? this.dehaze,
      vignette: vignette ?? this.vignette,
      grain: grain ?? this.grain,
      glow: glow ?? this.glow,
    );
  }

  Map<String, dynamic> toJson() => {
        'texture': texture,
        'clarity': clarity,
        'dehaze': dehaze,
        'vignette': vignette,
        'grain': grain,
        'glow': glow,
      };

  factory EffectsAdjustment.fromJson(Map<String, dynamic> json) {
    return EffectsAdjustment(
      texture: (json['texture'] as num?)?.toDouble().clamp(-100.0, 100.0) ?? 0.0,
      clarity: (json['clarity'] as num?)?.toDouble().clamp(-100.0, 100.0) ?? 0.0,
      dehaze: (json['dehaze'] as num?)?.toDouble().clamp(-100.0, 100.0) ?? 0.0,
      vignette:
          (json['vignette'] as num?)?.toDouble().clamp(-100.0, 100.0) ?? 0.0,
      grain: (json['grain'] as num?)?.toDouble().clamp(0.0, 100.0) ?? 0.0,
      glow: (json['glow'] as num?)?.toDouble().clamp(0.0, 100.0) ?? 0.0,
    );
  }
}

class DetailAdjustment {
  const DetailAdjustment({
    this.sharpen = 0.0,
    this.noiseReduction = 0.0,
    this.colorNoiseReduction = 0.0,
  });

  /// Edge sharpening / unsharp mask (`0..100`).
  final double sharpen;

  /// Edge-preserving luminance noise reduction (`0..100`).
  final double noiseReduction;

  /// Chroma-only color speckle noise reduction (`0..100`).
  final double colorNoiseReduction;

  bool get isActive =>
      sharpen > 0.1 || noiseReduction > 0.1 || colorNoiseReduction > 0.1;

  DetailAdjustment copyWith({
    double? sharpen,
    double? noiseReduction,
    double? colorNoiseReduction,
  }) {
    return DetailAdjustment(
      sharpen: sharpen ?? this.sharpen,
      noiseReduction: noiseReduction ?? this.noiseReduction,
      colorNoiseReduction: colorNoiseReduction ?? this.colorNoiseReduction,
    );
  }

  Map<String, dynamic> toJson() => {
        'sharpen': sharpen,
        'noiseReduction': noiseReduction,
        'colorNoiseReduction': colorNoiseReduction,
      };

  factory DetailAdjustment.fromJson(Map<String, dynamic> json) {
    return DetailAdjustment(
      sharpen: (json['sharpen'] as num?)?.toDouble().clamp(0.0, 100.0) ?? 0.0,
      noiseReduction:
          (json['noiseReduction'] as num?)?.toDouble().clamp(0.0, 100.0) ?? 0.0,
      colorNoiseReduction:
          (json['colorNoiseReduction'] as num?)?.toDouble().clamp(0.0, 100.0) ??
              0.0,
    );
  }
}

class ColorGradingAdjustment {
  const ColorGradingAdjustment({
    this.shadowHue = 210.0,
    this.shadowSat = 0.0,
    this.midtoneHue = 35.0,
    this.midtoneSat = 0.0,
    this.highlightHue = 42.0,
    this.highlightSat = 0.0,
    this.balance = 0.0,
  });

  /// Hue in degrees (`0..360`) and saturation (`0..100`) per tonal range.
  final double shadowHue;
  final double shadowSat;
  final double midtoneHue;
  final double midtoneSat;
  final double highlightHue;
  final double highlightSat;

  /// Shifts transition between shadows & highlights (`-100..+100`).
  final double balance;

  bool get isActive =>
      shadowSat > 0.5 || midtoneSat > 0.5 || highlightSat > 0.5;

  ColorGradingAdjustment copyWith({
    double? shadowHue,
    double? shadowSat,
    double? midtoneHue,
    double? midtoneSat,
    double? highlightHue,
    double? highlightSat,
    double? balance,
  }) {
    return ColorGradingAdjustment(
      shadowHue: shadowHue ?? this.shadowHue,
      shadowSat: shadowSat ?? this.shadowSat,
      midtoneHue: midtoneHue ?? this.midtoneHue,
      midtoneSat: midtoneSat ?? this.midtoneSat,
      highlightHue: highlightHue ?? this.highlightHue,
      highlightSat: highlightSat ?? this.highlightSat,
      balance: balance ?? this.balance,
    );
  }

  Map<String, dynamic> toJson() => {
        'shadowHue': shadowHue,
        'shadowSat': shadowSat,
        'midtoneHue': midtoneHue,
        'midtoneSat': midtoneSat,
        'highlightHue': highlightHue,
        'highlightSat': highlightSat,
        'balance': balance,
      };

  factory ColorGradingAdjustment.fromJson(Map<String, dynamic> json) {
    return ColorGradingAdjustment(
      shadowHue: (json['shadowHue'] as num?)?.toDouble().clamp(0.0, 360.0) ?? 210.0,
      shadowSat: (json['shadowSat'] as num?)?.toDouble().clamp(0.0, 100.0) ?? 0.0,
      midtoneHue: (json['midtoneHue'] as num?)?.toDouble().clamp(0.0, 360.0) ?? 35.0,
      midtoneSat: (json['midtoneSat'] as num?)?.toDouble().clamp(0.0, 100.0) ?? 0.0,
      highlightHue:
          (json['highlightHue'] as num?)?.toDouble().clamp(0.0, 360.0) ?? 42.0,
      highlightSat:
          (json['highlightSat'] as num?)?.toDouble().clamp(0.0, 100.0) ?? 0.0,
      balance: (json['balance'] as num?)?.toDouble().clamp(-100.0, 100.0) ?? 0.0,
    );
  }
}

class LensBlurAdjustment {
  const LensBlurAdjustment({
    this.amount = 0.0,
    this.bokehBoost = 25.0,
    this.invertFocus = false,
  });

  /// Background bokeh blur amount (`0..100`).
  final double amount;

  /// Specular bokeh highlight lift (`0..100`).
  final double bokehBoost;

  /// When `true`, blurs foreground subject instead of background.
  final bool invertFocus;

  bool get isActive => amount > 0.5;

  /// Simulated lens aperture label (`f/16` at 0% down to `f/1.4` at 100%).
  String get apertureLabel {
    if (amount < 1.0) return 'f/16';
    final fStop = 16.0 * (1.0 - (amount / 100.0) * 0.9125);
    return 'f/${fStop.clamp(1.4, 16.0).toStringAsFixed(1)}';
  }

  LensBlurAdjustment copyWith({
    double? amount,
    double? bokehBoost,
    bool? invertFocus,
  }) {
    return LensBlurAdjustment(
      amount: amount ?? this.amount,
      bokehBoost: bokehBoost ?? this.bokehBoost,
      invertFocus: invertFocus ?? this.invertFocus,
    );
  }

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'bokehBoost': bokehBoost,
        'invertFocus': invertFocus,
      };

  factory LensBlurAdjustment.fromJson(Map<String, dynamic> json) {
    return LensBlurAdjustment(
      amount: (json['amount'] as num?)?.toDouble().clamp(0.0, 100.0) ?? 0.0,
      bokehBoost:
          (json['bokehBoost'] as num?)?.toDouble().clamp(0.0, 100.0) ?? 25.0,
      invertFocus: json['invertFocus'] as bool? ?? false,
    );
  }
}

class EditSnapshot {
  const EditSnapshot({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.config,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final EditConfig config;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'config': config.toJson(),
      };

  factory EditSnapshot.fromJson(Map<String, dynamic> json) {
    return EditSnapshot(
      id: json['id'] as String? ?? 'snap',
      name: json['name'] as String? ?? 'Versi',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      config: json['config'] is Map<String, dynamic>
          ? EditConfig.fromJson(json['config'] as Map<String, dynamic>)
          : const EditConfig(),
    );
  }
}

class LensAdjustment {
  const LensAdjustment({
    this.horizonDegrees = 0.0,
    this.verticalPerspective = 0.0,
    this.horizontalPerspective = 0.0,
    this.lensDistortionEnabled = false,
    this.distortionStrength = -14.0,
    this.vignetteCorrection = 0.0,
    this.chromaticAberrationFix = false,
  });

  final double horizonDegrees;

  /// Vertical keystone tilt transform (`-50..+50`) for architectural straightening.
  final double verticalPerspective;

  /// Horizontal keystone tilt transform (`-50..+50`).
  final double horizontalPerspective;

  final bool lensDistortionEnabled;

  /// Radial barrel/pincushion distortion correction (`-50..+50`, default `-14`).
  final double distortionStrength;

  /// Optical vignette removal / creative vignette (`-100..+100`).
  final double vignetteCorrection;

  final bool chromaticAberrationFix;

  LensAdjustment copyWith({
    double? horizonDegrees,
    double? verticalPerspective,
    double? horizontalPerspective,
    bool? lensDistortionEnabled,
    double? distortionStrength,
    double? vignetteCorrection,
    bool? chromaticAberrationFix,
  }) {
    return LensAdjustment(
      horizonDegrees: horizonDegrees ?? this.horizonDegrees,
      verticalPerspective: verticalPerspective ?? this.verticalPerspective,
      horizontalPerspective:
          horizontalPerspective ?? this.horizontalPerspective,
      lensDistortionEnabled:
          lensDistortionEnabled ?? this.lensDistortionEnabled,
      distortionStrength: distortionStrength ?? this.distortionStrength,
      vignetteCorrection: vignetteCorrection ?? this.vignetteCorrection,
      chromaticAberrationFix:
          chromaticAberrationFix ?? this.chromaticAberrationFix,
    );
  }

  Map<String, dynamic> toJson() => {
        'horizonDegrees': horizonDegrees,
        'verticalPerspective': verticalPerspective,
        'horizontalPerspective': horizontalPerspective,
        'lensDistortionEnabled': lensDistortionEnabled,
        'distortionStrength': distortionStrength,
        'vignetteCorrection': vignetteCorrection,
        'chromaticAberrationFix': chromaticAberrationFix,
      };

  factory LensAdjustment.fromJson(Map<String, dynamic> json) {
    return LensAdjustment(
      horizonDegrees: (json['horizonDegrees'] as num?)?.toDouble() ?? 0.0,
      verticalPerspective:
          (json['verticalPerspective'] as num?)?.toDouble().clamp(-50.0, 50.0) ??
              0.0,
      horizontalPerspective:
          (json['horizontalPerspective'] as num?)?.toDouble().clamp(-50.0, 50.0) ??
              0.0,
      lensDistortionEnabled: json['lensDistortionEnabled'] as bool? ?? false,
      distortionStrength:
          (json['distortionStrength'] as num?)?.toDouble() ?? -14.0,
      vignetteCorrection:
          (json['vignetteCorrection'] as num?)?.toDouble() ?? 0.0,
      chromaticAberrationFix: json['chromaticAberrationFix'] as bool? ?? false,
    );
  }
}

enum PresetCategory { all, film, portrait, cinema, mono, custom }

class StudioPreset {
  const StudioPreset({
    required this.id,
    required this.name,
    required this.category,
    required this.shaderIndex,
    this.customConfig,
  });

  final String id;
  final String name;
  final PresetCategory category;
  final int shaderIndex;
  final EditConfig? customConfig;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.name,
        'shaderIndex': shaderIndex,
        'customConfig': customConfig?.toJson(),
      };

  factory StudioPreset.fromJson(Map<String, dynamic> json) {
    return StudioPreset(
      id: json['id'] as String? ?? 'custom',
      name: json['name'] as String? ?? 'Kustom',
      category: PresetCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => PresetCategory.custom,
      ),
      shaderIndex: (json['shaderIndex'] as num?)?.toInt() ?? 0,
      customConfig: json['customConfig'] is Map<String, dynamic>
          ? EditConfig.fromJson(json['customConfig'] as Map<String, dynamic>)
          : null,
    );
  }

  static const List<StudioPreset> builtIn = [
    StudioPreset(
      id: 'natural',
      name: 'Natural',
      category: PresetCategory.all,
      shaderIndex: 0,
    ),
    StudioPreset(
      id: 'filmic',
      name: 'Filmic',
      category: PresetCategory.film,
      shaderIndex: 1,
    ),
    StudioPreset(
      id: 'noir',
      name: 'Noir',
      category: PresetCategory.mono,
      shaderIndex: 2,
    ),
    StudioPreset(
      id: 'nordic',
      name: 'Nordic',
      category: PresetCategory.film,
      shaderIndex: 3,
    ),
    StudioPreset(
      id: 'cobalt',
      name: 'Cobalt',
      category: PresetCategory.cinema,
      shaderIndex: 4,
    ),
    StudioPreset(
      id: 'kodak_gold',
      name: 'Kodak Gold',
      category: PresetCategory.film,
      shaderIndex: 5,
    ),
    StudioPreset(
      id: 'fuji_velvet',
      name: 'Fuji Velvet',
      category: PresetCategory.film,
      shaderIndex: 6,
    ),
    StudioPreset(
      id: 'matte_fade',
      name: 'Matte Fade',
      category: PresetCategory.film,
      shaderIndex: 7,
    ),
    StudioPreset(
      id: 'golden_hour',
      name: 'Golden Hour',
      category: PresetCategory.portrait,
      shaderIndex: 8,
    ),
    StudioPreset(
      id: 'soft_peach',
      name: 'Soft Peach',
      category: PresetCategory.portrait,
      shaderIndex: 9,
    ),
    StudioPreset(
      id: 'creamy_studio',
      name: 'Creamy',
      category: PresetCategory.portrait,
      shaderIndex: 10,
    ),
    StudioPreset(
      id: 'teal_orange',
      name: 'Teal Orange',
      category: PresetCategory.cinema,
      shaderIndex: 11,
    ),
    StudioPreset(
      id: 'cyber_neon',
      name: 'Cyber Neon',
      category: PresetCategory.cinema,
      shaderIndex: 12,
    ),
    StudioPreset(
      id: 'moody_forest',
      name: 'Moody Green',
      category: PresetCategory.cinema,
      shaderIndex: 13,
    ),
    StudioPreset(
      id: 'vintage_sepia',
      name: 'Sepia 1978',
      category: PresetCategory.film,
      shaderIndex: 14,
    ),
    StudioPreset(
      id: 'silver_bw',
      name: 'Silver B&W',
      category: PresetCategory.mono,
      shaderIndex: 15,
    ),
    StudioPreset(
      id: 'high_key_mono',
      name: 'High-Key',
      category: PresetCategory.mono,
      shaderIndex: 16,
    ),
    StudioPreset(
      id: 'vivid_pop',
      name: 'Vivid Pop',
      category: PresetCategory.portrait,
      shaderIndex: 17,
    ),
  ];

  static int shaderIndexForId(String id) {
    for (final p in builtIn) {
      if (p.id == id) return p.shaderIndex;
    }
    return 0;
  }
}

class PresetAdjustment {
  const PresetAdjustment({
    this.presetId = 'filmic',
    this.intensity = 0.80,
    this.shaderIndex,
  });

  final String presetId;
  final double intensity;
  final int? shaderIndex;

  int get resolvedShaderIndex =>
      shaderIndex ?? StudioPreset.shaderIndexForId(presetId);

  PresetAdjustment copyWith({
    String? presetId,
    double? intensity,
    int? shaderIndex,
  }) {
    return PresetAdjustment(
      presetId: presetId ?? this.presetId,
      intensity: intensity ?? this.intensity,
      shaderIndex: shaderIndex ?? this.shaderIndex,
    );
  }

  Map<String, dynamic> toJson() => {
        'presetId': presetId,
        'intensity': intensity,
        if (shaderIndex != null) 'shaderIndex': shaderIndex,
      };

  factory PresetAdjustment.fromJson(Map<String, dynamic> json) {
    return PresetAdjustment(
      presetId: json['presetId'] as String? ?? 'natural',
      intensity: (json['intensity'] as num?)?.toDouble() ?? 1.0,
      shaderIndex: (json['shaderIndex'] as num?)?.toInt(),
    );
  }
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

  MaskLayer copyWith({
    bool? enabled,
    double? localExposureEv,
    double? localContrast,
    String? label,
  }) {
    return MaskLayer(
      id: id,
      type: type,
      label: label ?? this.label,
      enabled: enabled ?? this.enabled,
      localExposureEv: localExposureEv ?? this.localExposureEv,
      localContrast: localContrast ?? this.localContrast,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'label': label,
        'enabled': enabled,
        'localExposureEv': localExposureEv,
        'localContrast': localContrast,
      };

  factory MaskLayer.fromJson(Map<String, dynamic> json) {
    return MaskLayer(
      id: json['id'] as String? ?? 'mask',
      type: MaskLayerType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => MaskLayerType.linearGradient,
      ),
      label: json['label'] as String? ?? 'Mask',
      enabled: json['enabled'] as bool? ?? true,
      localExposureEv: (json['localExposureEv'] as num?)?.toDouble() ?? 0.0,
      localContrast: (json['localContrast'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class CropAdjustment {
  const CropAdjustment({
    this.left = 0.0,
    this.top = 0.0,
    this.right = 1.0,
    this.bottom = 1.0,
    this.aspectPresetId = 'free',
    this.flipHorizontal = false,
    this.flipVertical = false,
    this.quarterTurns = 0,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;
  final String aspectPresetId;
  final bool flipHorizontal;
  final bool flipVertical;

  /// Clockwise 90-degree rotation count (`0..3`).
  final int quarterTurns;

  double get widthFraction => (right - left).clamp(0.08, 1.0);
  double get heightFraction => (bottom - top).clamp(0.08, 1.0);

  bool get isCropped =>
      left > 0.002 || top > 0.002 || right < 0.998 || bottom < 0.998;

  bool get isModified =>
      isCropped || flipHorizontal || flipVertical || (quarterTurns % 4 != 0);

  CropAdjustment copyWith({
    double? left,
    double? top,
    double? right,
    double? bottom,
    String? aspectPresetId,
    bool? flipHorizontal,
    bool? flipVertical,
    int? quarterTurns,
  }) {
    return CropAdjustment(
      left: left ?? this.left,
      top: top ?? this.top,
      right: right ?? this.right,
      bottom: bottom ?? this.bottom,
      aspectPresetId: aspectPresetId ?? this.aspectPresetId,
      flipHorizontal: flipHorizontal ?? this.flipHorizontal,
      flipVertical: flipVertical ?? this.flipVertical,
      quarterTurns: quarterTurns ?? this.quarterTurns,
    );
  }

  Map<String, dynamic> toJson() => {
        'left': left,
        'top': top,
        'right': right,
        'bottom': bottom,
        'aspectPresetId': aspectPresetId,
        'flipHorizontal': flipHorizontal,
        'flipVertical': flipVertical,
        'quarterTurns': quarterTurns,
      };

  factory CropAdjustment.fromJson(Map<String, dynamic> json) {
    return CropAdjustment(
      left: (json['left'] as num?)?.toDouble().clamp(0.0, 0.9) ?? 0.0,
      top: (json['top'] as num?)?.toDouble().clamp(0.0, 0.9) ?? 0.0,
      right: (json['right'] as num?)?.toDouble().clamp(0.1, 1.0) ?? 1.0,
      bottom: (json['bottom'] as num?)?.toDouble().clamp(0.1, 1.0) ?? 1.0,
      aspectPresetId: json['aspectPresetId'] as String? ?? 'free',
      flipHorizontal: json['flipHorizontal'] as bool? ?? false,
      flipVertical: json['flipVertical'] as bool? ?? false,
      quarterTurns: ((json['quarterTurns'] as num?)?.toInt() ?? 0) % 4,
    );
  }
}

class RecentPresetUsage {
  const RecentPresetUsage({
    required this.presetId,
    required this.name,
    required this.shaderIndex,
    required this.config,
    required this.usedAt,
  });

  final String presetId;
  final String name;
  final int shaderIndex;
  final EditConfig config;
  final DateTime usedAt;

  Map<String, dynamic> toJson() => {
        'presetId': presetId,
        'name': name,
        'shaderIndex': shaderIndex,
        'config': config.toJson(),
        'usedAt': usedAt.toIso8601String(),
      };

  factory RecentPresetUsage.fromJson(Map<String, dynamic> json) {
    return RecentPresetUsage(
      presetId: json['presetId'] as String? ?? 'natural',
      name: json['name'] as String? ?? 'Preset',
      shaderIndex: (json['shaderIndex'] as num?)?.toInt() ?? 0,
      config: json['config'] is Map<String, dynamic>
          ? EditConfig.fromJson(json['config'] as Map<String, dynamic>)
          : const EditConfig(),
      usedAt: DateTime.tryParse(json['usedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

enum BackgroundReplacementMode { none, transparent, color, black, white, blur }

class RetouchAdjustment {
  const RetouchAdjustment({
    this.skinSmooth = 0.0,
    this.faceBrighten = 0.0,
    this.warmGlow = 0.0,
    this.softenShadows = 0.0,
  });

  final double skinSmooth;
  final double faceBrighten;
  final double warmGlow;
  final double softenShadows;

  bool get isActive =>
      skinSmooth > 0.001 ||
      faceBrighten > 0.001 ||
      warmGlow > 0.001 ||
      softenShadows > 0.001;

  RetouchAdjustment copyWith({
    double? skinSmooth,
    double? faceBrighten,
    double? warmGlow,
    double? softenShadows,
  }) {
    return RetouchAdjustment(
      skinSmooth: skinSmooth ?? this.skinSmooth,
      faceBrighten: faceBrighten ?? this.faceBrighten,
      warmGlow: warmGlow ?? this.warmGlow,
      softenShadows: softenShadows ?? this.softenShadows,
    );
  }

  Map<String, dynamic> toJson() => {
        'skinSmooth': skinSmooth,
        'faceBrighten': faceBrighten,
        'warmGlow': warmGlow,
        'softenShadows': softenShadows,
      };

  factory RetouchAdjustment.fromJson(Map<String, dynamic> json) {
    return RetouchAdjustment(
      skinSmooth: (json['skinSmooth'] as num?)?.toDouble() ?? 0.0,
      faceBrighten: (json['faceBrighten'] as num?)?.toDouble() ?? 0.0,
      warmGlow: (json['warmGlow'] as num?)?.toDouble() ?? 0.0,
      softenShadows: (json['softenShadows'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class MaskBrushStroke {
  const MaskBrushStroke({
    required this.x,
    required this.y,
    this.radius = 0.06,
    this.restore = true,
  });

  final double x;
  final double y;
  final double radius;
  final bool restore;

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'radius': radius,
        'restore': restore,
      };

  factory MaskBrushStroke.fromJson(Map<String, dynamic> json) {
    return MaskBrushStroke(
      x: (json['x'] as num?)?.toDouble() ?? 0.5,
      y: (json['y'] as num?)?.toDouble() ?? 0.5,
      radius: (json['radius'] as num?)?.toDouble() ?? 0.06,
      restore: json['restore'] as bool? ?? true,
    );
  }
}

class BackgroundRemovalAdjustment {
  const BackgroundRemovalAdjustment({
    this.mode = BackgroundReplacementMode.none,
    this.edgeSmoothness = 0.22,
    this.edgeRefineEnabled = true,
    this.backgroundColorValue = 0xFFFFFFFF,
    this.brushStrokes = const <MaskBrushStroke>[],
  });

  final BackgroundReplacementMode mode;
  final double edgeSmoothness;
  final bool edgeRefineEnabled;

  /// ARGB 32-bit color used when [mode] is [BackgroundReplacementMode.color].
  final int backgroundColorValue;
  final List<MaskBrushStroke> brushStrokes;

  int get resolvedBgColorValue => switch (mode) {
        BackgroundReplacementMode.black => 0xFF0A0A0A,
        BackgroundReplacementMode.white => 0xFFFFFFFF,
        _ => backgroundColorValue,
      };

  int get shaderModeIndex => switch (mode) {
        BackgroundReplacementMode.none => 0,
        BackgroundReplacementMode.transparent => 1,
        BackgroundReplacementMode.color ||
        BackgroundReplacementMode.black ||
        BackgroundReplacementMode.white =>
          2,
        BackgroundReplacementMode.blur => 4,
      };

  BackgroundRemovalAdjustment copyWith({
    BackgroundReplacementMode? mode,
    double? edgeSmoothness,
    bool? edgeRefineEnabled,
    int? backgroundColorValue,
    List<MaskBrushStroke>? brushStrokes,
  }) {
    return BackgroundRemovalAdjustment(
      mode: mode ?? this.mode,
      edgeSmoothness: edgeSmoothness ?? this.edgeSmoothness,
      edgeRefineEnabled: edgeRefineEnabled ?? this.edgeRefineEnabled,
      backgroundColorValue: backgroundColorValue ?? this.backgroundColorValue,
      brushStrokes: brushStrokes ?? this.brushStrokes,
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'edgeSmoothness': edgeSmoothness,
        'edgeRefineEnabled': edgeRefineEnabled,
        'backgroundColorValue': backgroundColorValue,
        'brushStrokes': brushStrokes.map((s) => s.toJson()).toList(),
      };

  factory BackgroundRemovalAdjustment.fromJson(Map<String, dynamic> json) {
    final rawStrokes = json['brushStrokes'] as List<dynamic>?;
    return BackgroundRemovalAdjustment(
      mode: BackgroundReplacementMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => BackgroundReplacementMode.none,
      ),
      edgeSmoothness: (json['edgeSmoothness'] as num?)?.toDouble() ?? 0.22,
      edgeRefineEnabled: json['edgeRefineEnabled'] as bool? ?? true,
      backgroundColorValue:
          (json['backgroundColorValue'] as num?)?.toInt() ?? 0xFFFFFFFF,
      brushStrokes: rawStrokes != null
          ? rawStrokes
              .whereType<Map<String, dynamic>>()
              .map(MaskBrushStroke.fromJson)
              .toList()
          : const <MaskBrushStroke>[],
    );
  }
}
