import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/edit_config.dart';
import '../services/app_preferences_provider.dart';
import 'creative_renderer.dart';
import 'curve_lut.dart';
import 'grading_tint.dart';

/// Cached GPU FragmentProgram loader for `assets/shaders/frem_editor.frag`.
abstract final class FremShaderCache {
  static ui.FragmentProgram? _program;
  static Future<ui.FragmentProgram?>? _loading;

  /// Synchronous access to already-loaded program (avoids microtask delay on pop).
  static ui.FragmentProgram? get cached => _program;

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
/// Supports full WYSIWYG crop, 90° rotation, flip, live tone/color/HSL/retouch/preset,
/// subject alpha mask texture ([subjectMaskImage]), interactive `Pulihkan Area` brush,
/// and an optional pixel-aligned [overlay] (e.g., interactive CropOverlay).
class FremGpuPhotoView extends StatefulWidget {
  const FremGpuPhotoView({
    required this.image,
    required this.config,
    this.subjectMaskImage,
    this.borderRadius = 16,
    this.applyCrop = true,
    this.overlay,
    this.editingLayers = false,
    this.gridMode = EditorGridMode.off,
    this.showHorizonGrid = false,
    this.splitCompareX,
    this.splitCompareXListenable,
    this.brushActive = false,
    this.brushSizeNormalized = 0.06,
    this.onBrushStroke,
    super.key,
  });

  final ui.Image? image;
  final EditConfig config;
  final ui.Image? subjectMaskImage;
  final double borderRadius;

  /// When `true` (default), displays the cropped sub-region at the cropped aspect ratio.
  /// When `false` (during active Crop editing), displays the full rotated+flipped image
  /// so the outer area remains visible under the crop scrim.
  final bool applyCrop;

  /// Optional widget stacked directly over the exact photo canvas bounds (e.g. CropOverlay).
  final Widget? overlay;
  final bool editingLayers;

  /// Composition overlay guide (Rule of Thirds, Golden Ratio, Diagonal).
  final EditorGridMode gridMode;

  final bool showHorizonGrid;

  /// Optional normalized split curtain X (`0.05..0.95`) for real-time Split Before/After.
  final double? splitCompareX;

  /// Optional high-frequency [ValueListenable] driving the Split curtain directly on
  /// the GPU shader canvas via `CustomPainter.repaint` with ZERO widget rebuilds.
  final ValueListenable<double>? splitCompareXListenable;
  final bool brushActive;
  final double brushSizeNormalized;
  final void Function(Offset normalizedPos)? onBrushStroke;

