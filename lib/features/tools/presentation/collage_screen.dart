import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app/theme/frem_tokens.dart';
import '../../../app/theme/frem_typography.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/services/app_preferences_provider.dart';
import '../../../core/services/device_gallery_provider.dart';
import '../../../core/services/gallery_saver_service.dart';
import '../../../core/services/share_service.dart';
import '../../../core/widgets/device_asset_thumb.dart';
import '../../../core/widgets/frem_slider.dart';

enum _CollageLayout { splitVertical, splitHorizontal, threeGrid, fourGrid }

enum _CollageRatio {
  square('1:1', 1.0, 1600, 1600),
  portrait45('4:5', 4 / 5, 1440, 1800),
  portrait34('3:4', 3 / 4, 1440, 1920),
  landscape169('16:9', 16 / 9, 1920, 1080);

  const _CollageRatio(this.label, this.aspect, this.outW, this.outH);
  final String label;
  final double aspect;
  final int outW;
  final int outH;
}

/// Studio Collage Maker (`/tools/collage`) — reliable 2–4 slot grid with full-size
/// proportional cells, in-app Album photo picker per slot (plus system picker),
/// aspect ratio choices, and distortion-free center-crop cover export.
class CollageScreen extends ConsumerStatefulWidget {
  const CollageScreen({this.initialPaths, super.key});

  final List<String>? initialPaths;

  @override
  ConsumerState<CollageScreen> createState() => _CollageScreenState();
}

