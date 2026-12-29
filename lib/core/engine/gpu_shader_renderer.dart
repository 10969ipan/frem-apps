import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/edit_config.dart';
import 'curve_lut.dart';

/// Cached GPU FragmentProgram loader for `assets/shaders/frem_editor.frag`.
abstract final class FremShaderCache {
  static ui.FragmentProgram? _program;
  static Future<ui.FragmentProgram?>? _loading;

  static Future<ui.FragmentProgram?> load() {
    if (_program != null) return Future.value(_program);
    _loading ??= _loadInternal();
    return _loading!;
  }

  static Future<ui.FragmentProgram?> _loadInternal() async {
    try {
      final p = await ui.FragmentProgram.fromAsset(
        'assets/shaders/frem_editor.frag',
      );
      _program = p;
      return p;
    } catch (_) {
      return null;
    }
  }
}

/// Real-time 60 fps GPU photo viewport powered by `assets/shaders/frem_editor.frag`.
///
/// Falls back cleanly to a lightweight [RawImage] if the shader is still loading
/// or running inside a headless test runtime.
class FremGpuPhotoView extends StatefulWidget {
  const FremGpuPhotoView({
    required this.image,
    required this.config,
    this.borderRadius = 16,
    this.showHorizonGrid = false,
    super.key,
  });

  final ui.Image? image;
  final EditConfig config;
  final double borderRadius;
  final bool showHorizonGrid;

  @override
  State<FremGpuPhotoView> createState() => _FremGpuPhotoViewState();
}

class _FremGpuPhotoViewState extends State<FremGpuPhotoView> {
  ui.FragmentProgram? _program;

  @override
  void initState() {
    super.initState();
    FremShaderCache.load().then((program) {
      if (mounted && program != null) {
        setState(() => _program = program);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    if (image == null) {
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_program != null)
            CustomPaint(
              painter: _FremShaderPainter(
                program: _program!,
                image: image,
                config: widget.config,
              ),
              size: Size.infinite,
            )
          else
            RawImage(image: image, fit: BoxFit.cover),
          if (widget.showHorizonGrid)
            IgnorePointer(
              child: CustomPaint(
                painter: _HorizonGridPainter(
                  color: Colors.white.withValues(alpha: 0.35),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FremShaderPainter extends CustomPainter {
  _FremShaderPainter({
    required this.program,
    required this.image,
    required this.config,
  });

  final ui.FragmentProgram program;
  final ui.Image image;
  final EditConfig config;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final shader = program.fragmentShader();

    var idx = 0;
    void setFloat(double value) => shader.setFloat(idx++, value);

    // u_size
    setFloat(size.width);
    setFloat(size.height);
    // u_imageSize
    setFloat(image.width.toDouble());
    setFloat(image.height.toDouble());

    // u_light
    setFloat(config.light.exposureEv);
    setFloat(config.light.contrast / 100.0);
    setFloat(config.light.highlights / 100.0);
    setFloat(config.light.shadows / 100.0);

    // u_color
    setFloat(((config.color.temperatureK - 5400) / 3600.0).clamp(-1.0, 1.0));
    setFloat(config.color.tint / 100.0);
    setFloat(config.color.saturation / 100.0);
    setFloat(config.color.vibrance / 100.0);

    // u_lens
    setFloat(config.lens.horizonDegrees * math.pi / 180.0);
    setFloat(config.lens.lensDistortionEnabled ? 1.0 : 0.0);
    setFloat(config.lens.chromaticAberrationFix ? 1.0 : 0.0);
    setFloat(config.showOriginal ? 1.0 : 0.0);

    // u_preset
    setFloat(StudioPreset.shaderIndexForId(config.preset.presetId).toDouble());
    setFloat(config.preset.intensity.clamp(0.0, 1.0));
    setFloat(config.backgroundRemoval.shaderModeIndex.toDouble());
    setFloat(config.backgroundRemoval.edgeSmoothness.clamp(0.0, 1.0));

    // u_mask (Sky AI + Linear Gradient Bottom)
    double skyEv = 0.0;
    double skyOn = 0.0;
    double gradContrast = 0.0;
    double gradOn = 0.0;
    for (final m in config.masks) {
      if (!m.enabled) continue;
      if (m.type == MaskLayerType.skyAi) {
        skyEv = m.localExposureEv;
        skyOn = 1.0;
      } else if (m.type == MaskLayerType.linearGradient) {
        gradContrast = m.localContrast / 100.0;
        gradOn = 1.0;
      }
    }
    setFloat(skyEv);
    setFloat(skyOn);
    setFloat(gradContrast);
    setFloat(gradOn);

    // u_curve0..3 (16 master curve LUT floats)
    final curve16 = ToneCurveLut.sample16(config.light.curvePoints);
    for (final v in curve16) {
      setFloat(v);
    }

    // u_curveR, u_curveG, u_curveB (4 bias floats each)
    for (final v in ToneCurveLut.sampleChannelBias4(config.light.redCurvePoints)) {
      setFloat(v);
    }
    for (final v in ToneCurveLut.sampleChannelBias4(config.light.greenCurvePoints)) {
      setFloat(v);
    }
    for (final v in ToneCurveLut.sampleChannelBias4(config.light.blueCurvePoints)) {
      setFloat(v);
    }

    // 8 HSL bands (vec4 each)
    for (final band in HslColorBand.values) {
      final ch = config.color.channelFor(band);
      setFloat(ch.hue / 100.0);
      setFloat(ch.saturation / 100.0);
      setFloat(ch.luminance / 100.0);
      setFloat(0.0);
    }

    shader.setImageSampler(0, image);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _FremShaderPainter oldDelegate) {
    return oldDelegate.image != image || oldDelegate.config != config;
  }
}

class _HorizonGridPainter extends CustomPainter {
  _HorizonGridPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 2; i++) {
      final x = size.width * i / 3;
      final y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    // Center horizon guide
    final centerPaint = Paint()
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.7)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(size.width * 0.2, size.height * 0.5),
      Offset(size.width * 0.8, size.height * 0.5),
      centerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HorizonGridPainter oldDelegate) => false;
}