  /// Maps a normalized display-space coordinate `(u, v)` back to source image UV
  /// accounting for current [CropAdjustment] (crop, flip, quarter-turns).
  static Offset displayToSourceUv(
    Offset outUv,
    CropAdjustment crop, {
    bool applyCrop = true,
  }) {
    var x = outUv.dx;
    var y = outUv.dy;
    if (applyCrop) {
      x = crop.left + (crop.right - crop.left) * x;
      y = crop.top + (crop.bottom - crop.top) * y;
    }
    if (crop.flipHorizontal) x = 1.0 - x;
    if (crop.flipVertical) y = 1.0 - y;
    final q = crop.quarterTurns % 4;
    if (q == 1) {
      final nx = y;
      final ny = 1.0 - x;
      x = nx;
      y = ny;
    } else if (q == 2) {
      x = 1.0 - x;
      y = 1.0 - y;
    } else if (q == 3) {
      final nx = 1.0 - y;
      final ny = x;
      x = nx;
      y = ny;
    }
    return Offset(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
  }

  static double previewAspect(ui.Image image, CropAdjustment crop, bool applyCrop) {

    final oddTurn = (crop.quarterTurns % 2) == 1;
    final rotW = oddTurn ? image.height.toDouble() : image.width.toDouble();
    final rotH = oddTurn ? image.width.toDouble() : image.height.toDouble();
    final dispW = applyCrop ? rotW * crop.widthFraction : rotW;
    final dispH = applyCrop ? rotH * crop.heightFraction : rotH;
    return (dispW / math.max(1.0, dispH)).clamp(0.15, 6.0);

  }

  /// Computes the output pixel dimensions after rotation & crop.
  static (int width, int height) croppedDimensions(
    int origW,
    int origH,
    CropAdjustment crop,
  ) {
    final oddTurn = (crop.quarterTurns % 2) == 1;
    final rotW = oddTurn ? origH : origW;
    final rotH = oddTurn ? origW : origH;
    final outW = (rotW * crop.widthFraction).round().clamp(1, rotW);
    final outH = (rotH * crop.heightFraction).round().clamp(1, rotH);
    return (outW, outH);
  }

  /// Renders a pixel-accurate offscreen thumbnail using our live GPU GLSL shader
  /// (including ML Kit background removal, custom BG color, bokeh, crop, rotation,
  /// perspective, 3-way color grading, LUT, and retouch — with zero UI overlays).
  static Future<Uint8List?> renderOffscreenThumbnail({
    required ui.Image image,
    required EditConfig config,
    ui.Image? subjectMaskImage,
    int maxEdge = 384,
    bool histogramSample = false,
    bool applyCrop = true,
  }) async {
    final program = FremShaderCache.cached ?? await FremShaderCache.load();
    if (program == null) return null;

    final (cw, ch) = applyCrop
        ? croppedDimensions(image.width, image.height, config.crop)
        : config.crop.quarterTurns.isOdd ? (image.height, image.width) : (image.width, image.height);
    final longest = math.max(1, math.max(cw, ch));
    final scale = (maxEdge / longest).clamp(0.05, 1.0);
    final outW = math.max(32, (cw * scale).round());
    final outH = math.max(32, (ch * scale).round());

    // Record GPU paint commands SYNCHRONOUSLY before any await so callers can
    // safely dispose preview/mask images right after initiating capture.
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final shader = program.fragmentShader();
    final painter = _FremShaderPainter(
      shader: shader,
      image: image,
      subjectMaskImage: subjectMaskImage,
      config: histogramSample ? config : config.copyWith(showOriginal: false),
      applyCrop: applyCrop,
      splitCompareX: 0.0,
    );
    ui.Picture? picture;
    ui.Image? rendered;
    try {
      painter.paint(canvas, Size(outW.toDouble(), outH.toDouble()));
      if (!histogramSample && config.layers.isNotEmpty) {
        CreativePainter(config.layers).paint(canvas, Size(outW.toDouble(),outH.toDouble()));
      }
      picture = recorder.endRecording();
      rendered = await picture.toImage(outW, outH);
      final data = await rendered.toByteData(format: histogramSample ? ui.ImageByteFormat.rawStraightRgba : ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      rendered?.dispose();
      picture?.dispose();
      shader.dispose();
    }
  }

  @override
  State<FremGpuPhotoView> createState() => _FremGpuPhotoViewState();
}

class _FremGpuPhotoViewState extends State<FremGpuPhotoView> {
  ui.FragmentShader? _shader;
  Offset? _brushCursor;

  @override
  void initState() {
    super.initState();
    FremShaderCache.load().then((program) {
      if (mounted && program != null) {
        setState(() => _shader = program.fragmentShader());
      }
    });
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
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

    final aspect = FremGpuPhotoView.previewAspect(image, widget.config.crop, widget.applyCrop);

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
                  if (_shader != null)
                    CustomPaint(
                      painter: _FremShaderPainter(
                        shader: _shader!,
                        image: image,
                        subjectMaskImage: widget.subjectMaskImage,
                        config: widget.config,
                        applyCrop: widget.applyCrop,
                        splitCompareX: widget.splitCompareX ?? 0.0,
                        splitCompareXListenable: widget.splitCompareXListenable,
                      ),
                      size: Size.infinite,
                    )
                  else
                    RawImage(image: image, fit: BoxFit.contain),
                  if (!widget.editingLayers && widget.applyCrop && !widget.config.showOriginal && widget.config.layers.isNotEmpty)
                    IgnorePointer(child:CustomPaint(painter:CreativePainter(widget.config.layers,split:widget.splitCompareXListenable))),
                  if (widget.showHorizonGrid)
                    IgnorePointer(
                      child: CustomPaint(
                        painter: _HorizonGridPainter(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                    )
                  else if (widget.gridMode != EditorGridMode.off &&
                      widget.overlay == null)
                    IgnorePointer(
                      child: CustomPaint(
                        painter: _CompositionGridPainter(
                          mode: widget.gridMode,
                          color: Colors.white.withValues(alpha: 0.34),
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
                  if (widget.overlay != null) widget.overlay!,
                ],
              ),
            );

            if (widget.brushActive && widget.onBrushStroke != null) {
              void emit(Offset localPos) {
                if (size.width <= 0 || size.height <= 0) return;
                final nx = (localPos.dx / size.width).clamp(0.0, 1.0);
                final ny = (localPos.dy / size.height).clamp(0.0, 1.0);
                final srcUv = FremGpuPhotoView.displayToSourceUv(
                  Offset(nx, ny),
                  widget.config.crop,
                  applyCrop: widget.applyCrop,
                );
                setState(() => _brushCursor = localPos);
                widget.onBrushStroke!(srcUv);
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
    required this.shader,
    required this.image,
    required this.subjectMaskImage,
    required this.config,
    required this.applyCrop,
    required this.splitCompareX,
    this.splitCompareXListenable,
  }) : super(repaint: splitCompareXListenable);

  final ui.FragmentShader shader;
  final ui.Image image;
  final ui.Image? subjectMaskImage;
  final EditConfig config;
  final bool applyCrop;
  final double splitCompareX;
  final ValueListenable<double>? splitCompareXListenable;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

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

    // u_optics (vignetteGain, verticalPerspective, horizontalPerspective, splitCompareX)
    final activeSplitX = splitCompareXListenable?.value ?? splitCompareX;
    setFloat((config.lens.vignetteCorrection / 100.0).clamp(-1.0, 1.0));
    setFloat((config.lens.verticalPerspective / 125.0).clamp(-0.4, 0.4));
    setFloat((config.lens.horizontalPerspective / 125.0).clamp(-0.4, 0.4));
    setFloat(activeSplitX.clamp(0.0, 0.98));

    // u_cropRect (left, top, right, bottom)
    setFloat(config.crop.left.clamp(0.0, 0.95));
    setFloat(config.crop.top.clamp(0.0, 0.95));
    setFloat(config.crop.right.clamp(0.05, 1.0));
    setFloat(config.crop.bottom.clamp(0.05, 1.0));

    // u_cropXform (quarterTurns, flipH, flipV, applyCrop)
    setFloat((config.crop.quarterTurns % 4).toDouble());
    setFloat(config.crop.flipHorizontal ? 1.0 : 0.0);
    setFloat(config.crop.flipVertical ? 1.0 : 0.0);
    setFloat(applyCrop ? 1.0 : 0.0);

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

    // u_effects (Tekstur, Kejernihan, Efek Kabut, Vignette)
    setFloat((config.effects.texture / 100.0).clamp(-1.0, 1.0));
    setFloat((config.effects.clarity / 100.0).clamp(-1.0, 1.0));
    setFloat((config.effects.dehaze / 100.0).clamp(-1.0, 1.0));
    setFloat((config.effects.vignette / 100.0).clamp(-1.0, 1.0));

    // u_effectsExtra (Grain, Sinar/Glow, Portrait Lens Blur amount, Bokeh boost signed)
    setFloat((config.effects.grain / 100.0).clamp(0.0, 1.0));
    setFloat((config.effects.glow / 100.0).clamp(0.0, 1.0));
    setFloat((config.lensBlur.amount / 100.0).clamp(0.0, 1.0));
    final bokehSign = config.lensBlur.invertFocus ? -1.0 : 1.0;
    setFloat(bokehSign * (config.lensBlur.bokehBoost / 100.0).clamp(0.01, 1.0));

    // u_detail (Menajamkan, Noise, Noise Warna, 3-Way Color Grading Balance)
    setFloat((config.detail.sharpen / 100.0).clamp(0.0, 1.0));
    setFloat((config.detail.noiseReduction / 100.0).clamp(0.0, 1.0));
    setFloat((config.detail.colorNoiseReduction / 100.0).clamp(0.0, 1.0));
    setFloat((config.colorGrading.balance / 100.0).clamp(-1.0, 1.0));

    // u_gradeShadow, u_gradeMid, u_gradeHigh
    final cg = config.colorGrading;
    void setTint(double hue, double saturation) {
      final tint = gradingTint(hue, saturation, active: cg.isActive);
      setFloat(tint.rgb.$1);
      setFloat(tint.rgb.$2);
      setFloat(tint.rgb.$3);
      setFloat(tint.saturation);
    }

    setTint(cg.shadowHue, cg.shadowSat);
    setTint(cg.midtoneHue, cg.midtoneSat);
    setTint(cg.highlightHue, cg.highlightSat);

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

    // Use the spare fourth component of the last band for a uniform fast path.
    var hasHsl = false;
    for (final band in HslColorBand.values) {
      final ch = config.color.channelFor(band);
      hasHsl |= ch.hue != 0 || ch.saturation != 0 || ch.luminance != 0;
      setFloat(ch.hue / 100.0);
      setFloat(ch.saturation / 100.0);
      setFloat(ch.luminance / 100.0);
      setFloat(band == HslColorBand.magenta && hasHsl ? 1.0 : 0.0);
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
        oldDelegate.config != config ||
        oldDelegate.applyCrop != applyCrop ||
        oldDelegate.splitCompareX != splitCompareX ||
        oldDelegate.splitCompareXListenable != splitCompareXListenable;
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

class _CompositionGridPainter extends CustomPainter {
  _CompositionGridPainter({required this.mode, required this.color});

  final EditorGridMode mode;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.9;

    switch (mode) {
      case EditorGridMode.off:
        return;
      case EditorGridMode.ruleOfThirds:
        for (var i = 1; i <= 2; i++) {
          final x = size.width * i / 3;
          final y = size.height * i / 3;
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case EditorGridMode.goldenRatio:
        for (final t in [0.382, 0.618]) {
          final x = size.width * t;
          final y = size.height * t;
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case EditorGridMode.diagonal:
        canvas.drawLine(Offset.zero, Offset(size.width, size.height), paint);
        canvas.drawLine(Offset(size.width, 0), Offset(0, size.height), paint);
        canvas.drawLine(
          Offset(size.width * 0.5, 0),
          Offset(size.width * 0.5, size.height),
          paint..color = color.withValues(alpha: 0.2),
        );
        canvas.drawLine(
          Offset(0, size.height * 0.5),
          Offset(size.width, size.height * 0.5),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _CompositionGridPainter oldDelegate) =>
      oldDelegate.mode != mode || oldDelegate.color != color;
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