class _CollageScreenState extends ConsumerState<CollageScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<String?> _slots = List<String?>.filled(4, null);
  _CollageLayout _layout = _CollageLayout.splitVertical;
  _CollageRatio _ratio = _CollageRatio.square;
  double _spacing = 8;
  double _radius = 8;
  int _bgColor = 0xFF0A0A0A;
  bool _exporting = false;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPaths;
    if (initial != null && initial.isNotEmpty) {
      for (var i = 0; i < 4 && i < initial.length; i++) {
        _slots[i] = initial[i];
      }
      if (initial.length >= 4) {
        _layout = _CollageLayout.fourGrid;
      } else if (initial.length == 3) {
        _layout = _CollageLayout.threeGrid;
      } else {
        _layout = _CollageLayout.splitVertical;
      }
    }
  }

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

  Future<void> _pickMultiFromSystem() async {
    if (_picking) return;
    _picking = true;
    try {
      final picked = await _picker.pickMultiImage(limit: 4);
      if (picked.isEmpty || !mounted) return;
      setState(() {
        for (var i = 0; i < 4; i++) {
          _slots[i] = i < picked.length ? picked[i].path : _slots[i];
        }
        if (picked.length >= 4) {
          _layout = _CollageLayout.fourGrid;
        } else if (picked.length == 3) {
          _layout = _CollageLayout.threeGrid;
        }
      });
    } catch (_) {
    } finally {
      _picking = false;
    }
  }

  Future<void> _pickSystemSingleSlot(int index) async {
    if (_picking) return;
    _picking = true;
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      setState(() => _slots[index] = picked.path);
    } catch (_) {
    } finally {
      _picking = false;
    }
  }

  /// Opens a fast in-app Album Gallery picker sheet for [slotIndex] so adding
  /// photos into Slot 1, 2, 3, or 4 always works smoothly on any Android/iOS phone.
  Future<void> _openSlotPicker(int slotIndex) async {
    final gallery = ref.read(deviceGalleryProvider);
    if (gallery.status != GalleryAccessStatus.authorized ||
        gallery.assets.isEmpty) {
      await _pickSystemSingleSlot(slotIndex);
      return;
    }

    final selectedPath = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(FremRadius.lg)),
      ),
      builder: (ctx) => _SlotGalleryPickerSheet(
        slotNumber: slotIndex + 1,
        onUseSystemPicker: () async {
          Navigator.of(ctx).pop('__system__');
        },
      ),
    );

    if (!mounted || selectedPath == null) return;
    if (selectedPath == '__system__') {
      await _pickSystemSingleSlot(slotIndex);
    } else {
      setState(() => _slots[slotIndex] = selectedPath);
    }
  }

  /// Renders the collage using Flutter's native GPU Canvas + ImageDecoder so
  /// HEIC, JPEG, PNG, WebP, EXIF rotation, and rounded corners ALWAYS succeed cleanly.
  Future<Uint8List?> _renderCollagePngBytes() async {
    final validPaths = <String>[];
    for (var i = 0; i < _slotCount; i++) {
      final p = _slots[i];
      if (p != null && p.isNotEmpty) validPaths.add(p);
    }
    if (validPaths.isEmpty) return null;

    final decodedImages = <ui.Image>[];
    try {
      for (var i = 0; i < _slotCount; i++) {
        final path = (_slots[i] != null && _slots[i]!.isNotEmpty)
            ? _slots[i]!
            : validPaths[i % validPaths.length];
        final bytes = await File(path).readAsBytes();
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth: 1080,
        );
        final frame = await codec.getNextFrame();
        decodedImages.add(frame.image);
        codec.dispose();
      }

      final outW = _ratio.outW.toDouble();
      final outH = _ratio.outH.toDouble();
      final gap = (_spacing * 3.0).clamp(0.0, 80.0);
      final rad = (_radius * 3.0).clamp(0.0, 80.0);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, outW, outH));

      // Matte background
      canvas.drawRect(
        Rect.fromLTWH(0, 0, outW, outH),
        Paint()..color = Color(_bgColor),
      );

      void drawSlot(ui.Image src, Rect dst) {
        canvas.save();
        if (rad > 0.5) {
          canvas.clipRRect(RRect.fromRectAndRadius(dst, Radius.circular(rad)));
        } else {
          canvas.clipRect(dst);
        }
        final srcW = src.width.toDouble();
        final srcH = src.height.toDouble();
        final srcAspect = srcW / math.max(1.0, srcH);
        final dstAspect = dst.width / math.max(1.0, dst.height);

        Rect srcRect;
        if (srcAspect > dstAspect) {
          final cropW = srcH * dstAspect;
          srcRect = Rect.fromLTWH((srcW - cropW) * 0.5, 0, cropW, srcH);
        } else {
          final cropH = srcW / dstAspect;
          srcRect = Rect.fromLTWH(0, (srcH - cropH) * 0.5, srcW, cropH);
        }
        canvas.drawImageRect(
          src,
          srcRect,
          dst,
          Paint()..filterQuality = FilterQuality.high,
        );
        canvas.restore();
      }

      final innerW = outW - gap * 2;
      final innerH = outH - gap * 2;
      switch (_layout) {
        case _CollageLayout.splitVertical:
          final halfW = (innerW - gap) * 0.5;
          drawSlot(decodedImages[0], Rect.fromLTWH(gap, gap, halfW, innerH));
          drawSlot(
            decodedImages[1 % decodedImages.length],
            Rect.fromLTWH(gap * 2 + halfW, gap, halfW, innerH),
          );
        case _CollageLayout.splitHorizontal:
          final halfH = (innerH - gap) * 0.5;
          drawSlot(decodedImages[0], Rect.fromLTWH(gap, gap, innerW, halfH));
          drawSlot(
            decodedImages[1 % decodedImages.length],
            Rect.fromLTWH(gap, gap * 2 + halfH, innerW, halfH),
          );
        case _CollageLayout.threeGrid:
          final halfW = (innerW - gap) * 0.5;
          final halfH = (innerH - gap) * 0.5;
          drawSlot(decodedImages[0], Rect.fromLTWH(gap, gap, halfW, innerH));
          drawSlot(
            decodedImages[1 % decodedImages.length],
            Rect.fromLTWH(gap * 2 + halfW, gap, halfW, halfH),
          );
          drawSlot(
            decodedImages[2 % decodedImages.length],
            Rect.fromLTWH(gap * 2 + halfW, gap * 2 + halfH, halfW, halfH),
          );
        case _CollageLayout.fourGrid:
          final halfW = (innerW - gap) * 0.5;
          final halfH = (innerH - gap) * 0.5;
          drawSlot(decodedImages[0], Rect.fromLTWH(gap, gap, halfW, halfH));
          drawSlot(
            decodedImages[1 % decodedImages.length],
            Rect.fromLTWH(gap * 2 + halfW, gap, halfW, halfH),
          );
          drawSlot(
            decodedImages[2 % decodedImages.length],
            Rect.fromLTWH(gap, gap * 2 + halfH, halfW, halfH),
          );
          drawSlot(
            decodedImages[3 % decodedImages.length],
            Rect.fromLTWH(gap * 2 + halfW, gap * 2 + halfH, halfW, halfH),
          );
      }

      // Optional Studio Watermark (Image/Logo OR Text) at custom X/Y & Scale
      final prefs = ref.read(appPreferencesProvider);
      if (prefs.watermarkEnabled) {
        if (prefs.watermarkType == WatermarkType.image &&
            prefs.hasWatermarkImage) {
          try {
            final wmBytes = await File(prefs.watermarkImagePath!).readAsBytes();
            final wmCodec =
                await ui.instantiateImageCodec(wmBytes, targetWidth: 640);
            final wmFrame = await wmCodec.getNextFrame();
            final wmImg = wmFrame.image;
            wmCodec.dispose();

            final wmW = (outW * prefs.watermarkScale).clamp(32.0, outW * 0.75);
            final wmH = wmW * (wmImg.height / math.max(1, wmImg.width));
            final left =
                (outW * prefs.watermarkX - wmW * 0.5).clamp(0.0, outW - wmW);
            final top =
                (outH * prefs.watermarkY - wmH * 0.5).clamp(0.0, outH - wmH);

            canvas.drawImageRect(
              wmImg,
              Rect.fromLTWH(
                0,
                0,
                wmImg.width.toDouble(),
                wmImg.height.toDouble(),
              ),
              Rect.fromLTWH(left, top, wmW, wmH),
              Paint()
                ..color = Color.fromRGBO(
                  255,
                  255,
                  255,
                  prefs.watermarkOpacity.clamp(0.15, 1.0),
                )
                ..filterQuality = FilterQuality.high,
            );
            wmImg.dispose();
          } catch (_) {}
        } else if (prefs.watermarkText.trim().isNotEmpty) {
          final fontSize = (outW * prefs.watermarkScale * 0.14).clamp(16.0, 96.0);
          final tp = TextPainter(
            text: TextSpan(
              text: prefs.watermarkText.trim(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: prefs.watermarkOpacity),
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                shadows: [
                  Shadow(
                    color: Colors.black
                        .withValues(alpha: prefs.watermarkOpacity * 0.6),
                    blurRadius: 6,
                    offset: const Offset(1.5, 1.5),
                  ),
                ],
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final left = (outW * prefs.watermarkX - tp.width * 0.5)
              .clamp(8.0, math.max(8.0, outW - tp.width - 8.0))
              .toDouble();
          final top = (outH * prefs.watermarkY - tp.height * 0.5)
              .clamp(8.0, math.max(8.0, outH - tp.height - 8.0))
              .toDouble();
          tp.paint(canvas, Offset(left, top));
        }
      }

      final picture = recorder.endRecording();
      final rendered = await picture.toImage(_ratio.outW, _ratio.outH);
      picture.dispose();
      final byteData =
          await rendered.toByteData(format: ui.ImageByteFormat.png);
      rendered.dispose();
      return byteData?.buffer.asUint8List();
    } finally {
      for (final im in decodedImages) {
        im.dispose();
      }
    }
  }

  Future<void> _exportCollage() async {
    setState(() => _exporting = true);
    try {
      final pngBytes = await _renderCollagePngBytes();
      if (pngBytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pilih minimal 1 foto untuk membuat kolase.'),
            ),
          );
        }
        return;
      }

      final prefs = ref.read(appPreferencesProvider);
      final fileName =
          'frem_collage_${DateTime.now().millisecondsSinceEpoch}.png';
      final outcome = await FremGallerySaver.saveImageBytes(
        bytes: pngBytes,
        fileName: fileName,
        album: prefs.saveAlbumName,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              outcome.saved
                  ? 'Kolase (${_ratio.outW}×${_ratio.outH}) tersimpan di ${outcome.albumName ?? 'Galeri'}.'
                  : 'Gagal simpan ke galeri: ${outcome.errorMessage ?? 'Cek izin penyimpanan'}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengekspor kolase: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _shareCollage() async {
    setState(() => _exporting = true);
    try {
      final pngBytes = await _renderCollagePngBytes();
      if (pngBytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pilih minimal 1 foto untuk dibagikan.'),
            ),
          );
        }
        return;
      }
      final dir = await getTemporaryDirectory();
      final outPath =
          '${dir.path}${Platform.pathSeparator}frem_collage_share_${DateTime.now().millisecondsSinceEpoch}.png';
      await File(outPath).writeAsBytes(pngBytes, flush: true);
      await FremShareService.shareImageFile(
        outPath,
        caption: 'Kolase foto dibuat dengan Frem Studio · ${FremShareService.appShareUrl}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membagikan kolase: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.trToolCollage),
        actions: [
          IconButton(
            tooltip: l10n.trChoosePhoto,
            icon: const Icon(Symbols.add_photo_alternate_rounded, size: 20),
            onPressed: _pickMultiFromSystem,
          ),
          IconButton(
            tooltip: l10n.share,
            icon: const Icon(Symbols.share_rounded, size: 19),
            onPressed: _exporting ? null : _shareCollage,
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
                  : Text(l10n.trSave),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Large, centered collage canvas that keeps EVERY slot proportional & spacious
          Expanded(
            child: Container(
              width: double.infinity,
              color: scheme.surfaceContainerLowest,
              padding: const EdgeInsets.all(FremSpacing.pageMargin),
              child: Center(
                child: AspectRatio(
                  aspectRatio: _ratio.aspect,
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

          // Precision Bottom Controls
          Container(
            padding: const EdgeInsets.fromLTRB(
              FremSpacing.pageMargin,
              FremSpacing.gutterSm,
              FremSpacing.pageMargin,
              FremSpacing.pageMargin,
            ),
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
                  // Layout selector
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
                  const SizedBox(height: FremSpacing.gutterXs),

                  // Canvas Aspect Ratio selector
                  Row(
                    children: [
                      Text(
                        'Rasio',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(width: 8),
                      for (final r in _CollageRatio.values) ...[
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: GestureDetector(
                              onTap: () => setState(() => _ratio = r),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 5),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _ratio == r
                                      ? scheme.primaryContainer
                                      : scheme.surfaceContainer,
                                  borderRadius:
                                      BorderRadius.circular(FremRadius.full),
                                  border: Border.all(
                                    color: _ratio == r
                                        ? scheme.primaryContainer
                                        : scheme.outlineVariant,
                                  ),
                                ),
                                child: Text(
                                  r.label,
                                  style: FremTypography.mono(
                                    fontSize: 10,
                                    color: _ratio == r
                                        ? scheme.onPrimaryContainer
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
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
                            width: 24,
                            height: 24,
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _slotWidget(0)),
            SizedBox(width: _spacing),
            Expanded(child: _slotWidget(1)),
          ],
        );
      case _CollageLayout.splitHorizontal:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _slotWidget(0)),
            SizedBox(height: _spacing),
            Expanded(child: _slotWidget(1)),
          ],
        );
      case _CollageLayout.threeGrid:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _slotWidget(0)),
            SizedBox(width: _spacing),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
    final path = _slots[index];
    final hasPath = path != null && path.isNotEmpty;

    return SizedBox.expand(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _openSlotPicker(index),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasPath)
                Image.file(
                  File(path),
                  key: ValueKey('collage_slot_${index}_$path'),
                  fit: BoxFit.cover,
                  cacheWidth: 540,
                  width: double.infinity,
                  height: double.infinity,
                )
              else
                Container(
                  width: double.infinity,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.7),
                    ),
                    borderRadius: BorderRadius.circular(_radius),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Symbols.add_rounded,
                          size: 20,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Foto ${index + 1}',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              if (hasPath)
                Positioned(
                  top: 6,
                  right: 6,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _slots[index] = null),
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Symbols.close_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modern Gallery-style Album & Photo Picker Sheet for Collage slots:
/// uses the exact same `Album ▾` dropdown + 3-column Album Cover Grid as Gallery
/// instead of horizontal folder chips.
class _SlotGalleryPickerSheet extends ConsumerWidget {
  const _SlotGalleryPickerSheet({
    required this.slotNumber,
    required this.onUseSystemPicker,
  });

  final int slotNumber;
  final VoidCallback onUseSystemPicker;

  void _showAlbumGridPicker(
    BuildContext context,
    WidgetRef ref,
    DeviceGalleryState gallery,
  ) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(FremRadius.lg)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.84,
        minChildSize: 0.50,
        maxChildSize: 0.94,
        expand: false,
        builder: (ctx, albumScrollCtrl) => SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Symbols.close_rounded, size: 24),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l10n.trChooseSourceAlbum,
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        onUseSystemPicker();
                      },
                      icon: const Icon(Symbols.photo_library_rounded, size: 15),
                      label: Text(l10n.trSystemGallery),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                child: Text(
                  l10n.trAlbums,
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
              ),
              Expanded(
                child: gallery.albums.isEmpty
                    ? Center(
                        child: Text(
                          'Belum ada album perangkat terdeteksi.',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      )
                    : GridView.builder(
                        controller: albumScrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.72,
                        ),
                        itemCount: gallery.albums.length,
                        itemBuilder: (ctx, i) {
                          final album = gallery.albums[i];
                          final selected =
                              album.id == gallery.selectedAlbum?.id;
                          return GestureDetector(
                            onTap: () {
                              Navigator.of(ctx).pop();
                              ref
                                  .read(deviceGalleryProvider.notifier)
                                  .selectAlbum(album);
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AspectRatio(
                                  aspectRatio: 1.0,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: scheme.surfaceContainerLow,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: selected
                                            ? scheme.primary
                                            : scheme.outlineVariant,
                                        width: selected ? 2.0 : 1.0,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: album.coverAsset != null
                                        ? DeviceAssetThumb(
                                            entity: album.coverAsset!,
                                            thumbSize: 220,
                                            showRawBadge: false,
                                          )
                                        : Center(
                                            child: Icon(
                                              Symbols.photo_library_rounded,
                                              size: 28,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  album.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(ctx)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        color: selected
                                            ? scheme.primary
                                            : scheme.onSurface,
                                      ),
                                ),
                                Text(
                                  '${album.count}',
                                  style: FremTypography.mono(
                                    fontSize: 11,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final gallery = ref.watch(deviceGalleryProvider);
    final activeAlbumLabel = (gallery.selectedAlbum?.entity.isAll ?? true)
        ? l10n.trDevicePhotos
        : gallery.selectedAlbum!.name;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.48,
      maxChildSize: 0.94,
      expand: false,
      builder: (ctx, scrollCtrl) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
            child: Row(
              children: [
                Text(
                  'Slot $slotNumber',
                  style: FremTypography.mono(
                    fontSize: 11.5,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(FremRadius.base),
                    onTap: () => _showAlbumGridPicker(ctx, ref, gallery),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              activeAlbumLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(ctx).textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Symbols.keyboard_arrow_down_rounded,
                            size: 21,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onUseSystemPicker,
                  icon: const Icon(Symbols.photo_library_rounded, size: 15),
                  label: Text(l10n.trSystemGallery),
                ),
              ],
            ),
          ),
          if (gallery.isSwitchingAlbum)
            const LinearProgressIndicator(minHeight: 2),
          const Divider(height: 1),
          const SizedBox(height: 4),
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: (scroll) {
                if (scroll.metrics.pixels >=
                    scroll.metrics.maxScrollExtent - 280) {
                  ref.read(deviceGalleryProvider.notifier).loadMore();
                }
                return false;
              },
              child: GridView.builder(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 3,
                  childAspectRatio: 1.0,
                ),
                itemCount: gallery.assets.length,
                itemBuilder: (ctx, i) {
                  final entity = gallery.assets[i];
                  return GestureDetector(
                    onTap: () async {
                      final file = await entity.originFile ?? await entity.file;
                      if (file != null && ctx.mounted) {
                        Navigator.of(ctx).pop(file.path);
                      }
                    },
                    child: DeviceAssetThumb(
                      entity: entity,
                      thumbSize: 220,
                      showDateLabel: true,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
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
