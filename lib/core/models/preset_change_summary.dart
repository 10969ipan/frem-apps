import 'edit_config.dart';

class PresetChangeItem {
  const PresetChangeItem({
    required this.category,
    required this.label,
    required this.value,
  });

  final String category;
  final String label;
  final String value;
}

/// Inspects any built-in or custom [StudioPreset] / [EditConfig] and returns
/// human-readable details of every parameter that the preset modifies.
abstract final class PresetChangeSummary {
  static String signed(double v, {int decimals = 0, String suffix = ''}) {
    final text = decimals == 0 ? v.round().toString() : v.toStringAsFixed(decimals);
    return '${v > 0 ? '+' : ''}$text$suffix';
  }

  /// Detailed parameter list for built-in filter looks (`shaderIndex 0..17`).
  static List<PresetChangeItem> builtInChangesFor(String presetId) {
    return switch (presetId) {
      'natural' => const [
          PresetChangeItem(category: 'Filter', label: 'Warna', value: 'Asli tanpa ubahan'),
        ],
      'filmic' => const [
          PresetChangeItem(category: 'Warna', label: 'Nada Hangat (Merah)', value: '+6%'),
          PresetChangeItem(category: 'Warna', label: 'Biru Redup', value: '-9%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras Film', value: '+12%'),
          PresetChangeItem(category: 'Warna', label: 'Saturasi', value: '94%'),
        ],
      'noir' => const [
          PresetChangeItem(category: 'Warna', label: 'Monokrom B&W', value: '100%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras Tinggi', value: '+38%'),
        ],
      'nordic' => const [
          PresetChangeItem(category: 'Warna', label: 'Nada Dingin (Biru)', value: '+6%'),
          PresetChangeItem(category: 'Warna', label: 'Saturasi Minimal', value: '80%'),
          PresetChangeItem(category: 'Cahaya', label: 'Hitam Halus', value: '+3%'),
        ],
      'cobalt' => const [
          PresetChangeItem(category: 'Warna', label: 'Biru Sinematik', value: '+10%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras', value: '+16%'),
        ],
      'kodak_gold' => const [
          PresetChangeItem(category: 'Warna', label: 'Emas 35mm (Merah)', value: '+10%'),
          PresetChangeItem(category: 'Warna', label: 'Kuning Hangat', value: '+4%'),
          PresetChangeItem(category: 'Warna', label: 'Biru', value: '-16%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras', value: '+10%'),
        ],
      'fuji_velvet' => const [
          PresetChangeItem(category: 'Warna', label: 'Hijau Emerald', value: '+6%'),
          PresetChangeItem(category: 'Warna', label: 'Saturasi Kaya', value: '+12%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras Lembut', value: '+6%'),
        ],
      'matte_fade' => const [
          PresetChangeItem(category: 'Cahaya', label: 'Fade Hitam (Lift)', value: '+8%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras Rendah', value: '-16%'),
          PresetChangeItem(category: 'Warna', label: 'Saturasi', value: '86%'),
        ],
      'golden_hour' => const [
          PresetChangeItem(category: 'Warna', label: 'Cahaya Senja', value: '+14%'),
          PresetChangeItem(category: 'Warna', label: 'Biru', value: '-18%'),
          PresetChangeItem(category: 'Warna', label: 'Vibrance Hangat', value: '+8%'),
        ],
      'soft_peach' => const [
          PresetChangeItem(category: 'Potret', label: 'Merona Kulit', value: '+6%'),
          PresetChangeItem(category: 'Cahaya', label: 'Highlight Lembut', value: '+3%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras Halus', value: '-6%'),
        ],
      'creamy_studio' => const [
          PresetChangeItem(category: 'Potret', label: 'Nada Krem Bersih', value: '+3%'),
          PresetChangeItem(category: 'Warna', label: 'Saturasi Lembut', value: '88%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras Editorial', value: '-5%'),
        ],
      'teal_orange' => const [
          PresetChangeItem(category: 'Sinema', label: 'Bayangan Teal', value: '+11%'),
          PresetChangeItem(category: 'Sinema', label: 'Sorotan Oranye', value: '+12%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras', value: '+18%'),
        ],
      'cyber_neon' => const [
          PresetChangeItem(category: 'Sinema', label: 'Biru & Magenta', value: '+16%'),
          PresetChangeItem(category: 'Warna', label: 'Hijau', value: '-10%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras Malam', value: '+24%'),
        ],
      'moody_forest' => const [
          PresetChangeItem(category: 'Sinema', label: 'Bayangan Gelap', value: '-4%'),
          PresetChangeItem(category: 'Warna', label: 'Saturasi Redup', value: '82%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras Dramatis', value: '+18%'),
        ],
      'vintage_sepia' => const [
          PresetChangeItem(category: 'Film', label: 'Nuansa Sepia', value: '82%'),
          PresetChangeItem(category: 'Warna', label: 'Nada Cokelat Hangat', value: '+8%'),
        ],
      'silver_bw' => const [
          PresetChangeItem(category: 'Mono', label: 'Hitam-Putih Perak', value: '100%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras Midtone', value: '+12%'),
        ],
      'high_key_mono' => const [
          PresetChangeItem(category: 'Mono', label: 'Monokrom Terang', value: '100%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kecerahan', value: '+14%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras', value: '+20%'),
        ],
      'vivid_pop' => const [
          PresetChangeItem(category: 'Warna', label: 'Saturasi Tinggi', value: '+32%'),
          PresetChangeItem(category: 'Cahaya', label: 'Kontras Tajam', value: '+12%'),
        ],
      _ => const [
          PresetChangeItem(category: 'Filter', label: 'Preset Studio', value: 'Aktif'),
        ],
    };
  }

