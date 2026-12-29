import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/l10n/frem_l10n_ext.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frame_sticker_overlay.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Studio Frame & Cute Stickers editor panel (`Frame & Stiker`).
class FrameStickerPanel extends ConsumerStatefulWidget {
  const FrameStickerPanel({
    required this.selectedStickerId,
    required this.onSelectSticker,
    super.key,
  });

  final String? selectedStickerId;
  final ValueChanged<String?> onSelectSticker;

  @override
  ConsumerState<FrameStickerPanel> createState() => _FrameStickerPanelState();
}

class _FrameStickerPanelState extends ConsumerState<FrameStickerPanel> {
  bool _showStickers = false;
  EditConfig? _dragStart;

  static const List<({StudioFrameStyle style, String label, Color previewBg, Color previewBorder})>
      _frames = [
    (
      style: StudioFrameStyle.none,
      label: 'Polos',
      previewBg: Color(0xFF22252C),
      previewBorder: Color(0xFF474C59),
    ),
    (
      style: StudioFrameStyle.minimalWhite,
      label: 'Putih',
      previewBg: Color(0xFFFAFAFA),
      previewBorder: Color(0xFFE4E4E7),
    ),
    (
      style: StudioFrameStyle.polaroid,
      label: 'Polaroid',
      previewBg: Color(0xFFFDFBF7),
      previewBorder: Color(0xFFD6D0C4),
    ),
    (
      style: StudioFrameStyle.film35mm,
      label: 'Film 35mm',
      previewBg: Color(0xFF101114),
      previewBorder: Color(0xFF3F3F46),
    ),
    (
      style: StudioFrameStyle.pastelCute,
      label: 'Pastel',
      previewBg: Color(0xFFFCE7F3),
      previewBorder: Color(0xFFF9A8D4),
    ),
    (
      style: StudioFrameStyle.instaxCream,
      label: 'Instax',
      previewBg: Color(0xFFF7EFE2),
      previewBorder: Color(0xFFDCCEB8),
    ),
    (
      style: StudioFrameStyle.galleryBlack,
      label: 'Hitam',
      previewBg: Color(0xFF0C0D10),
      previewBorder: Color(0xFF52525B),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final fs = config.frameSticker;
    final selectedSticker = fs.stickers
        .where((s) => s.id == widget.selectedStickerId)
        .firstOrNull;

    void beginDrag() => _dragStart = config;
    void endDrag() {
      if (_dragStart != null) {
        ctrl.pushUndoSnapshot(_dragStart!);
        _dragStart = null;
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              l10n.trToolFrameSticker,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const Spacer(),
            if (fs.isActive)
              GestureDetector(
                onTap: () {
                  widget.onSelectSticker(null);
                  ctrl.update(
                    config.copyWith(
                      frameSticker: const FrameStickerAdjustment(),
                    ),
                  );
                },
                child: Text(
                  l10n.trReset,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),

        // 2-segment toggle: Frames vs Cute Stickers
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(FremRadius.full),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            children: [
              Expanded(
                child: _SubTabPill(
                  label: l10n.trFramesLabel,
                  selected: !_showStickers,
                  badgeCount: fs.frameStyle != StudioFrameStyle.none ? 1 : 0,
                  onTap: () => setState(() => _showStickers = false),
                ),
              ),
              Expanded(
                child: _SubTabPill(
                  label: l10n.trStickersLabel,
                  selected: _showStickers,
                  badgeCount: fs.stickers.length,
                  onTap: () => setState(() => _showStickers = true),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        if (!_showStickers) ...[
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _frames.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final item = _frames[i];
                final active = fs.frameStyle == item.style;
                return GestureDetector(
                  onTap: () => ctrl.update(
                    config.copyWith(
                      frameSticker: fs.copyWith(frameStyle: item.style),
                    ),
                  ),
                  child: AnimatedContainer(
                    duration: FremMotion.stateChange,
                    width: 66,
                    padding: const EdgeInsets.fromLTRB(5, 6, 5, 4),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(FremRadius.md),
                      border: Border.all(
                        color: active ? scheme.primary : scheme.outlineVariant,
                        width: active ? 1.6 : 1.0,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 40,
                          height: 44,
                          padding: EdgeInsets.fromLTRB(
                            4,
                            4,
                            4,
                            item.style == StudioFrameStyle.polaroid ||
                                    item.style == StudioFrameStyle.instaxCream
                                ? 11
                                : 4,
                          ),
                          decoration: BoxDecoration(
                            color: item.previewBg,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: item.previewBorder),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF475569),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: item.style == StudioFrameStyle.none
                                ? const Icon(
                                    Icons.block_rounded,
                                    size: 14,
                                    color: Colors.white70,
                                  )
                                : null,
                          ),
                        ),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                fontSize: 10,
                                color: active
                                    ? scheme.primary
                                    : scheme.onSurface,
                              ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (fs.frameStyle != StudioFrameStyle.none) ...[
            const SizedBox(height: 8),
            FremSlider(
              compact: true,
              label: l10n.trFrameThickness,
              valueText: '${(fs.frameThickness * 100).round()}%',
              value: fs.frameThickness,
              min: 0.025,
              max: 0.13,
              onChangeStart: (_) => beginDrag(),
              onChangeEnd: (_) => endDrag(),
              onChanged: (v) => ctrl.preview(
                config.copyWith(
                  frameSticker: fs.copyWith(frameThickness: v),
                ),
              ),
            ),
          ],
        ] else ...[
          SizedBox(
            height: 66,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: kFremCuteStickers.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final spec = kFremCuteStickers[i];
                return GestureDetector(
                  onTap: () {
                    final offsetIdx = fs.stickers.length % 5;
                    final id =
                        'st-${DateTime.now().microsecondsSinceEpoch}-${fs.stickers.length}';
                    final next = StickerItem(
                      id: id,
                      stickerKey: spec.key,
                      x: (0.35 + offsetIdx * 0.08).clamp(0.2, 0.8),
                      y: (0.35 + (offsetIdx % 3) * 0.10).clamp(0.2, 0.8),
                      scale: 1.0,
                      rotation: 0.0,
                    );
                    ctrl.update(
                      config.copyWith(
                        frameSticker: fs.copyWith(
                          stickers: [...fs.stickers, next],
                        ),
                      ),
                    );
                    widget.onSelectSticker(id);
                  },
                  child: Container(
                    width: 60,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(FremRadius.md),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: CustomPaint(
                            painter: CuteStickerIconPainter(
                              stickerKey: spec.key,
                            ),
                            size: const Size(34, 34),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          spec.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(fontSize: 9.5),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          if (selectedSticker != null) ...[
            Row(
              children: [
                Expanded(
                  child: FremSlider(
                    compact: true,
                    label: l10n.trStickerSize,
                    valueText: '${(selectedSticker.scale * 100).round()}%',
                    value: selectedSticker.scale,
                    min: 0.45,
                    max: 2.2,
                    onChangeStart: (_) => beginDrag(),
                    onChangeEnd: (_) => endDrag(),
                    onChanged: (v) {
                      final updated = fs.stickers
                          .map((s) => s.id == selectedSticker.id
                              ? s.copyWith(scale: v)
                              : s)
                          .toList();
                      ctrl.preview(
                        config.copyWith(
                          frameSticker: fs.copyWith(stickers: updated),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FremSlider(
                    compact: true,
                    label: l10n.trStickerRotate,
                    valueText:
                        '${(selectedSticker.rotation * 180 / math.pi).round()}°',
                    value: selectedSticker.rotation,
                    min: -math.pi,
                    max: math.pi,
                    onChangeStart: (_) => beginDrag(),
                    onChangeEnd: (_) => endDrag(),
                    onChanged: (v) {
                      final updated = fs.stickers
                          .map((s) => s.id == selectedSticker.id
                              ? s.copyWith(rotation: v)
                              : s)
                          .toList();
                      ctrl.preview(
                        config.copyWith(
                          frameSticker: fs.copyWith(stickers: updated),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ] else
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.trStickerDragHint,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 11),
              ),
            ),
        ],
      ],
    );
  }
}

class _SubTabPill extends StatelessWidget {
  const _SubTabPill({
    required this.label,
    required this.selected,
    required this.badgeCount,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final int badgeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(FremRadius.full),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: selected
                        ? scheme.onPrimary
                        : scheme.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: selected
                      ? scheme.onPrimary.withValues(alpha: 0.22)
                      : scheme.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(FremRadius.full),
                ),
                child: Text(
                  '$badgeCount',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 9.5,
                        color: selected ? scheme.onPrimary : scheme.primary,
                      ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
