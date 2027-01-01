import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/engine/frem_engine_bridge.dart';
import '../../../core/engine/gpu_shader_renderer.dart';
import '../../../core/models/edit_config.dart';

class LiveHistogramOverlay extends StatefulWidget {
  const LiveHistogramOverlay({
    this.topInset = 0,
    this.edge = 192,
    this.delayMs = 120,
    required this.image,
    required this.mask,
    required this.config,
    required this.applyCrop,
    required this.zoom,
    required this.histogram,
    super.key,
  });
  final double topInset;
  final int edge, delayMs;
  final ui.Image image;
  final ui.Image? mask;
  final EditConfig config;
  final bool applyCrop;
  final TransformationController zoom;
  final HistogramData histogram;

  @override
  State<LiveHistogramOverlay> createState() => _LiveHistogramOverlayState();
}

class _LiveHistogramOverlayState extends State<LiveHistogramOverlay> {
  Timer? _timer;
  HistogramData? _sample;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(LiveHistogramOverlay old) {
    super.didUpdateWidget(old);
    if (old.edge != widget.edge ||
        old.delayMs != widget.delayMs ||
        old.config != widget.config ||
        old.image != widget.image ||
        old.mask != widget.mask ||
        old.applyCrop != widget.applyCrop) {
      _schedule();
    }
  }

  void _schedule() {
    _sample = null;
    _timer?.cancel();
    final version = ++_version;
    // Use the CPU estimate during a drag, then sample the actual shader output.
    _timer = Timer(Duration(milliseconds: widget.delayMs), () async {
      if (!mounted) return;
      final image = widget.image.clone();
      final mask = widget.mask?.clone();
      try {
        final bytes = await FremGpuPhotoView.renderOffscreenThumbnail(
          image: image,
          subjectMaskImage: mask,
          config: widget.config,
          applyCrop: widget.applyCrop,
          histogramSample: true,
          maxEdge: widget.edge,
        );
        if (!mounted || version != _version || bytes == null) return;
        final bins = List.generate(4, (_) => List<int>.filled(256, 0));
        for (var i = 0; i < bytes.length; i += 4) {
          if (bytes[i + 3] == 0) continue;
          final r = bytes[i], g = bytes[i + 1], b = bytes[i + 2];
          bins[0][r]++;
          bins[1][g]++;
          bins[2][b]++;
          bins[3][(0.2126 * r + 0.7152 * g + 0.0722 * b).round()]++;
        }
        setState(
          () => _sample = HistogramData(
            red: bins[0],
            green: bins[1],
            blue: bins[2],
            luma: bins[3],
          ),
        );
      } catch (_) {
        // Keep the proxy histogram when GPU readback is unavailable.
      } finally {
        mask?.dispose();
        image.dispose();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = _sample ?? widget.histogram;
    final aspect = FremGpuPhotoView.previewAspect(
      widget.image,
      widget.config.crop,
      widget.applyCrop,
    );
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (_, constraints) {
          final size = constraints.biggest;
          final fit = applyBoxFit(
            BoxFit.contain,
            Size(aspect, 1),
            size,
          ).destination;
          final bounds = Offset.zero & size;
          final photo = Alignment.center.inscribe(fit, bounds);
          return AnimatedBuilder(
            animation: widget.zoom,
            builder: (_, child) {
              final visible =
                  MatrixUtils.transformRect(widget.zoom.value, photo).intersect(
                    Rect.fromLTRB(0, widget.topInset, size.width, size.height),
                  );
              if (visible.width < 48 || visible.height < 32) {
                return const SizedBox.shrink();
              }
              final width = math.min(
                280.0,
                math.min(visible.width * .8, visible.height * 1.1),
              );
              return Stack(
                children: [
                  Positioned(
                    top: visible.top + 7,
                    left: visible.left + 7,
                    width: width,
                    height: width * .31,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        key: const ValueKey('photo-histogram'),
                        painter: _HistogramPainter(data),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _HistogramPainter extends CustomPainter {
  const _HistogramPainter(this.data);
  final HistogramData data;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final panel = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(4),
    );
    canvas.drawRRect(panel, Paint()..color = const Color(0x97000000));
    canvas.save();
    canvas.clipRRect(panel);
    const colors = [Color(0xffff6065), Color(0xff51e18a), Color(0xff579fff)];
    // Smooth sampling noise while keeping a shared vertical scale for RGB.
    final curves = [
      for (final bins in [data.red, data.green, data.blue])
        List<double>.generate(
          256,
          (i) =>
              (bins[math.max(0, i - 1)] +
                  2 * bins[i] +
                  bins[math.min(255, i + 1)]) /
              4,
        ),
    ];
    final peak = curves.expand((c) => c).fold<double>(1, math.max);
    for (var k = 0; k < curves.length; k++) {
      final line = Path();
      for (var i = 0; i < 256; i++) {
        final x = w * i / 255;
        final y = h - 2 - (h - 4) * math.sqrt(curves[k][i] / peak);
        if (i == 0) {
          line.moveTo(x, y);
        } else {
          line.lineTo(x, y);
        }
      }
      canvas.drawPath(
        line,
        Paint()
          ..color = colors[k]
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 1.25,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HistogramPainter old) => data != old.data;
}
