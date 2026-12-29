import '../models/edit_config.dart';

/// Bidirectional Adobe Lightroom / Camera Raw `.xmp` Preset codec.
///
/// - **Export**: converts any Frem [StudioPreset] into a standard Adobe Lightroom
///   `.xmp` preset (`crs:PresetType="Normal"`) containing Exposure, Contrast,
///   Highlights, Shadows, Temperature, Tint, Saturation, Vibrance, 8-band HSL,
///   Master Tone Curve (`crs:ToneCurvePV2012`), Grayscale flag, Vignette, Lens CA,
///   plus optional `frem:` extensions for lossless round-trips back into Frem.
/// - **Import**: parses any Adobe Lightroom Mobile / Classic `.xmp` preset file
///   into a live Frem [StudioPreset].
abstract final class LightroomXmpPresetCodec {
  static const _hslXmpNames = <HslColorBand, String>{
    HslColorBand.red: 'Red',
    HslColorBand.orange: 'Orange',
    HslColorBand.yellow: 'Yellow',
    HslColorBand.green: 'Green',
    HslColorBand.aqua: 'Aqua',
    HslColorBand.blue: 'Blue',
    HslColorBand.purple: 'Purple',
    HslColorBand.magenta: 'Magenta',
  };

  static String _escapeXml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('"', '&quot;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  /// Exports a Frem [StudioPreset] as an Adobe Lightroom `.xmp` preset string.
  static String exportPresetToXmp(StudioPreset preset) {
    final config = preset.customConfig ??
        EditConfig(
          preset: PresetAdjustment(
            presetId: preset.id,
            intensity: 0.85,
            shaderIndex: preset.shaderIndex,
          ),
        );

    final l = config.light;
    final c = config.color;
    final cg = config.colorGrading;
    final fx = config.effects;
    final det = config.detail;
    final lens = config.lens;
    final combinedVignette =
        (lens.vignetteCorrection + fx.vignette).clamp(-100.0, 100.0);
    final isMono = config.preset.resolvedShaderIndex == 2 ||
        config.preset.resolvedShaderIndex == 15 ||
        config.preset.resolvedShaderIndex == 16;

    final hslAttrs = StringBuffer();
    for (final entry in _hslXmpNames.entries) {
      final ch = c.channelFor(entry.key);
      if (ch.hue.abs() >= 0.5) {
        hslAttrs.writeln('    crs:HueAdjustment${entry.value}="${ch.hue.round()}"');
      }
      if (ch.saturation.abs() >= 0.5) {
        hslAttrs.writeln(
          '    crs:SaturationAdjustment${entry.value}="${ch.saturation.round()}"',
        );
      }
      if (ch.luminance.abs() >= 0.5) {
        hslAttrs.writeln(
          '    crs:LuminanceAdjustment${entry.value}="${ch.luminance.round()}"',
        );
      }
    }

    final curveItems = l.curvePoints
        .map((p) => '     <rdf:li>${(p.x * 255).round()}, ${(p.y * 255).round()}</rdf:li>')
        .join('\n');

    final safeName = _escapeXml(preset.name);
    return '''<x:xmpmeta xmlns:x="adobe:ns:meta/" x:xmptk="Frem Studio 1.0">
 <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
  <rdf:Description rdf:about=""
    xmlns:crs="http://ns.adobe.com/camera-raw-settings/1.0/"
    xmlns:frem="https://frem.studio/ns/1.0/"
    crs:PresetType="Normal"
    crs:SupportsAmount="True"
    crs:Version="15.0"
    crs:ProcessVersion="11.0"
    crs:WhiteBalance="Custom"
    crs:Exposure2012="${l.exposureEv.toStringAsFixed(2)}"
    crs:Contrast2012="${l.contrast.round()}"
    crs:Highlights2012="${l.highlights.round()}"
    crs:Shadows2012="${l.shadows.round()}"
    crs:Temperature="${c.temperatureK}"
    crs:Tint="${c.tint.round()}"
    crs:Saturation="${c.saturation.round()}"
    crs:Vibrance="${c.vibrance.round()}"
    crs:SplitToningShadowHue="${cg.shadowHue.round()}"
    crs:SplitToningShadowSaturation="${cg.shadowSat.round()}"
    crs:ColorGradeMidtoneHue="${cg.midtoneHue.round()}"
    crs:ColorGradeMidtoneSat="${cg.midtoneSat.round()}"
    crs:SplitToningHighlightHue="${cg.highlightHue.round()}"
    crs:SplitToningHighlightSaturation="${cg.highlightSat.round()}"
    crs:SplitToningBalance="${cg.balance.round()}"
    crs:Texture="${fx.texture.round()}"
    crs:Clarity2012="${fx.clarity.round()}"
    crs:Dehaze="${fx.dehaze.round()}"
    crs:GrainAmount="${fx.grain.round()}"
    crs:Sharpness="${det.sharpen.round()}"
    crs:LuminanceSmoothing="${det.noiseReduction.round()}"
    crs:ColorNoiseReduction="${det.colorNoiseReduction.round()}"
    crs:ConvertToGrayscale="${isMono ? 'True' : 'False'}"
    crs:PostCropVignetteAmount="${combinedVignette.round()}"
    crs:LensProfileEnable="${lens.lensDistortionEnabled ? 1 : 0}"
    crs:AutoLateralCA="${lens.chromaticAberrationFix ? 1 : 0}"
${hslAttrs.toString().trimRight()}
    frem:PresetId="${_escapeXml(preset.id)}"
    frem:ShaderIndex="${preset.shaderIndex}"
    frem:PresetIntensity="${config.preset.intensity.toStringAsFixed(2)}"
    frem:Glow="${fx.glow.round()}">
   <crs:Name>
    <rdf:Alt>
     <rdf:li xml:lang="x-default">$safeName</rdf:li>
    </rdf:Alt>
   </crs:Name>
   <crs:Group>
    <rdf:Alt>
     <rdf:li xml:lang="x-default">Frem Studio</rdf:li>
    </rdf:Alt>
   </crs:Group>
   <crs:ToneCurvePV2012>
    <rdf:Seq>
$curveItems
    </rdf:Seq>
   </crs:ToneCurvePV2012>
  </rdf:Description>
 </rdf:RDF>
</x:xmpmeta>''';
  }

  /// Parses an Adobe Lightroom / Camera Raw `.xmp` preset string into a Frem [StudioPreset].
  static StudioPreset parseXmpToPreset(
    String xmp, {
    String? fallbackName,
  }) {
    if (!xmp.contains('crs:') && !xmp.contains('xmpmeta')) {
      throw const FormatException('Not a valid Adobe Lightroom XMP preset.');
    }

    double? readNum(String attr) {
      final m = RegExp('$attr="([^"]+)"').firstMatch(xmp);
      if (m != null) return double.tryParse(m.group(1)!.trim());
      final elem = RegExp('<$attr>([^<]+)</$attr>').firstMatch(xmp);
      if (elem != null) return double.tryParse(elem.group(1)!.trim());
      return null;
    }

    String? readStr(String attr) {
      final m = RegExp('$attr="([^"]+)"').firstMatch(xmp);
      return m?.group(1)?.trim();
    }

    // Parse preset name from <crs:Name><rdf:Alt><rdf:li>...</rdf:li>
    String? parsedName;
    final nameBlock =
        RegExp(r'<crs:Name>[\s\S]*?<rdf:li[^>]*>([^<]+)</rdf:li>', multiLine: true)
            .firstMatch(xmp);
    if (nameBlock != null) {
      parsedName = nameBlock.group(1)?.trim();
    }
    parsedName ??= readStr('crs:Name');
    final name = (parsedName != null && parsedName.isNotEmpty)
        ? parsedName
        : (fallbackName?.replaceAll(RegExp(r'\.[^.]+$'), '') ?? 'Lightroom Preset');

    // Parse Master Tone Curve points from <crs:ToneCurvePV2012>
    var curvePoints = LightAdjustment.defaultCurve;
    final curveBlock =
        RegExp(r'<crs:ToneCurvePV2012>([\s\S]*?)</crs:ToneCurvePV2012>')
            .firstMatch(xmp);
    if (curveBlock != null) {
      final parsedPts = <CurvePoint>[];
      for (final li
          in RegExp(r'<rdf:li>\s*([0-9.]+)\s*,\s*([0-9.]+)\s*</rdf:li>')
              .allMatches(curveBlock.group(1)!)) {
        final px = double.tryParse(li.group(1)!);
        final py = double.tryParse(li.group(2)!);
        if (px != null && py != null) {
          parsedPts.add(
            CurvePoint((px / 255.0).clamp(0.0, 1.0), (py / 255.0).clamp(0.0, 1.0)),
          );
        }
      }
      if (parsedPts.length >= 2) {
        curvePoints = parsedPts;
      }
    }

    // Parse 8-band HSL
    final hsl = <HslColorBand, HslChannelAdjustment>{};
    for (final entry in _hslXmpNames.entries) {
      final h = readNum('crs:HueAdjustment${entry.value}') ?? 0.0;
      final s = readNum('crs:SaturationAdjustment${entry.value}') ?? 0.0;
      final l = readNum('crs:LuminanceAdjustment${entry.value}') ?? 0.0;
      if (h != 0 || s != 0 || l != 0) {
        hsl[entry.key] = HslChannelAdjustment(
          hue: h.clamp(-100.0, 100.0),
          saturation: s.clamp(-100.0, 100.0),
          luminance: l.clamp(-100.0, 100.0),
        );
      }
    }

    final isGrayscale =
        (readStr('crs:ConvertToGrayscale') ?? '').toLowerCase() == 'true';
    final fremShader = readNum('frem:ShaderIndex')?.round();
    final shaderIndex = fremShader ?? (isGrayscale ? 2 : 0);
    final intensity =
        (readNum('frem:PresetIntensity') ?? (isGrayscale ? 1.0 : 0.85))
            .clamp(0.0, 1.0);

    final tempRaw = readNum('crs:Temperature');
    final tempK = tempRaw != null
        ? (tempRaw >= 2000
            ? tempRaw.round().clamp(2500, 9500)
            : (5400 + tempRaw * 35).round().clamp(2500, 9500))
        : 5400;

    final id = 'custom-lr-${DateTime.now().microsecondsSinceEpoch}';
    final cfg = EditConfig(
      light: LightAdjustment(
        exposureEv: (readNum('crs:Exposure2012') ?? 0.0).clamp(-3.0, 3.0),
        contrast: (readNum('crs:Contrast2012') ?? 0.0).clamp(-100.0, 100.0),
        highlights: (readNum('crs:Highlights2012') ?? 0.0).clamp(-100.0, 100.0),
        shadows: (readNum('crs:Shadows2012') ?? 0.0).clamp(-100.0, 100.0),
        curvePoints: curvePoints,
      ),
      color: ColorAdjustment(
        temperatureK: tempK,
        tint: (readNum('crs:Tint') ?? 0.0).clamp(-100.0, 100.0),
        saturation: (readNum('crs:Saturation') ?? 0.0).clamp(-100.0, 100.0),
        vibrance: (readNum('crs:Vibrance') ?? 0.0).clamp(-100.0, 100.0),
        hsl: hsl,
      ),
      colorGrading: ColorGradingAdjustment(
        shadowHue: (readNum('crs:SplitToningShadowHue') ?? 210.0).clamp(0.0, 360.0),
        shadowSat:
            (readNum('crs:SplitToningShadowSaturation') ?? 0.0).clamp(0.0, 100.0),
        midtoneHue:
            (readNum('crs:ColorGradeMidtoneHue') ?? 35.0).clamp(0.0, 360.0),
        midtoneSat:
            (readNum('crs:ColorGradeMidtoneSat') ?? 0.0).clamp(0.0, 100.0),
        highlightHue:
            (readNum('crs:SplitToningHighlightHue') ?? 42.0).clamp(0.0, 360.0),
        highlightSat: (readNum('crs:SplitToningHighlightSaturation') ?? 0.0)
            .clamp(0.0, 100.0),
        balance:
            (readNum('crs:SplitToningBalance') ?? 0.0).clamp(-100.0, 100.0),
      ),
      effects: EffectsAdjustment(
        texture: (readNum('crs:Texture') ?? 0.0).clamp(-100.0, 100.0),
        clarity: (readNum('crs:Clarity2012') ?? 0.0).clamp(-100.0, 100.0),
        dehaze: (readNum('crs:Dehaze') ?? 0.0).clamp(-100.0, 100.0),
        vignette:
            (readNum('crs:PostCropVignetteAmount') ?? 0.0).clamp(-100.0, 100.0),
        grain: (readNum('crs:GrainAmount') ?? 0.0).clamp(0.0, 100.0),
        glow: (readNum('frem:Glow') ?? 0.0).clamp(0.0, 100.0),
      ),
      detail: DetailAdjustment(
        sharpen: (readNum('crs:Sharpness') ?? 0.0).clamp(0.0, 100.0),
        noiseReduction:
            (readNum('crs:LuminanceSmoothing') ?? 0.0).clamp(0.0, 100.0),
        colorNoiseReduction:
            (readNum('crs:ColorNoiseReduction') ?? 0.0).clamp(0.0, 100.0),
      ),
      lens: LensAdjustment(
        horizonDegrees: (readNum('crs:CropAngle') ?? 0.0).clamp(-15.0, 15.0),
        lensDistortionEnabled: (readNum('crs:LensProfileEnable') ?? 0) >= 0.5,
        chromaticAberrationFix: (readNum('crs:AutoLateralCA') ?? 0) >= 0.5,
      ),
      preset: PresetAdjustment(
        presetId: id,
        intensity: intensity,
        shaderIndex: shaderIndex,
      ),
    );

    return StudioPreset(
      id: id,
      name: name,
      category: PresetCategory.custom,
      shaderIndex: shaderIndex,
      customConfig: cfg,
    );
  }
}
