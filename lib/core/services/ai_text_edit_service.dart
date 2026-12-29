import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/edit_config.dart';

class AiTextEditResult {
  const AiTextEditResult({
    required this.config,
    required this.summary,
    required this.usedCloudAi,
  });

  final EditConfig config;
  final String summary;
  final bool usedCloudAi;
}

/// Hybrid **AI Text-to-Edit** assistant:
/// - **Offline Instant AI** (default): parses Indonesian & English natural-language
///   photo editing prompts directly on device into non-destructive [EditConfig] sliders.
/// - **Optional Cloud Gemini API**: when user sets a Gemini API key in Settings,
///   calls Gemini 2.0 Flash with structured JSON output to translate arbitrary
///   creative requests into exact non-destructive Frem adjustments.
abstract final class FremAiTextEditService {
  static const List<String> quickSuggestionsId = [
    'Hangat seperti senja & dramatis',
    'Cerah bersih & pastel lembut',
    'Hitam putih kontras tinggi + grain',
    'Sinematik teal & oranye',
    'Tajam jernih & langit biru',
    'Bokeh potret lembut f/1.8',
  ];

  static Future<AiTextEditResult> applyPrompt({
    required String prompt,
    required EditConfig current,
    String? cloudflareWorkerUrl,
    String? geminiApiKey,
  }) async {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) {
      return AiTextEditResult(
        config: current,
        summary: 'Masukkan deskripsi edit terlebih dahulu.',
        usedCloudAi: false,
      );
    }

    if (cloudflareWorkerUrl != null &&
        (cloudflareWorkerUrl.trim().startsWith('http://') ||
            cloudflareWorkerUrl.trim().startsWith('https://'))) {
      final cf = await _tryCloudflareWorkerEdit(
        prompt: trimmed,
        current: current,
        workerUrl: cloudflareWorkerUrl.trim().replaceAll(RegExp(r'/+$'), ''),
      );
      if (cf != null) return cf;
    }

    if (geminiApiKey != null && geminiApiKey.trim().isNotEmpty) {
      final cloud = await _tryGeminiCloudEdit(
        prompt: trimmed,
        current: current,
        apiKey: geminiApiKey.trim(),
      );
      if (cloud != null) return cloud;
    }

