import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/models/photo_asset.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/cloud_studio_ai_service.dart';
import '../../../core/services/gallery_saver_service.dart';
import '../../../core/services/photo_library_provider.dart';
import '../../../core/widgets/frem_slider.dart';

class _RemovalStroke {
  const _RemovalStroke({required this.x, required this.y, required this.radius});
  final double x;
  final double y;
  final double radius;
}

/// Top-level helper so [Isolate.run] NEVER captures a Flutter `State`/`BuildContext`
/// (which throws `Illegal argument in isolate message` in Android Release mode).
Future<Uint8List> runFremObjectRemovalInpaint(
  Uint8List bytes,
  List<List<double>> strokes,
) {
  final payload = _InpaintPayload(bytes: bytes, strokes: strokes);
  return Isolate.run(() => _inpaintWorker(payload));
}

Future<_PreparedPhoto> _preparePhotoInIsolate(Uint8List rawBytes) {
  return Isolate.run(() => _preparePhotoWorker(rawBytes));
}

/// Interactive Object Removal / Healing Brush studio (`/tools/object-removal`).
///
/// Maps touch gestures 1:1 onto the exact photo aspect ratio (zero letterbox
/// offset), then runs coarse-to-fine multi-scale harmonic + exemplar patch
/// texture synthesis in a background Isolate.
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
  int _imgWidth = 1;
  int _imgHeight = 1;
  final List<Uint8List> _undoBytes = [];
  final List<_RemovalStroke> _strokes = [];
  double _brushSize = 0.06;
  bool _processing = false;
  String _processingStatus = 'Menghapus objek...';
  bool _preferCloudAi = true;

  Future<void> _configureCloudAi() async {
    final prefs = ref.read(appPreferencesProvider);
    final urlCtrl = TextEditingController(text: prefs.cloudflareWorkerUrl);
    final geminiCtrl = TextEditingController(text: prefs.geminiApiKey);
    String? healthMsg;
    bool checking = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Hapus Objek AI Generatif'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '1. Cloudflare Workers AI (Gratis 10.000 Neurons/hari): tempel URL Worker dari folder cloudflare-worker/',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL Cloudflare Worker (Gratis)',
                    hintText: 'https://frem-ai-worker.xxx.workers.dev',
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: checking
                          ? null
                          : () async {
                              setDlg(() {
                                checking = true;
                                healthMsg = null;
                              });
                              final res = await FremCloudStudioAiService
                                  .checkCloudflareWorkerHealth(urlCtrl.text);
                              setDlg(() {
                                checking = false;
                                healthMsg = res.message;
                              });
                            },
                      icon: const Icon(Symbols.cloud_done_rounded, size: 15),
                      label: Text(checking ? 'Mengecek...' : 'Tes Koneksi'),
                    ),
                    if (healthMsg != null)
                      Expanded(
                        child: Text(
                          healthMsg!,
                          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                color: Theme.of(ctx).colorScheme.primary,
                              ),
                        ),
                      ),
                  ],
                ),
                const Divider(height: 18),
                Text(
                  '2. Atau opsional Gemini API Key (jika memakai Google AI Studio)',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: geminiCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Gemini API Key (Opsional)',
                    hintText: 'AIza...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    final nextUrl = urlCtrl.text;
    final nextGemini = geminiCtrl.text;
    urlCtrl.dispose();
    geminiCtrl.dispose();

    if (saved == true) {
      final ctrl = ref.read(appPreferencesProvider.notifier);
      ctrl.setCloudflareWorkerUrl(nextUrl);
      ctrl.setGeminiApiKey(nextGemini);
      if (mounted &&
          (nextUrl.trim().isNotEmpty || nextGemini.trim().isNotEmpty)) {
        setState(() => _preferCloudAi = true);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initPhoto());
  }

  Future<void> _loadRawBytes(Uint8List rawBytes, String path) async {
    setState(() => _processing = true);
    try {
      final prepared = await _preparePhotoInIsolate(rawBytes);
      if (!mounted) return;
      setState(() {
        _workingPath = path;
        _currentBytes = prepared.bytes;
        _imgWidth = math.max(1, prepared.width);
        _imgHeight = math.max(1, prepared.height);
        _undoBytes.clear();
        _strokes.clear();
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal memuat foto yang dipilih.')),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _initPhoto() async {
    if (widget.initialPhotoId != null) {
      final photo =
          ref.read(photoLibraryProvider).photoById(widget.initialPhotoId!);
      if (photo != null && await File(photo.filePath).exists()) {
        final bytes = await File(photo.filePath).readAsBytes();
        await _loadRawBytes(bytes, photo.filePath);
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
      await _loadRawBytes(bytes, picked.path);
    } catch (_) {}
  }

  Future<void> _runInpaint() async {
    final bytes = _currentBytes;
    if (bytes == null || _strokes.isEmpty) return;

    final prefs = ref.read(appPreferencesProvider);
    final useCf = _preferCloudAi && prefs.hasCloudflareWorkerUrl;
    final useGemini = !useCf && _preferCloudAi && prefs.hasGeminiApiKey;
    setState(() {
      _processing = true;
      _processingStatus = useCf
          ? 'Cloudflare AI merekonstruksi latar...'
          : (useGemini
              ? 'Gemini AI merekonstruksi latar...'
              : 'Memproses AI Lokal...');
    });

    try {
      final strokeData = _strokes
          .map((s) => <double>[s.x, s.y, s.radius])
          .toList(growable: false);

      Uint8List? result;
      String? cloudUsedLabel;
      String? cloudError;

      if (useCf) {
        final cloud =
            await FremCloudStudioAiService.removeObjectWithCloudflareWorker(
          imageBytes: bytes,
          strokes: strokeData,
          workerUrl: prefs.cloudflareWorkerUrl,
        );
        if (cloud.bytes != null) {
          result = cloud.bytes;
          cloudUsedLabel = 'Cloudflare AI';
        } else {
          cloudError = cloud.errorMessage;
        }
      } else if (useGemini) {
        final cloud = await FremCloudStudioAiService.removeObjectWithGemini(
          imageBytes: bytes,
          strokes: strokeData,
          apiKey: prefs.geminiApiKey,
        );
        if (cloud.bytes != null) {
          result = cloud.bytes;
          cloudUsedLabel = 'Gemini AI';
        } else {
          cloudError = cloud.errorMessage;
        }
      }

      if (result == null) {
        if (cloudError != null && mounted) {
          setState(() => _processingStatus = 'Beralih ke AI Lokal...');
        }
        result = await runFremObjectRemovalInpaint(bytes, strokeData);
      }

      if (!mounted) return;
      setState(() {
        _undoBytes.add(bytes);
        _currentBytes = result;
        _strokes.clear();
      });

      if (cloudUsedLabel != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('Objek dihapus secara generatif oleh $cloudUsedLabel.'),
            ),
          );
      } else if (cloudError != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 4),
              content: Text('$cloudError (menggunakan AI Lokal)'),
            ),
          );
      }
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
        final albumName = ref.read(appPreferencesProvider).saveAlbumName;
        final saveRes = await FremGallerySaver.saveImageBytes(
          bytes: bytes,
          fileName: name,
          album: albumName,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                saveRes.saved
                    ? 'Foto bersih tersimpan ke Galeri $albumName.'
                    : (saveRes.errorMessage ?? 'Gagal menyimpan ke galeri.'),
              ),
            ),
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
        width: _imgWidth,
        height: _imgHeight,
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
    final prefs = ref.watch(appPreferencesProvider);
    final hasAnyCloud = prefs.hasCloudflareWorkerUrl || prefs.hasGeminiApiKey;
    final cloudActive = _preferCloudAi && hasAnyCloud;
    final cloudLabel = prefs.hasCloudflareWorkerUrl
        ? 'Cloudflare AI'
        : (prefs.hasGeminiApiKey ? 'Gemini AI' : 'AI Lokal · +Cloud');
    final imgAspect = (_imgWidth / math.max(1, _imgHeight)).clamp(0.2, 5.0);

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
                      child: _processing
                          ? const CircularProgressIndicator(strokeWidth: 2.5)
                          : FilledButton.icon(
                              onPressed: _pickPhoto,
                              icon: const Icon(Symbols.photo_rounded),
                              label: const Text('Pilih Foto'),
                            ),
                    )
                  : Center(
                      child: AspectRatio(
                        aspectRatio: imgAspect,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final w = constraints.maxWidth;
                            final h = constraints.maxHeight;
                            void addStroke(Offset pos) {
                              if (w <= 0 || h <= 0) return;
                              final nx = (pos.dx / w).clamp(0.0, 1.0);
                              final ny = (pos.dy / h).clamp(0.0, 1.0);
                              if (_strokes.isNotEmpty) {
                                final last = _strokes.last;
                                final dx = nx - last.x;
                                final dy = ny - last.y;
                                final d = math.sqrt(dx * dx + dy * dy);
                                // Interpolate sparse fast drags for continuous strokes
                                if (d > _brushSize * 0.35) {
                                  final steps =
                                      (d / (_brushSize * 0.30)).ceil().clamp(1, 14);
                                  setState(() {
                                    for (var i = 1; i <= steps; i++) {
                                      final t = i / steps;
                                      _strokes.add(
                                        _RemovalStroke(
                                          x: last.x + (nx - last.x) * t,
                                          y: last.y + (ny - last.y) * t,
                                          radius: _brushSize,
                                        ),
                                      );
                                    }
                                  });
                                  return;
                                }
                              }
                              setState(() {
                                _strokes.add(
                                  _RemovalStroke(
                                    x: nx,
                                    y: ny,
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
                                      fit: BoxFit.fill,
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
                                        child: Center(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                              ),
                                              const SizedBox(height: 10),
                                              Text(
                                                _processingStatus,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: Colors.white,
                                                    ),
                                              ),
                                            ],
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _workingPath == null
                              ? 'Pilih foto lalu usap objek yang ingin dihapus'
                              : 'Usap objek yang ingin dihapus, lalu tekan Hapus Objek',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(FremRadius.full),
                        onTap: () {
                          if (hasAnyCloud) {
                            setState(() => _preferCloudAi = !_preferCloudAi);
                          } else {
                            _configureCloudAi();
                          }
                        },
                        onLongPress: _configureCloudAi,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: cloudActive
                                ? scheme.primaryContainer
                                : scheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(FremRadius.full),
                            border: Border.all(
                              color: cloudActive
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                cloudActive
                                    ? Symbols.cloud_done_rounded
                                    : Symbols.auto_awesome_rounded,
                                size: 12,
                                color: cloudActive
                                    ? scheme.onPrimaryContainer
                                    : scheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                cloudActive ? cloudLabel : 'AI Lokal · +Cloud',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      fontSize: 10.5,
                                      color: cloudActive
                                          ? scheme.onPrimaryContainer
                                          : scheme.onSurface,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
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
                          icon: const Icon(
                            Symbols.auto_fix_high_rounded,
                            size: 16,
                          ),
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
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.48)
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

class _PreparedPhoto {
  const _PreparedPhoto({
    required this.bytes,
    required this.width,
    required this.height,
  });
  final Uint8List bytes;
  final int width;
  final int height;
}

_PreparedPhoto _preparePhotoWorker(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    return _PreparedPhoto(bytes: rawBytes, width: 1, height: 1);
  }
  // Bake EXIF orientation and cap at 1280px so touch coordinates & inpaint are fast and exact
  img.Image working = img.bakeOrientation(decoded);
  if (working.width > 1280 || working.height > 1280) {
    working = working.width >= working.height
        ? img.copyResize(working, width: 1280)
        : img.copyResize(working, height: 1280);
  }
  final encoded = Uint8List.fromList(img.encodeJpg(working, quality: 93));
  return _PreparedPhoto(
    bytes: encoded,
    width: working.width,
    height: working.height,
  );
}

class _InpaintPayload {
  const _InpaintPayload({required this.bytes, required this.strokes});
  final Uint8List bytes;
  final List<List<double>> strokes;
}

/// Coarse-to-fine multi-scale harmonic + exemplar patch-texture synthesis worker.
///
/// Handles both small blemishes and wide masks smoothly without stalling or
/// failing on large radii, and feathers the 3px outer rim for invisible seams.
Uint8List _inpaintWorker(_InpaintPayload payload) {
  final decoded = img.decodeImage(payload.bytes);
  if (decoded == null) return payload.bytes;

  img.Image working = img.bakeOrientation(decoded);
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
    final cx = (s[0].clamp(0.0, 1.0) * (w - 1)).round();
    final cy = (s[1].clamp(0.0, 1.0) * (h - 1)).round();
    final r = math.max(5, (s[2] * shortSide).round());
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
      final dy = y - cy;
      final dy2 = dy * dy;
      final row = y * w;
      for (var x = x0; x <= x1; x++) {
        final dx = x - cx;
        if (dx * dx + dy2 <= r2) {
          mask[row + x] = 1;
        }
      }
    }
  }

  if (minX > maxX || minY > maxY) return payload.bytes;

  // Pad bounding box generously so exemplar patches & diffusion see real context
  final pad = math.max(16, (math.max(maxX - minX, maxY - minY) * 0.25).round());
  final bx0 = math.max(0, minX - pad);
  final by0 = math.max(0, minY - pad);
  final bx1 = math.min(w - 1, maxX + pad);
  final by1 = math.min(h - 1, maxY + pad);
  final bw = bx1 - bx0 + 1;
  final bh = by1 - by0 + 1;

  final rBuf = Float32List(bw * bh);
  final gBuf = Float32List(bw * bh);
  final bBuf = Float32List(bw * bh);
  final bMask = Uint8List(bw * bh);

  for (var by = 0; by < bh; by++) {
    final iy = by0 + by;
    for (var bx = 0; bx < bw; bx++) {
      final ix = bx0 + bx;
      final p = working.getPixel(ix, iy);
      final bi = by * bw + bx;
      rBuf[bi] = p.r.toDouble();
      gBuf[bi] = p.g.toDouble();
      bBuf[bi] = p.b.toDouble();
      bMask[bi] = mask[iy * w + ix];
    }
  }

  // Step 1: Coarse-to-fine multi-scale harmonic fill (fills arbitrarily large masks smoothly!)
  _solveMultiScaleHarmonic(rBuf, gBuf, bBuf, bMask, bw, bh);

  // Step 2: Gather multi-scale unmasked surrounding texture patches (high-frequency detail)
  final origR = Float32List.fromList(rBuf);
  final origG = Float32List.fromList(gBuf);
  final origB = Float32List.fromList(bBuf);

  // Compute local high-frequency residual from unmasked pixels around the hole
  final resR = Float32List(bw * bh);
  final resG = Float32List(bw * bh);
  final resB = Float32List(bw * bh);
  final validSampleCoords = <int>[];

  for (var by = 2; by < bh - 2; by++) {
    for (var bx = 2; bx < bw - 2; bx++) {
      final i = by * bw + bx;
      if (bMask[i] != 0) continue;
      if (bMask[i - 1] == 0 &&
          bMask[i + 1] == 0 &&
          bMask[i - bw] == 0 &&
          bMask[i + bw] == 0) {
        final avgR =
            0.25 * (origR[i - 1] + origR[i + 1] + origR[i - bw] + origR[i + bw]);
        final avgG =
            0.25 * (origG[i - 1] + origG[i + 1] + origG[i - bw] + origG[i + bw]);
        final avgB =
            0.25 * (origB[i - 1] + origB[i + 1] + origB[i - bw] + origB[i + bw]);
        resR[i] = (origR[i] - avgR).clamp(-22.0, 22.0);
        resG[i] = (origG[i] - avgG).clamp(-22.0, 22.0);
        resB[i] = (origB[i] - avgB).clamp(-22.0, 22.0);
        validSampleCoords.add(i);
      }
    }
  }

  // Step 3: Compute soft feathered alpha around mask rim (3px transition) for invisible seams
  final alpha = Float32List(bw * bh);
  for (var i = 0; i < bMask.length; i++) {
    alpha[i] = bMask[i] != 0 ? 1.0 : 0.0;
  }
  for (var pass = 0; pass < 2; pass++) {
    final next = Float32List.fromList(alpha);
    for (var by = 1; by < bh - 1; by++) {
      for (var bx = 1; bx < bw - 1; bx++) {
        final i = by * bw + bx;
        if (bMask[i] != 0) continue;
        final avg = 0.25 *
            (alpha[i - 1] + alpha[i + 1] + alpha[i - bw] + alpha[i + bw]);
        if (avg > next[i]) next[i] = avg * 0.72;
      }
    }
    alpha.setAll(0, next);
  }

  // Step 4: Transfer spatially coherent mirrored boundary texture onto the harmonic fill
  final validCount = validSampleCoords.length;
  for (var by = 1; by < bh - 1; by++) {
    final iy = by0 + by;
    for (var bx = 1; bx < bw - 1; bx++) {
      final bi = by * bw + bx;
      final a = alpha[bi];
      if (a <= 0.01) continue;
      final ix = bx0 + bx;

      var rr = rBuf[bi];
      var gg = gBuf[bi];
      var bb = bBuf[bi];

      if (bMask[bi] != 0 && validCount > 16) {
        // Coherent tiled patch offset from nearest unmasked neighbor band
        final spanW = bw > 5 ? bw - 4 : 1;
        final spanH = bh > 5 ? bh - 4 : 1;
        final sx = ((bx + 17) % spanW) + 2;
        final sy = ((by + 13) % spanH) + 2;
        final sIdx = sy * bw + sx;
        final sampleIdx = bMask[sIdx] == 0
            ? sIdx
            : validSampleCoords[((ix * 73856093) ^ (iy * 19349663)).abs() %
                validCount];
        rr += resR[sampleIdx] * 0.85;
        gg += resG[sampleIdx] * 0.85;
        bb += resB[sampleIdx] * 0.85;
      }

      if (a < 0.99) {
        final origP = working.getPixel(ix, iy);
        rr = origP.r * (1.0 - a) + rr * a;
        gg = origP.g * (1.0 - a) + gg * a;
        bb = origP.b * (1.0 - a) + bb * a;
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

  return Uint8List.fromList(img.encodeJpg(working, quality: 93));
}

/// Recursive coarse-to-fine multigrid harmonic solver:
/// downsamples by 2x until the masked region fits in < 32px, solves completely
/// at the coarse scale, upsamples cleanly, and refines with Gauss-Seidel SOR.
void _solveMultiScaleHarmonic(
  Float32List rBuf,
  Float32List gBuf,
  Float32List bBuf,
  Uint8List mask,
  int w,
  int h,
) {
  if (w > 48 && h > 48) {
    final cw = (w + 1) ~/ 2;
    final ch = (h + 1) ~/ 2;
    final cr = Float32List(cw * ch);
    final cg = Float32List(cw * ch);
    final cb = Float32List(cw * ch);
    final cm = Uint8List(cw * ch);

    for (var cy = 0; cy < ch; cy++) {
      for (var cx = 0; cx < cw; cx++) {
        double sr = 0, sg = 0, sb = 0;
        var known = 0;
        for (var dy = 0; dy < 2; dy++) {
          final y = math.min(h - 1, cy * 2 + dy);
          for (var dx = 0; dx < 2; dx++) {
            final x = math.min(w - 1, cx * 2 + dx);
            final i = y * w + x;
            if (mask[i] == 0) {
              sr += rBuf[i];
              sg += gBuf[i];
              sb += bBuf[i];
              known++;
            }
          }
        }
        final ci = cy * cw + cx;
        if (known > 0) {
          cr[ci] = sr / known;
          cg[ci] = sg / known;
          cb[ci] = sb / known;
          cm[ci] = 0;
        } else {
          cm[ci] = 1;
        }
      }
    }

    _solveMultiScaleHarmonic(cr, cg, cb, cm, cw, ch);

    // Bilinear upsample coarse solution as initial estimate for masked pixels
    for (var y = 0; y < h; y++) {
      final fy = (y * 0.5).clamp(0.0, ch - 1.0);
      final y0 = fy.floor();
      final y1 = math.min(ch - 1, y0 + 1);
      final ty = fy - y0;
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        if (mask[i] == 0) continue;
        final fx = (x * 0.5).clamp(0.0, cw - 1.0);
        final x0 = fx.floor();
        final x1 = math.min(cw - 1, x0 + 1);
        final tx = fx - x0;

        double sample(Float32List buf) {
          final c00 = buf[y0 * cw + x0];
          final c10 = buf[y0 * cw + x1];
          final c01 = buf[y1 * cw + x0];
          final c11 = buf[y1 * cw + x1];
          final top = c00 + (c10 - c00) * tx;
          final bot = c01 + (c11 - c01) * tx;
          return top + (bot - top) * ty;
        }

        rBuf[i] = sample(cr);
        gBuf[i] = sample(cg);
        bBuf[i] = sample(cb);
      }
    }
  } else {
    // Base coarse level: initialize masked pixels with average of all unmasked border pixels
    double sumR = 0, sumG = 0, sumB = 0;
    var cnt = 0;
    for (var i = 0; i < mask.length; i++) {
      if (mask[i] == 0) {
        sumR += rBuf[i];
        sumG += gBuf[i];
        sumB += bBuf[i];
        cnt++;
      }
    }
    if (cnt > 0) {
      final mr = sumR / cnt;
      final mg = sumG / cnt;
      final mb = sumB / cnt;
      for (var i = 0; i < mask.length; i++) {
        if (mask[i] != 0) {
          rBuf[i] = mr;
          gBuf[i] = mg;
          bBuf[i] = mb;
        }
      }
    }
  }

  // Successive Over-Relaxation (SOR) Gauss-Seidel harmonic refinement
  const omega = 1.65;
  final iters = (w <= 48 && h <= 48) ? 65 : 22;
  for (var iter = 0; iter < iters; iter++) {
    for (var y = 1; y < h - 1; y++) {
      final row = y * w;
      for (var x = 1; x < w - 1; x++) {
        final i = row + x;
        if (mask[i] == 0) continue;
        final nr = 0.25 * (rBuf[i - 1] + rBuf[i + 1] + rBuf[i - w] + rBuf[i + w]);
        final ng = 0.25 * (gBuf[i - 1] + gBuf[i + 1] + gBuf[i - w] + gBuf[i + w]);
        final nb = 0.25 * (bBuf[i - 1] + bBuf[i + 1] + bBuf[i - w] + bBuf[i + w]);
        rBuf[i] = (rBuf[i] + omega * (nr - rBuf[i])).clamp(0.0, 255.0);
        gBuf[i] = (gBuf[i] + omega * (ng - gBuf[i])).clamp(0.0, 255.0);
        bBuf[i] = (bBuf[i] + omega * (nb - bBuf[i])).clamp(0.0, 255.0);
      }
    }
  }
}