  /// Extracts every non-default adjustment from an [EditConfig].
  static List<PresetChangeItem> fromConfig(EditConfig config) {
    final items = <PresetChangeItem>[];

    // 1. Light
    final l = config.light;
    if (l.exposureEv.abs() >= 0.02) {
      items.add(PresetChangeItem(
        category: 'Cahaya',
        label: 'Eksposur',
        value: '${signed(l.exposureEv, decimals: 2)} EV',
      ));
    }
    if (l.contrast.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Cahaya',
        label: 'Kontras',
        value: signed(l.contrast),
      ));
    }
    if (l.highlights.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Cahaya',
        label: 'Sorotan',
        value: signed(l.highlights),
      ));
    }
    if (l.shadows.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Cahaya',
        label: 'Bayangan',
        value: signed(l.shadows),
      ));
    }
    if (_isCurveModified(l.curvePoints) ||
        _isCurveModified(l.redCurvePoints) ||
        _isCurveModified(l.greenCurvePoints) ||
        _isCurveModified(l.blueCurvePoints)) {
      items.add(const PresetChangeItem(
        category: 'Cahaya',
        label: 'Kurva Nada RGB',
        value: 'Kustom',
      ));
    }

    // 2. Color & HSL
    final c = config.color;
    if ((c.temperatureK - 5400).abs() >= 50) {
      items.add(PresetChangeItem(
        category: 'Warna',
        label: 'Temperatur',
        value: '${c.temperatureK}K',
      ));
    }
    if (c.tint.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Warna',
        label: 'Tint',
        value: signed(c.tint),
      ));
    }
    if (c.saturation.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Warna',
        label: 'Saturasi',
        value: signed(c.saturation),
      ));
    }
    if (c.vibrance.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Warna',
        label: 'Vibrance',
        value: signed(c.vibrance),
      ));
    }
    final modifiedHsl = c.hsl.entries
        .where((e) =>
            e.value.hue.abs() >= 0.5 ||
            e.value.saturation.abs() >= 0.5 ||
            e.value.luminance.abs() >= 0.5)
        .length;
    if (modifiedHsl > 0) {
      items.add(PresetChangeItem(
        category: 'Warna',
        label: 'HSL Selektif',
        value: '$modifiedHsl pita warna',
      ));
    }

    // 2b. 3-Way Color Grading
    final cg = config.colorGrading;
    if (cg.shadowSat >= 1.0) {
      items.add(PresetChangeItem(
        category: 'Color Grading',
        label: 'Bayangan',
        value: 'H${cg.shadowHue.round()}° · ${cg.shadowSat.round()}%',
      ));
    }
    if (cg.midtoneSat >= 1.0) {
      items.add(PresetChangeItem(
        category: 'Color Grading',
        label: 'Midtone',
        value: 'H${cg.midtoneHue.round()}° · ${cg.midtoneSat.round()}%',
      ));
    }
    if (cg.highlightSat >= 1.0) {
      items.add(PresetChangeItem(
        category: 'Color Grading',
        label: 'Sorotan',
        value: 'H${cg.highlightHue.round()}° · ${cg.highlightSat.round()}%',
      ));
    }

    // 3. Base LUT Filter
    final baseIdx = config.preset.resolvedShaderIndex;
    if (baseIdx > 0 && config.preset.intensity > 0.01) {
      final baseName = StudioPreset.builtIn
              .where((p) => p.shaderIndex == baseIdx)
              .map((p) => p.name)
              .firstOrNull ??
          'LUT #$baseIdx';
      items.add(PresetChangeItem(
        category: 'Filter',
        label: 'Gaya $baseName',
        value: '${(config.preset.intensity * 100).round()}%',
      ));
    }

    // 4. Pro Effects (Efek) & Detail
    final fx = config.effects;
    if (fx.texture.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Efek',
        label: 'Tekstur',
        value: signed(fx.texture),
      ));
    }
    if (fx.clarity.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Efek',
        label: 'Kejernihan',
        value: signed(fx.clarity),
      ));
    }
    if (fx.dehaze.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Efek',
        label: 'Efek Kabut',
        value: signed(fx.dehaze),
      ));
    }
    if (fx.vignette.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Efek',
        label: 'Vignette',
        value: signed(fx.vignette),
      ));
    }
    if (fx.grain >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Efek',
        label: 'Grain',
        value: '${fx.grain.round()}%',
      ));
    }
    if (fx.glow >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Efek',
        label: 'Sinar',
        value: '${fx.glow.round()}%',
      ));
    }

    final det = config.detail;
    if (det.sharpen >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Detail',
        label: 'Menajamkan',
        value: '${det.sharpen.round()}',
      ));
    }
    if (det.noiseReduction >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Detail',
        label: 'Noise',
        value: '${det.noiseReduction.round()}',
      ));
    }
    if (det.colorNoiseReduction >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Detail',
        label: 'Noise Warna',
        value: '${det.colorNoiseReduction.round()}',
      ));
    }

    // 5. Poles Wajah (Retouch)
    final r = config.retouch;
    if (r.skinSmooth > 0.01) {
      items.add(PresetChangeItem(
        category: 'Poles',
        label: 'Haluskan Kulit',
        value: '${(r.skinSmooth * 100).round()}%',
      ));
    }
    if (r.faceBrighten > 0.01) {
      items.add(PresetChangeItem(
        category: 'Poles',
        label: 'Cerahkan Wajah',
        value: '${(r.faceBrighten * 100).round()}%',
      ));
    }
    if (r.warmGlow > 0.01) {
      items.add(PresetChangeItem(
        category: 'Poles',
        label: 'Kilau Hangat',
        value: '${(r.warmGlow * 100).round()}%',
      ));
    }
    if (r.softenShadows > 0.01) {
      items.add(PresetChangeItem(
        category: 'Poles',
        label: 'Lembutkan Bayangan',
        value: '${(r.softenShadows * 100).round()}%',
      ));
    }

    // 5. Lens, Perspective & Portrait Bokeh
    final lens = config.lens;
    if (lens.horizonDegrees.abs() >= 0.1) {
      items.add(PresetChangeItem(
        category: 'Lensa',
        label: 'Horizon',
        value: '${signed(lens.horizonDegrees, decimals: 1)}°',
      ));
    }
    if (lens.verticalPerspective.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Lensa',
        label: 'Perspektif V',
        value: signed(lens.verticalPerspective),
      ));
    }
    if (lens.horizontalPerspective.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Lensa',
        label: 'Perspektif H',
        value: signed(lens.horizontalPerspective),
      ));
    }
    if (config.lensBlur.isActive) {
      items.add(PresetChangeItem(
        category: 'Bokeh AI',
        label: 'Lens Blur',
        value: config.lensBlur.apertureLabel,
      ));
    }
    if (lens.lensDistortionEnabled) {
      items.add(PresetChangeItem(
        category: 'Lensa',
        label: 'Distorsi',
        value: signed(lens.distortionStrength),
      ));
    }
    if (lens.vignetteCorrection.abs() >= 0.5) {
      items.add(PresetChangeItem(
        category: 'Lensa',
        label: 'Vignette',
        value: signed(lens.vignetteCorrection),
      ));
    }
    if (lens.chromaticAberrationFix) {
      items.add(const PresetChangeItem(
        category: 'Lensa',
        label: 'Aberasi Kromatik',
        value: 'Aktif',
      ));
    }

    // 6. Masking & Background
    final activeMasks = config.masks.where((m) => m.enabled).toList();
    for (final m in activeMasks) {
      items.add(PresetChangeItem(
        category: 'Masking',
        label: m.label,
        value: m.localExposureEv.abs() >= 0.02
            ? '${signed(m.localExposureEv, decimals: 2)} EV'
            : 'Kontras ${signed(m.localContrast)}',
      ));
    }
    if (config.backgroundRemoval.mode != BackgroundReplacementMode.none) {
      items.add(PresetChangeItem(
        category: 'Latar',
        label: 'Latar Belakang',
        value: switch (config.backgroundRemoval.mode) {
          BackgroundReplacementMode.transparent => 'Transparan',
          BackgroundReplacementMode.color => 'Warna Kustom',
          BackgroundReplacementMode.black => 'Hitam',
          BackgroundReplacementMode.white => 'Putih',
          BackgroundReplacementMode.blur => 'Blur Bokeh',
          BackgroundReplacementMode.none => 'Asli',
        },
      ));
    }

    if (items.isEmpty) {
      items.add(const PresetChangeItem(
        category: 'Umum',
        label: 'Setelan',
        value: 'Standar / Netral',
      ));
    }
    return items;
  }

  /// Resolves the complete list of changes for a [StudioPreset] (built-in or custom).
  static List<PresetChangeItem> forPreset(StudioPreset preset) {
    if (preset.customConfig != null) {
      return fromConfig(preset.customConfig!);
    }
    return builtInChangesFor(preset.id);
  }

  /// Compact 1-line summary (e.g., `Eksposur +0.40 EV · Kontras +15 · Gaya Filmic 85%`).
  static String compactSummary(List<PresetChangeItem> items, {int maxItems = 3}) {
    if (items.isEmpty) return 'Setelan standar';
    final head = items.take(maxItems).map((i) => '${i.label} ${i.value}').join(' · ');
    final extra = items.length - maxItems;
    return extra > 0 ? '$head · +$extra lainnya' : head;
  }

  static bool _isCurveModified(List<CurvePoint> pts) {
    for (final p in pts) {
      if ((p.y - p.x).abs() > 0.015) return true;
    }
    return false;
  }
}
