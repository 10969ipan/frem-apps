import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/engine/frem_engine_bridge.dart';
import '../../../core/engine/gpu_shader_renderer.dart';
import '../../../core/models/edit_config.dart';

class LiveHistogramOverlay extends StatefulWidget {
  const LiveHistogramOverlay({
    this.edge = 192,
    this.delayMs = 120,
    required this.image,
    required this.mask,
    required this.config,
    required this.applyCrop,
    required this.zoom,
    required this.histogram,
    required this.iso,
    required this.aperture,
    super.key,
  });
  final int edge, delayMs;
  final ui.Image image;
  final ui.Image? mask;
  final EditConfig config;
  final bool applyCrop;
  final TransformationController zoom;
  final HistogramData histogram;
  final int iso;
  final String aperture;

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
              final visible = MatrixUtils.transformRect(
                widget.zoom.value,
                photo,
              ).intersect(bounds);
              if (visible.width < 48 || visible.height < 32) {
                return const SizedBox.shrink();
              }
              final width = math.min(
                172.0,
                math.min(visible.width * 0.52, visible.height * 0.86),
              );
              return Stack(
                children: [
                  Positioned(
                    top: visible.top + 7,
                    right: size.width - visible.right + 7,
                    width: width,
                    height: width * 0.56,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        key: const ValueKey('photo-histogram'),
                        painter: _HistogramPainter(
                          data,
                          'ISO ${widget.iso}   ${widget.aperture}',
                        ),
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
  const _HistogramPainter(this.data, this.camera);
  final HistogramData data;
  final String camera;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height * .62;
    final grid = Paint()
      ..color = Colors.white54
      ..strokeWidth = .6;
    final shadow = Paint()
      ..color = Colors.black54
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (var i = 0; i <= 4; i++) {
      final x = w * i / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, h), grid);
      canvas.drawLine(Offset(0, h * i / 4), Offset(w, h * i / 4), grid);
    }
    final channels = [data.red, data.green, data.blue, data.luma];
    const colors = [
      Color(0xffff6368),
      Color(0xff58ed98),
      Color(0xff66afff),
      Colors.white,
    ];
    final peak = channels.fold(
      1,
      (int m, c) => math.max(m, c.reduce(math.max)),
    );
    for (var k = 0; k < 4; k++) {
      final line = Path();
      for (var i = 0; i < 256; i++) {
        final x = w * i / 255, y = h * (1 - math.sqrt(channels[k][i] / peak));
        if (i == 0) {
          line.moveTo(x, y);
        } else {
          line.lineTo(x, y);
        }
      }
      canvas.drawPath(line, shadow);
      canvas.drawPath(
        line,
        Paint()
          ..color = colors[k]
          ..style = PaintingStyle.stroke
          ..strokeWidth = k == 3 ? 1.2 : .85,
      );
      line
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(
        line,
        Paint()..color = colors[k].withValues(alpha: k == 3 ? 0.07 : 0.16),
      );
    }
    final total = data.luma.fold(0, (a, b) => a + b);
    String pct(int n) =>
        total == 0 ? '0%' : '${(100 * n / total).toStringAsFixed(1)}%';
    void label(String text, double x, double y, double align) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: w * .078,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            shadows: const [
              Shadow(color: Colors.black, blurRadius: 3),
              Shadow(color: Colors.black, blurRadius: 2),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(x - painter.width * align, y));
      painter.dispose();
    }

    label('0 · ${pct(data.luma.first)}', 0, h, 0);
    label('255 · ${pct(data.luma.last)}', w, h, 1);
    label(camera, w / 2, h + w * .103, .5);
  }

  @override
  bool shouldRepaint(_HistogramPainter old) =>
      data != old.data || camera != old.camera;
}
