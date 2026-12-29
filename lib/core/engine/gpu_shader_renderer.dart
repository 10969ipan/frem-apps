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
/// Renders the entire photograph at its natural aspect ratio (never cropped),
/// supports an optional computed subject alpha mask texture ([subjectMaskImage])
/// for Background Removal + manual `Pulihkan Area` brush strokes, and falls back
/// safely to [RawImage] in headless tests.
class FremGpuPhotoView extends StatefulWidget {
  const FremGpuPhotoView({
    required this.image,
    required this.config,
    this.subjectMaskImage,
    this.borderRadius = 16,
    this.showHorizonGrid = false,
    this.brushActive = false,
    this.brushSizeNormalized = 0.06,
    this.onBrushStroke,
    super.key,
  });

  final ui.Image? image;
  final EditConfig config;
  final ui.Image? subjectMaskImage;
  final double borderRadius;
  final bool showHorizonGrid;
  final bool brushActive;
  final double brushSizeNormalized;
  final void Function(Offset normalizedPos)? onBrushStroke;

  @override
  State<FremGpuPhotoView> createState() => _FremGpuPhotoViewState();
}

class _FremGpuPhotoViewState extends State<FremGpuPhotoView> {
  ui.FragmentProgram? _program;
  Offset? _brushCursor;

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

    final aspect = image.width / math.max(1, image.height);

    return Center(
      child: AspectRatio(
        aspectRatio: aspect,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            Widget content = ClipRRect(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_program != null)
                    CustomPaint(
                      painter: _FremShaderPainter(
                        program: _program!,
                        image: image,
                        subjectMaskImage: widget.subjectMaskImage,
                        config: widget.config,
                      ),
                      size: Size.infinite,
                    )
                  else
                    RawImage(image: image, fit: BoxFit.contain),
                  if (widget.showHorizonGrid)
                    IgnorePointer(
                      child: CustomPaint(
                        painter: _HorizonGridPainter(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                  if (widget.brushActive && _brushCursor != null)
                    IgnorePointer(
                      child: CustomPaint(
                        painter: _BrushCursorPainter(
                          center: _brushCursor!,
                          radius: widget.brushSizeNormalized * size.shortestSide,
                        ),
                      ),
                    ),
                ],
              ),
            );

            if (widget.brushActive && widget.onBrushStroke != null) {
              void emit(Offset localPos) {
                if (size.width <= 0 || size.height <= 0) return;
                final nx = (localPos.dx / size.width).clamp(0.0, 1.0);
                final ny = (localPos.dy / size.height).clamp(0.0, 1.0);
                setState(() => _brushCursor = localPos);
                widget.onBrushStroke!(Offset(nx, ny));
              }

              content = GestureDetector(
                onPanStart: (d) => emit(d.localPosition),
                onPanUpdate: (d) => emit(d.localPosition),
                onPanEnd: (_) => setState(() => _brushCursor = null),
                onTapDown: (d) => emit(d.localPosition),
                onTapUp: (_) => setState(() => _brushCursor = null),
                child: content,
              );
            }

            return content;
          },
        ),
      ),
    );
  }
}

class _FremShaderPainter extends CustomPainter {
  _FremShaderPainter({
    required this.program,
    required this.image,
    required this.subjectMaskImage,
    required this.config,
  });

  final ui.FragmentProgram program;
  final ui.Image image;
  final ui.Image? subjectMaskImage;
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
    setFloat(
      config.lens.lensDistortionEnabled
          ? (config.lens.distortionStrength / 100.0).clamp(-0.5, 0.5)
          : 0.0,
    );
    setFloat(config.lens.chromaticAberrationFix ? 0.0055 : 0.0);
    setFloat(config.showOriginal ? 1.0 : 0.0);

    // u_optics
    setFloat((config.lens.vignetteCorrection / 100.0).clamp(-1.0, 1.0));
    setFloat(0.0);
    setFloat(0.0);
    setFloat(0.0);

    // u_preset
    setFloat(config.preset.resolvedShaderIndex.toDouble());
    setFloat(config.preset.intensity.clamp(0.0, 1.0));
    setFloat(config.backgroundRemoval.shaderModeIndex.toDouble());
    setFloat(config.backgroundRemoval.edgeSmoothness.clamp(0.0, 1.0));

    // u_bgColor
    final bgArgb = config.backgroundRemoval.resolvedBgColorValue;
    setFloat(((bgArgb >> 16) & 0xFF) / 255.0);
    setFloat(((bgArgb >> 8) & 0xFF) / 255.0);
    setFloat((bgArgb & 0xFF) / 255.0);
    setFloat(1.0);

    // u_retouch (Poles Wajah)
    setFloat(config.retouch.skinSmooth.clamp(0.0, 1.0));
    setFloat(config.retouch.faceBrighten.clamp(0.0, 1.0));
    setFloat(config.retouch.warmGlow.clamp(0.0, 1.0));
    setFloat(config.retouch.softenShadows.clamp(0.0, 1.0));

    // u_mask (Sky AI + Linear Gradient Bottom) & u_maskExtra (Radial + Subject Mask)
    double skyEv = 0.0;
    double skyOn = 0.0;
    double gradContrast = 0.0;
    double gradOn = 0.0;
    double radialEv = 0.0;
    double radialOn = 0.0;
    for (final m in config.masks) {
      if (!m.enabled) continue;
      if (m.type == MaskLayerType.skyAi) {
        skyEv += m.localExposureEv;
        skyOn = 1.0;
      } else if (m.type == MaskLayerType.linearGradient) {
        gradContrast += m.localContrast / 100.0;
        gradOn = 1.0;
      } else if (m.type == MaskLayerType.radialGradient) {
        radialEv += m.localExposureEv;
        radialOn = 1.0;
      }
    }
    setFloat(skyEv.clamp(-2.5, 2.5));
    setFloat(skyOn);
    setFloat(gradContrast.clamp(-1.0, 1.0));
    setFloat(gradOn);

    // u_maskExtra
    setFloat(radialEv.clamp(-2.5, 2.5));
    setFloat(radialOn);
    setFloat(subjectMaskImage != null ? 1.0 : 0.0);
    setFloat(config.backgroundRemoval.edgeRefineEnabled ? 0.85 : 0.20);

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
    shader.setImageSampler(1, subjectMaskImage ?? image);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _FremShaderPainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.subjectMaskImage != subjectMaskImage ||
        oldDelegate.config != config;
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
    final centerPaint = Paint()
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.75)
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

class _BrushCursorPainter extends CustomPainter {
  _BrushCursorPainter({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF60A5FA).withValues(alpha: 0.22)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF60A5FA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _BrushCursorPainter oldDelegate) =>
      oldDelegate.center != center || oldDelegate.radius != radius;
}