    return applyOfflinePrompt(prompt: trimmed, current: current);
  }

  static Future<AiTextEditResult?> _tryCloudflareWorkerEdit({
    required String prompt,
    required EditConfig current,
    required String workerUrl,
  }) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$workerUrl/text-edit'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'prompt': prompt}),
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return null;
      final map = jsonDecode(resp.body) as Map<String, dynamic>;
      return _applyJsonMapToConfig(
        map,
        current,
        defaultSummary: 'Penyesuaian Cloudflare AI diterapkan.',
      );
    } catch (_) {
      return null;
    }
  }

  static Future<AiTextEditResult?> _tryGeminiCloudEdit({
    required String prompt,
    required EditConfig current,
    required String apiKey,
  }) async {
    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$apiKey',
      );
      final sysPrompt = '''
You are a professional mobile photo colorist for Frem Studio.
Convert the user's editing instruction into a compact JSON object with ONLY the numeric fields to adjust:
{
  "summary": "short 1-sentence explanation in user's language",
  "exposureEv": number (-2.0 to 2.0),
  "contrast": number (-100 to 100),
  "highlights": number (-100 to 100),
  "shadows": number (-100 to 100),
  "temperatureK": int (2800 to 8800),
  "tint": number (-100 to 100),
  "saturation": number (-100 to 100),
  "vibrance": number (-100 to 100),
  "texture": number (-100 to 100),
  "clarity": number (-100 to 100),
  "dehaze": number (-100 to 100),
  "vignette": number (-100 to 100),
  "grain": number (0 to 100),
  "glow": number (0 to 100),
  "sharpen": number (0 to 100),
  "lensBlur": number (0 to 100),
  "shadowHue": number (0 to 360),
  "shadowSat": number (0 to 100),
  "highlightHue": number (0 to 360),
  "highlightSat": number (0 to 100),
  "presetId": one of ["natural","filmic","noir","nordic","cobalt","kodak_gold","fuji_velvet","matte_fade","golden_hour","soft_peach","creamy_studio","teal_orange","cyber_neon","moody_forest","vintage_sepia","silver_bw","high_key_mono","vivid_pop"]
}
Return ONLY valid JSON without markdown code fences.
User request: "$prompt"
''';

      final resp = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': sysPrompt},
                  ],
                },
              ],
              'generationConfig': {
                'responseMimeType': 'application/json',
                'temperature': 0.3,
              },
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (resp.statusCode != 200) return null;
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      final candidates = body['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) return null;
      final text = candidates.first['content']?['parts']?[0]?['text'] as String?;
      if (text == null || text.trim().isEmpty) return null;

      final cleanJson = text
          .trim()
          .replaceAll(RegExp(r'^```json\s*'), '')
          .replaceAll(RegExp(r'```$'), '')
          .trim();
      final map = jsonDecode(cleanJson) as Map<String, dynamic>;
      return _applyJsonMapToConfig(
        map,
        current,
        defaultSummary: 'Penyesuaian Cloud AI Gemini diterapkan.',
      );
    } catch (_) {
      return null;
    }
  }

  static AiTextEditResult _applyJsonMapToConfig(
    Map<String, dynamic> map,
    EditConfig current, {
    required String defaultSummary,
  }) {
    double? d(String k) => (map[k] as num?)?.toDouble();
    final presetId = map['presetId'] as String?;
    final resolvedPreset = presetId != null &&
            StudioPreset.builtIn.any((p) => p.id == presetId)
        ? PresetAdjustment(
            presetId: presetId,
            intensity: 0.80,
            shaderIndex: StudioPreset.shaderIndexForId(presetId),
          )
        : current.preset;

    final next = current.copyWith(
      light: current.light.copyWith(
        exposureEv: d('exposureEv')?.clamp(-2.5, 2.5),
        contrast: d('contrast')?.clamp(-100.0, 100.0),
        highlights: d('highlights')?.clamp(-100.0, 100.0),
        shadows: d('shadows')?.clamp(-100.0, 100.0),
      ),
      color: current.color.copyWith(
        temperatureK: d('temperatureK')?.round().clamp(2500, 9500),
        tint: d('tint')?.clamp(-100.0, 100.0),
        saturation: d('saturation')?.clamp(-100.0, 100.0),
        vibrance: d('vibrance')?.clamp(-100.0, 100.0),
      ),
      colorGrading: current.colorGrading.copyWith(
        shadowHue: d('shadowHue')?.clamp(0.0, 360.0),
        shadowSat: d('shadowSat')?.clamp(0.0, 100.0),
        highlightHue: d('highlightHue')?.clamp(0.0, 360.0),
        highlightSat: d('highlightSat')?.clamp(0.0, 100.0),
      ),
      effects: current.effects.copyWith(
        texture: d('texture')?.clamp(-100.0, 100.0),
        clarity: d('clarity')?.clamp(-100.0, 100.0),
        dehaze: d('dehaze')?.clamp(-100.0, 100.0),
        vignette: d('vignette')?.clamp(-100.0, 100.0),
        grain: d('grain')?.clamp(0.0, 100.0),
        glow: d('glow')?.clamp(0.0, 100.0),
      ),
      detail: current.detail.copyWith(
        sharpen: d('sharpen')?.clamp(0.0, 100.0),
      ),
      lensBlur: d('lensBlur') != null
          ? current.lensBlur.copyWith(amount: d('lensBlur')!.clamp(0.0, 100.0))
          : current.lensBlur,
      preset: resolvedPreset,
    );

    return AiTextEditResult(
      config: next,
      summary: (map['summary'] as String?)?.trim().isNotEmpty == true
          ? (map['summary'] as String).trim()
          : defaultSummary,
      usedCloudAi: true,
    );
  }

  /// Fast deterministic offline NLP colorist supporting Indonesian & English prompts.
  static AiTextEditResult applyOfflinePrompt({
    required String prompt,
    required EditConfig current,
  }) {
    final p = prompt.toLowerCase();
    var light = current.light;
    var color = current.color;
    var grading = current.colorGrading;
    var fx = current.effects;
    var detail = current.detail;
    var retouch = current.retouch;
    var blur = current.lensBlur;
    var preset = current.preset;
    final appliedNotes = <String>[];

    bool has(List<String> keys) => keys.any(p.contains);

    if (has(['reset', 'asli', 'normal', 'natural', 'netral'])) {
      return const AiTextEditResult(
        config: EditConfig(
          preset: PresetAdjustment(presetId: 'natural', intensity: 1.0),
        ),
        summary: 'Setelan dikembalikan ke tampilan natural.',
        usedCloudAi: false,
      );
    }

    if (has(['hangat', 'senja', 'sunset', 'warm', 'golden', 'emas', 'sore'])) {
      color = color.copyWith(temperatureK: 6600, vibrance: 18);
      grading = grading.copyWith(highlightHue: 38, highlightSat: 24);
      fx = fx.copyWith(glow: 18);
      preset = const PresetAdjustment(
        presetId: 'golden_hour',
        intensity: 0.72,
        shaderIndex: 8,
      );
      appliedNotes.add('Nada hangat senja');
    }

    if (has(['dingin', 'cool', 'nordic', 'biru', 'sejuk', 'winter', 'es'])) {
      color = color.copyWith(temperatureK: 4300, saturation: -8);
      grading = grading.copyWith(shadowHue: 212, shadowSat: 26);
      preset = const PresetAdjustment(
        presetId: 'nordic',
        intensity: 0.75,
        shaderIndex: 3,
      );
      appliedNotes.add('Nuansa dingin Nordic');
    }

    if (has(['dramatis', 'moody', 'gelap', 'dark', 'tegas', 'cinematic', 'sinematik'])) {
      light = light.copyWith(exposureEv: -0.20, contrast: 26, highlights: -22);
      fx = fx.copyWith(clarity: 24, dehaze: 18, vignette: -34);
      appliedNotes.add('Kontras dramatis & vignette');
    }

    if (has(['teal', 'oranye', 'orange', 'blockbuster', 'film'])) {
      grading = grading.copyWith(
        shadowHue: 192,
        shadowSat: 34,
        highlightHue: 34,
        highlightSat: 28,
      );
      preset = const PresetAdjustment(
        presetId: 'teal_orange',
        intensity: 0.78,
        shaderIndex: 11,
      );
      appliedNotes.add('Color grading Teal & Oranye');
    }

    if (has(['hitam putih', 'monokrom', 'bw', 'b&w', 'noir', 'black and white'])) {
      light = light.copyWith(contrast: 32);
      preset = const PresetAdjustment(
        presetId: 'noir',
        intensity: 1.0,
        shaderIndex: 2,
      );
      appliedNotes.add('Monokrom kontras tinggi');
    }

    if (has(['cerah', 'terang', 'bright', 'pastel', 'estetik', 'aesthetic', 'lembut', 'soft'])) {
      light = light.copyWith(exposureEv: 0.42, shadows: 26, highlights: -10, contrast: -6);
      color = color.copyWith(vibrance: 12);
      fx = fx.copyWith(glow: 20, clarity: -8);
      preset = const PresetAdjustment(
        presetId: 'creamy_studio',
        intensity: 0.70,
        shaderIndex: 10,
      );
      appliedNotes.add('Cerah lembut & pastel');
    }

    if (has(['vintage', 'retro', 'analog', 'grain', 'jadul', 'kodak', '90s'])) {
      fx = fx.copyWith(grain: 38, vignette: -20);
      preset = const PresetAdjustment(
        presetId: 'kodak_gold',
        intensity: 0.80,
        shaderIndex: 5,
      );
      appliedNotes.add('Tekstur film analog & grain');
    }

    if (has(['tajam', 'jernih', 'sharp', 'clear', 'hd', 'kabut', 'dehaze', 'langit'])) {
      fx = fx.copyWith(texture: 22, clarity: 24, dehaze: 22);
      detail = detail.copyWith(sharpen: 38);
      color = color.withChannel(
        HslColorBand.blue,
        const HslChannelAdjustment(saturation: 24, luminance: -12),
      );
      appliedNotes.add('Penajaman & kejernihan');
    }

    if (has(['bokeh', 'blur', 'buram', 'portrait', 'potret', 'f/1', 'wajah', 'kulit'])) {
      blur = blur.copyWith(amount: 58, bokehBoost: 38);
      retouch = retouch.copyWith(skinSmooth: 0.30, faceBrighten: 0.16);
      appliedNotes.add('Bokeh potret & poles wajah');
    }

    if (has(['bersih', 'noise', 'halus', 'smooth'])) {
      detail = detail.copyWith(noiseReduction: 35, colorNoiseReduction: 40);
      appliedNotes.add('Pengurangan noise');
    }

    if (appliedNotes.isEmpty) {
      // Balanced smart studio polish fallback for unrecognized prompts
      light = light.copyWith(exposureEv: 0.18, contrast: 14, shadows: 16, highlights: -14);
      color = color.copyWith(vibrance: 16);
      fx = fx.copyWith(clarity: 14, texture: 10);
      appliedNotes.add('Koreksi seimbang studio');
    }

    return AiTextEditResult(
      config: current.copyWith(
        light: light,
        color: color,
        colorGrading: grading,
        effects: fx,
        detail: detail,
        retouch: retouch,
        lensBlur: blur,
        preset: preset,
      ),
      summary: 'AI diterapkan: ${appliedNotes.join(' · ')}',
      usedCloudAi: false,
    );
  }
}
