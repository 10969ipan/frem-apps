import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/frem_slider.dart';

class _RemovalStroke {
  const _RemovalStroke({required this.x, required this.y, required this.radius});
  final double x;
  final double y;
  final double radius;
}

/// Interactive Object Removal / Healing Brush studio (`/tools/object-removal`).
///
/// Paint over any unwanted object on the photograph, then tap `Hapus Objek` to
/// run multi-pass harmonic boundary-diffusion inpainting in a background Isolate.
class ObjectRemovalScreen extends ConsumerStatefulWidget {
  const ObjectRemovalScreen({this.initialPhotoId, super.key});

  final String? initialPhotoId;

  @override
  ConsumerState<ObjectRemovalScreen> createState() =>
      _ObjectRemovalScreenState();
}

class _ObjectRemovalScreenState extends ConsumerState<ObjectRemovalScreen> {
  final ImagePicker _picker = ImagePicker();
  String? _workingPath;
  Uint8List? _currentBytes;
  final List<Uint8List> _undoBytes = [];
  final List<_RemovalStroke> _strokes = [];
  double _brushSize = 0.06;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initPhoto());
  }

  Future<void> _initPhoto() async {
    if (widget.initialPhotoId != null) {
      final photo =
          ref.read(photoLibraryProvider).photoById(widget.initialPhotoId!);
      if (photo != null && await File(photo.filePath).exists()) {
        final bytes = await File(photo.filePath).readAsBytes();
        if (mounted) {
          setState(() {
            _workingPath = photo.filePath;
            _currentBytes = bytes;
          });
        }
        return;
      }
    }
    await _pickPhoto();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      setState(() {
        _workingPath = picked.path;
        _currentBytes = bytes;
        _undoBytes.clear();
        _strokes.clear();
      });
    } catch (_) {}
  }

  Future<void> _runInpaint() async {
    final bytes = _currentBytes;
    if (bytes == null || _strokes.isEmpty) return;

    setState(() => _processing = true);
    try {
      final strokeData = _strokes
          .map((s) => [s.x, s.y, s.radius])
          .toList(growable: false);
      final result = await Isolate.run(
        () => _inpaintWorker(_InpaintPayload(bytes: bytes, strokes: strokeData)),
      );
      if (!mounted) return;
      setState(() {
        _undoBytes.add(bytes);
        _currentBytes = result;
        _strokes.clear();
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal memproses penghapusan objek.')),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _saveAndOpenEditor({required bool openEditor}) async {
    final bytes = _currentBytes;
    if (bytes == null) return;
    try {
      final dir = await getTemporaryDirectory();
      final outDir =
          Directory('${dir.path}${Platform.pathSeparator}frem_exports');
      if (!await outDir.exists()) await outDir.create(recursive: true);
      final name =
          'frem_clean_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final outPath = '${outDir.path}${Platform.pathSeparator}$name';
      await File(outPath).writeAsBytes(bytes, flush: true);

      if (!openEditor) {
        var hasAccess = await Gal.hasAccess(toAlbum: true);
        if (!hasAccess) hasAccess = await Gal.requestAccess(toAlbum: true);
        if (hasAccess) {
          await Gal.putImage(outPath, album: 'Frem');
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Foto bersih tersimpan ke Galeri Frem.')),
          );
        }
        return;
      }

      final id = 'clean-${DateTime.now().millisecondsSinceEpoch}';
      final asset = PhotoAsset(
        id: id,
        title: 'Clean Photo',
        fileName: name,
        filePath: outPath,
        updatedAt: DateTime.now(),
        isAsset: false,
        isEdited: true,
      );
      ref.read(photoLibraryProvider.notifier).registerDevicePhoto(asset);
      if (mounted) {
        context.push('/editor/$id');
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hapus Objek'),
        actions: [
          IconButton(
            tooltip: 'Undo',
            icon: const Icon(Symbols.undo_rounded, size: 20),
            onPressed: _undoBytes.isEmpty
                ? null
                : () => setState(() {
                      _currentBytes = _undoBytes.removeLast();
                      _strokes.clear();
                    }),
          ),
          IconButton(
            tooltip: 'Pilih Foto Lain',
            icon: const Icon(Symbols.add_photo_alternate_rounded, size: 20),
            onPressed: _pickPhoto,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Container(
              color: scheme.surfaceContainerLowest,
              padding: const EdgeInsets.all(FremSpacing.pageMargin),
              child: _currentBytes == null
                  ? Center(
                      child: FilledButton.icon(
                        onPressed: _pickPhoto,
                        icon: const Icon(Symbols.photo_rounded),
                        label: const Text('Pilih Foto'),
                      ),
                    )
                  : Center(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final h = constraints.maxHeight;
                          void addStroke(Offset pos) {
                            if (w <= 0 || h <= 0) return;
                            setState(() {
                              _strokes.add(
                                _RemovalStroke(
                                  x: (pos.dx / w).clamp(0.0, 1.0),
                                  y: (pos.dy / h).clamp(0.0, 1.0),
                                  radius: _brushSize,
                                ),
                              );
                            });
                          }

                          return GestureDetector(
                            onPanStart: (d) => addStroke(d.localPosition),
                            onPanUpdate: (d) => addStroke(d.localPosition),
                            onTapDown: (d) => addStroke(d.localPosition),
                            child: ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(FremRadius.lg),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.memory(
                                    _currentBytes!,
                                    fit: BoxFit.contain,
                                    gaplessPlayback: true,
                                  ),
                                  IgnorePointer(
                                    child: CustomPaint(
                                      painter: _StrokeOverlayPainter(
                                        strokes: _strokes,
                                      ),
                                    ),
                                  ),
                                  if (_processing)
                                    Container(
                                      color: Colors.black54,
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(FremSpacing.pageMargin),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(FremRadius.lg),
              ),
              border: Border(top: BorderSide(color: scheme.outlineVariant)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _workingPath == null
                        ? 'Pilih foto lalu usap objek yang ingin dihapus'
                        : 'Usap objek yang ingin dihapus, lalu tekan Hapus Objek',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: FremSpacing.gutterXs),
                  FremSlider(
                    compact: true,
                    label: 'Ukuran Kuas',
                    valueText: '${(_brushSize * 100).round()}%',
                    value: _brushSize,
                    min: 0.02,
                    max: 0.14,
                    onChanged: (v) => setState(() => _brushSize = v),
                  ),
                  const SizedBox(height: FremSpacing.gutterSm),
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: _strokes.isEmpty
                            ? null
                            : () => setState(_strokes.clear),
                        child: const Text('Reset Kuas'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: (_processing || _strokes.isEmpty)
                              ? null
                              : _runInpaint,
                          icon: const Icon(Symbols.auto_fix_high_rounded, size: 16),
                          label: const Text('Hapus Objek'),
                        ),
                      ),
                    ],
                  ),
                  if (_currentBytes != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _processing
                                ? null
                                : () => _saveAndOpenEditor(openEditor: false),
                            icon: const Icon(Symbols.download_rounded, size: 16),
                            label: const Text('Simpan Galeri'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _processing
                                ? null
                                : () => _saveAndOpenEditor(openEditor: true),
                            icon: const Icon(Symbols.tune_rounded, size: 16),
                            label: const Text('Lanjut Edit'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StrokeOverlayPainter extends CustomPainter {
  _StrokeOverlayPainter({required this.strokes});
  final List<_RemovalStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    for (final s in strokes) {
      canvas.drawCircle(
        Offset(s.x * size.width, s.y * size.height),
        s.radius * size.shortestSide,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StrokeOverlayPainter oldDelegate) =>
      oldDelegate.strokes.length != strokes.length;
}

class _InpaintPayload {
  const _InpaintPayload({required this.bytes, required this.strokes});
  final Uint8List bytes;
  final List<List<double>> strokes;
}

/// Multi-pass harmonic diffusion inpainting worker running on a background Isolate.
Uint8List _inpaintWorker(_InpaintPayload payload) {
  final decoded = img.decodeImage(payload.bytes);
  if (decoded == null) return payload.bytes;

  // Keep working copy capped at 1280px for fast entry-level responsiveness
  img.Image working = decoded;
  if (working.width > 1280 || working.height > 1280) {
    working = working.width >= working.height
        ? img.copyResize(working, width: 1280)
        : img.copyResize(working, height: 1280);
  }

  final w = working.width;
  final h = working.height;
  final shortSide = math.min(w, h);
  final mask = Uint8List(w * h);

  var minX = w;
  var maxX = 0;
  var minY = h;
  var maxY = 0;

  for (final s in payload.strokes) {
    final cx = (s[0] * (w - 1)).round();
    final cy = (s[1] * (h - 1)).round();
    final r = math.max(4, (s[2] * shortSide).round());
    final r2 = r * r;
    final x0 = math.max(1, cx - r);
    final x1 = math.min(w - 2, cx + r);
    final y0 = math.max(1, cy - r);
    final y1 = math.min(h - 2, cy + r);
    if (x0 < minX) minX = x0;
    if (x1 > maxX) maxX = x1;
    if (y0 < minY) minY = y0;
    if (y1 > maxY) maxY = y1;

    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final dx = x - cx;
        final dy = y - cy;
        if (dx * dx + dy * dy <= r2) {
          mask[y * w + x] = 1;
        }
      }
    }
  }

  if (minX > maxX || minY > maxY) return payload.bytes;

  // Copy RGB floats in bounding box + 1px border for fast iterative harmonic diffusion
  final bw = maxX - minX + 3;
  final bh = maxY - minY + 3;
  final rBuf = Float32List(bw * bh);
  final gBuf = Float32List(bw * bh);
  final bBuf = Float32List(bw * bh);
  final bMask = Uint8List(bw * bh);

  for (var by = 0; by < bh; by++) {
    final iy = (minY - 1 + by).clamp(0, h - 1);
    for (var bx = 0; bx < bw; bx++) {
      final ix = (minX - 1 + bx).clamp(0, w - 1);
      final p = working.getPixel(ix, iy);
      final bi = by * bw + bx;
      rBuf[bi] = p.r.toDouble();
      gBuf[bi] = p.g.toDouble();
      bBuf[bi] = p.b.toDouble();
      bMask[bi] = mask[iy * w + ix];
    }
  }

  // Initialize masked pixels via onion-peel outward fill from known boundary
  final filled = Uint8List(bw * bh);
  for (var i = 0; i < bMask.length; i++) {
    filled[i] = bMask[i] == 0 ? 1 : 0;
  }

  for (var pass = 0; pass < 90; pass++) {
    var remaining = 0;
    final nextFilled = Uint8List.fromList(filled);
    for (var by = 1; by < bh - 1; by++) {
      for (var bx = 1; bx < bw - 1; bx++) {
        final i = by * bw + bx;
        if (filled[i] != 0) continue;
        double sr = 0, sg = 0, sb = 0;
        var cnt = 0;
        for (final off in [-1, 1, -bw, bw, -bw - 1, -bw + 1, bw - 1, bw + 1]) {
          if (filled[i + off] != 0) {
            sr += rBuf[i + off];
            sg += gBuf[i + off];
            sb += bBuf[i + off];
            cnt++;
          }
        }
        if (cnt > 0) {
          rBuf[i] = sr / cnt;
          gBuf[i] = sg / cnt;
          bBuf[i] = sb / cnt;
          nextFilled[i] = 1;
        } else {
          remaining++;
        }
      }
    }
    filled.setAll(0, nextFilled);
    if (remaining == 0) break;
  }

  // 45 iterations of Gauss-Seidel harmonic smoothing for seamless texture blend
  for (var iter = 0; iter < 45; iter++) {
    for (var by = 1; by < bh - 1; by++) {
      for (var bx = 1; bx < bw - 1; bx++) {
        final i = by * bw + bx;
        if (bMask[i] == 0) continue;
        rBuf[i] = 0.25 * (rBuf[i - 1] + rBuf[i + 1] + rBuf[i - bw] + rBuf[i + bw]);
        gBuf[i] = 0.25 * (gBuf[i - 1] + gBuf[i + 1] + gBuf[i - bw] + gBuf[i + bw]);
        bBuf[i] = 0.25 * (bBuf[i - 1] + bBuf[i + 1] + bBuf[i - bw] + bBuf[i + bw]);
      }
    }
  }

  // Collect nearby unmasked boundary texture residuals so filled areas keep real surface grain
  final texDr = <double>[];
  final texDg = <double>[];
  final texDb = <double>[];
  for (var by = 2; by < bh - 2; by++) {
    for (var bx = 2; bx < bw - 2; bx++) {
      final i = by * bw + bx;
      if (bMask[i] != 0) continue;
      if (bMask[i - 1] == 0 && bMask[i + 1] == 0 && bMask[i - bw] == 0 && bMask[i + bw] == 0) {
        final avgR = 0.25 * (rBuf[i - 1] + rBuf[i + 1] + rBuf[i - bw] + rBuf[i + bw]);
        final avgG = 0.25 * (gBuf[i - 1] + gBuf[i + 1] + gBuf[i - bw] + gBuf[i + bw]);
        final avgB = 0.25 * (bBuf[i - 1] + bBuf[i + 1] + bBuf[i - bw] + bBuf[i + bw]);
        texDr.add((rBuf[i] - avgR).clamp(-18.0, 18.0));
        texDg.add((gBuf[i] - avgG).clamp(-18.0, 18.0));
        texDb.add((bBuf[i] - avgB).clamp(-18.0, 18.0));
      }
    }
  }

  // Write back texture-synthesized inpainted region
  final texCount = texDr.length;
  for (var by = 1; by < bh - 1; by++) {
    final iy = minY - 1 + by;
    for (var bx = 1; bx < bw - 1; bx++) {
      final bi = by * bw + bx;
      if (bMask[bi] == 0) continue;
      final ix = minX - 1 + bx;
      var rr = rBuf[bi];
      var gg = gBuf[bi];
      var bb = bBuf[bi];
      if (texCount > 8) {
        final ti = ((ix * 73856093) ^ (iy * 19349663)).abs() % texCount;
        rr += texDr[ti] * 0.72;
        gg += texDg[ti] * 0.72;
        bb += texDb[ti] * 0.72;
      }
      working.setPixelRgb(
        ix,
        iy,
        rr.round().clamp(0, 255),
        gg.round().clamp(0, 255),
        bb.round().clamp(0, 255),
      );
    }
  }

  return Uint8List.fromList(img.encodeJpg(working, quality: 92));
}
