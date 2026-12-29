import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../core/widgets/frem_slider.dart';

enum _CollageLayout { splitVertical, splitHorizontal, threeGrid, fourGrid }

/// Studio Collage Maker (`/tools/collage`) — pick 2–4 device photos,
/// choose layout, adjust border spacing, corner radius & matte background,
/// and export directly to the device gallery.
class CollageScreen extends StatefulWidget {
  const CollageScreen({super.key});

  @override
  State<CollageScreen> createState() => _CollageScreenState();
}

class _CollageScreenState extends State<CollageScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<String> _paths = [];
  _CollageLayout _layout = _CollageLayout.splitVertical;
  double _spacing = 8;
  double _radius = 8;
  int _bgColor = 0xFF0A0A0A;
  bool _exporting = false;

  static const _bgOptions = [
    0xFF0A0A0A,
    0xFFFFFFFF,
    0xFF27272A,
    0xFFF5EFE6,
    0xFF1E3A8A,
  ];

  int get _slotCount => switch (_layout) {
        _CollageLayout.splitVertical || _CollageLayout.splitHorizontal => 2,
        _CollageLayout.threeGrid => 3,
        _CollageLayout.fourGrid => 4,
      };

  Future<void> _pickPhotos() async {
    try {
      final picked = await _picker.pickMultiImage(limit: 4);
      if (picked.isEmpty || !mounted) return;
      setState(() {
        _paths
          ..clear()
          ..addAll(picked.take(4).map((x) => x.path));
        if (_paths.length >= 4) {
          _layout = _CollageLayout.fourGrid;
        } else if (_paths.length == 3) {
          _layout = _CollageLayout.threeGrid;
        }
      });
    } catch (_) {}
  }

  Future<void> _pickSingleSlot(int index) async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      setState(() {
        while (_paths.length <= index) {
          _paths.add('');
        }
        _paths[index] = picked.path;
      });
    } catch (_) {}
  }

  Future<void> _exportCollage() async {
    final validPaths = _paths.where((p) => p.isNotEmpty).toList();
    if (validPaths.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih minimal 1 foto untuk membuat kolase.')),
      );
      return;
    }

    setState(() => _exporting = true);
    try {
      final byteList = <Uint8List>[];
      for (var i = 0; i < _slotCount; i++) {
        final path = i < _paths.length && _paths[i].isNotEmpty
            ? _paths[i]
            : validPaths[i % validPaths.length];
        byteList.add(await File(path).readAsBytes());
      }

      final payload = _CollagePayload(
        images: byteList,
        layoutIndex: _layout.index,
        spacingPx: (_spacing * 3.0).round(),
        bgArgb: _bgColor,
      );
      final jpgBytes = await Isolate.run(() => _renderCollageWorker(payload));

      final dir = await getTemporaryDirectory();
      final outDir =
          Directory('${dir.path}${Platform.pathSeparator}frem_exports');
      if (!await outDir.exists()) await outDir.create(recursive: true);
      final outPath =
          '${outDir.path}${Platform.pathSeparator}frem_collage_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(outPath).writeAsBytes(jpgBytes, flush: true);

      var hasAccess = await Gal.hasAccess(toAlbum: true);
      if (!hasAccess) hasAccess = await Gal.requestAccess(toAlbum: true);
      if (hasAccess) {
        await Gal.putImage(outPath, album: 'Frem');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              hasAccess
                  ? 'Kolase berhasil disimpan ke Galeri (Album Frem).'
                  : 'Kolase selesai dibuat (izin galeri belum aktif).',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal mengekspor kolase.')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kolase Foto'),
        actions: [
          IconButton(
            tooltip: 'Pilih Foto',
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
            onPressed: _pickPhotos,
          ),
          Padding(
            padding: const EdgeInsets.only(right: FremSpacing.gutterSm),
            child: FilledButton(
              onPressed: _exporting ? null : _exportCollage,
              child: _exporting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Simpan'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Container(
              color: scheme.surfaceContainerLowest,
              padding: const EdgeInsets.all(FremSpacing.pageMargin),
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1.0,
                  child: Container(
                    padding: EdgeInsets.all(_spacing),
                    decoration: BoxDecoration(
                      color: Color(_bgColor),
                      borderRadius: BorderRadius.circular(FremRadius.lg),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: _buildCollagePreview(),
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
                      _LayoutChip(
                        label: '2 Vertikal',
                        selected: _layout == _CollageLayout.splitVertical,
                        onTap: () => setState(
                            () => _layout = _CollageLayout.splitVertical),
                      ),
                      const SizedBox(width: 6),
                      _LayoutChip(
                        label: '2 Horiz',
                        selected: _layout == _CollageLayout.splitHorizontal,
                        onTap: () => setState(
                            () => _layout = _CollageLayout.splitHorizontal),
                      ),
                      const SizedBox(width: 6),
                      _LayoutChip(
                        label: '3 Grid',
                        selected: _layout == _CollageLayout.threeGrid,
                        onTap: () =>
                            setState(() => _layout = _CollageLayout.threeGrid),
                      ),
                      const SizedBox(width: 6),
                      _LayoutChip(
                        label: '2×2',
                        selected: _layout == _CollageLayout.fourGrid,
                        onTap: () =>
                            setState(() => _layout = _CollageLayout.fourGrid),
                      ),
                    ],
                  ),
                  const SizedBox(height: FremSpacing.gutterSm),
                  Row(
                    children: [
                      Expanded(
                        child: FremSlider(
                          compact: true,
                          label: 'Jarak',
                          valueText: '${_spacing.round()} px',
                          value: _spacing,
                          min: 0,
                          max: 24,
                          onChanged: (v) => setState(() => _spacing = v),
                        ),
                      ),
                      const SizedBox(width: FremSpacing.gutterSm),
                      Expanded(
                        child: FremSlider(
                          compact: true,
                          label: 'Sudut',
                          valueText: '${_radius.round()} px',
                          value: _radius,
                          min: 0,
                          max: 24,
                          onChanged: (v) => setState(() => _radius = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: FremSpacing.gutterXs),
                  Row(
                    children: [
                      Text(
                        'Warna Bingkai',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const Spacer(),
                      for (final c in _bgOptions) ...[
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => setState(() => _bgColor = c),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: Color(c),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _bgColor == c
                                    ? scheme.primary
                                    : scheme.outlineVariant,
                                width: _bgColor == c ? 2.2 : 1,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCollagePreview() {
    switch (_layout) {
      case _CollageLayout.splitVertical:
        return Row(
          children: [
            Expanded(child: _slotWidget(0)),
            SizedBox(width: _spacing),
            Expanded(child: _slotWidget(1)),
          ],
        );
      case _CollageLayout.splitHorizontal:
        return Column(
          children: [
            Expanded(child: _slotWidget(0)),
            SizedBox(height: _spacing),
            Expanded(child: _slotWidget(1)),
          ],
        );
      case _CollageLayout.threeGrid:
        return Row(
          children: [
            Expanded(flex: 5, child: _slotWidget(0)),
            SizedBox(width: _spacing),
            Expanded(
              flex: 4,
              child: Column(
                children: [
                  Expanded(child: _slotWidget(1)),
                  SizedBox(height: _spacing),
                  Expanded(child: _slotWidget(2)),
                ],
              ),
            ),
          ],
        );
      case _CollageLayout.fourGrid:
        return Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(child: _slotWidget(0)),
                  SizedBox(width: _spacing),
                  Expanded(child: _slotWidget(1)),
                ],
              ),
            ),
            SizedBox(height: _spacing),
            Expanded(
              child: Row(
                children: [
                  Expanded(child: _slotWidget(2)),
                  SizedBox(width: _spacing),
                  Expanded(child: _slotWidget(3)),
                ],
              ),
            ),
          ],
        );
    }
  }

  Widget _slotWidget(int index) {
    final scheme = Theme.of(context).colorScheme;
    final hasPath = index < _paths.length && _paths[index].isNotEmpty;
    return GestureDetector(
      onTap: () => _pickSingleSlot(index),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_radius),
        child: hasPath
            ? Image.file(
                File(_paths[index]),
                fit: BoxFit.cover,
                cacheWidth: 480,
                width: double.infinity,
                height: double.infinity,
              )
            : Container(
                color: scheme.surfaceContainer,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_rounded,
                      size: 24,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Foto ${index + 1}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _LayoutChip extends StatelessWidget {
  const _LayoutChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(FremRadius.full),
            border: Border.all(
              color: selected ? scheme.primaryContainer : scheme.outlineVariant,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
          ),
        ),
      ),
    );
  }
}

class _CollagePayload {
  const _CollagePayload({
    required this.images,
    required this.layoutIndex,
    required this.spacingPx,
    required this.bgArgb,
  });

  final List<Uint8List> images;
  final int layoutIndex;
  final int spacingPx;
  final int bgArgb;
}

Uint8List _renderCollageWorker(_CollagePayload payload) {
  const outSize = 1600;
  final canvas = img.Image(width: outSize, height: outSize);
  final bgR = (payload.bgArgb >> 16) & 0xFF;
  final bgG = (payload.bgArgb >> 8) & 0xFF;
  final bgB = payload.bgArgb & 0xFF;
  img.fill(canvas, color: img.ColorRgb8(bgR, bgG, bgB));

  final decoded = payload.images
      .map(img.decodeImage)
      .whereType<img.Image>()
      .toList();
  if (decoded.isEmpty) return Uint8List.fromList(img.encodeJpg(canvas, quality: 92));

  final gap = payload.spacingPx.clamp(0, 80);

  void blitSlot(img.Image src, int x, int y, int w, int h) {
    final cropped = img.copyResizeCropSquare(
      src,
      size: w >= h ? w : h,
      interpolation: img.Interpolation.linear,
    );
    final fitted = img.copyResize(
      cropped,
      width: w,
      height: h,
      interpolation: img.Interpolation.linear,
    );
    img.compositeImage(canvas, fitted, dstX: x, dstY: y);
  }

  final inner = outSize - gap * 2;
  switch (payload.layoutIndex) {
    case 0: // splitVertical
      final halfW = (inner - gap) ~/ 2;
      blitSlot(decoded[0], gap, gap, halfW, inner);
      blitSlot(decoded[1 % decoded.length], gap * 2 + halfW, gap, halfW, inner);
    case 1: // splitHorizontal
      final halfH = (inner - gap) ~/ 2;
      blitSlot(decoded[0], gap, gap, inner, halfH);
      blitSlot(decoded[1 % decoded.length], gap, gap * 2 + halfH, inner, halfH);
    case 2: // threeGrid
      final leftW = ((inner - gap) * 0.55).round();
      final rightW = inner - gap - leftW;
      final halfH = (inner - gap) ~/ 2;
      blitSlot(decoded[0], gap, gap, leftW, inner);
      blitSlot(decoded[1 % decoded.length], gap * 2 + leftW, gap, rightW, halfH);
      blitSlot(decoded[2 % decoded.length], gap * 2 + leftW, gap * 2 + halfH, rightW, halfH);
    default: // fourGrid
      final halfW = (inner - gap) ~/ 2;
      final halfH = (inner - gap) ~/ 2;
      blitSlot(decoded[0], gap, gap, halfW, halfH);
      blitSlot(decoded[1 % decoded.length], gap * 2 + halfW, gap, halfW, halfH);
      blitSlot(decoded[2 % decoded.length], gap, gap * 2 + halfH, halfW, halfH);
      blitSlot(decoded[3 % decoded.length], gap * 2 + halfW, gap * 2 + halfH, halfW, halfH);
  }

  return Uint8List.fromList(img.encodeJpg(canvas, quality: 92));
}
