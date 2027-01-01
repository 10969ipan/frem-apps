import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/engine/creative_renderer.dart';
import '../../../core/engine/edit_history_controller.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/frem_l10n_ext.dart';
import '../../../core/models/creative_layer.dart';
import '../../../core/models/edit_config.dart';

enum _Label {
  none('Tanpa latar', 'None', 'なし', '无', '없음'),
  solid('Solid', 'Solid', '塗りつぶし', '纯色', '단색'),
  pill('Kapsul', 'Pill', 'カプセル', '胶囊', '캡슐'),
  outline('Bingkai', 'Outline', '枠線', '边框', '테두리'),
  gradient('Gradasi', 'Gradient', 'グラデーション', '渐变', '그라디언트'),
  size('Ukuran', 'Size', 'サイズ', '大小', '크기'),
  angle('Rotasi', 'Rotation', '回転', '旋转', '회전'),
  opacity('Opasitas', 'Opacity', '不透明度', '不透明度', '불투명도'),
  stroke('Garis tepi', 'Stroke', '輪郭', '描边', '윤곽선'),
  spacing('Jarak huruf', 'Spacing', '字間', '字距', '자간'),
  height('Jarak baris', 'Line height', '行間', '行距', '행간'),
  fill('Isi', 'Fill', '塗り', '填充', '채우기'),
  badge('Latar', 'Badge', '背景', '背景', '배경'),
  color('Warna', 'Color', '色', '颜色', '색상'),
  duplicate('Gandakan', 'Duplicate', '複製', '复制', '복제'),
  shadow('Bayangan', 'Shadow', '影', '阴影', '그림자'),
  edit('Ubah teks', 'Edit text', 'テキスト編集', '编辑文字', '텍스트 편집'),
  hint(
    'Ketuk + Teks atau pilih bentuk. Geser, cubit, atau putar objek pada foto.',
    'Add text or a shape. Drag, pinch or rotate it on the photo.',
    '文字や図形を追加し、写真の上で移動、拡大縮小、回転できます。',
    '添加文字或形状，在照片上拖动、缩放或旋转。',
    '텍스트나 도형을 추가하고 사진에서 이동, 확대 또는 회전하세요.',
  );

  const _Label(this.id, this.en, this.ja, this.zh, this.ko);
  final String id, en, ja, zh, ko;
  String call(BuildContext c) =>
      switch (Localizations.localeOf(c).languageCode) {
        'id' => id,
        'ja' => ja,
        'zh' => zh,
        'ko' => ko,
        _ => en,
      };
}

Future<String?> _input(
  BuildContext context,
  String value, {
  bool hex = false,
}) async {
  final l = AppLocalizations.of(context);
  var draft = value;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) {
        final valid = hex
            ? RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(draft.trim())
            : draft.trim().isNotEmpty;
        return AlertDialog(
          title: Text(hex ? 'HEX' : l.trTextLabel),
          content: TextFormField(
            initialValue: value,
            autofocus: true,
            maxLength: hex ? 7 : 400,
            maxLines: hex ? 1 : 4,
            decoration: InputDecoration(
              hintText: hex ? '#2563EB' : l.trTextLabel,
            ),
            onChanged: (v) => refresh(() => draft = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l.trCancel),
            ),
            FilledButton(
              onPressed: valid ? () => Navigator.pop(ctx, draft.trim()) : null,
              child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
            ),
          ],
        );
      },
    ),
  );
}

EditConfig _replace(EditConfig config, int index, CreativeLayer layer) => config
    .copyWith(layers: List.unmodifiable([...config.layers]..[index] = layer));

class CreativeOverlay extends ConsumerStatefulWidget {
  const CreativeOverlay({
    super.key,
    required this.selected,
    required this.select,
  });
  final int selected;
  final ValueChanged<int> select;
  @override
  ConsumerState<CreativeOverlay> createState() => _OverlayState();
}

class _OverlayState extends ConsumerState<CreativeOverlay> {
  EditConfig? start;
  int index = -1;
  Offset origin = Offset.zero;
  bool snapX = false, snapY = false;
  @override
  Widget build(BuildContext context) {
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    return LayoutBuilder(
      builder: (context, bounds) {
        final size = bounds.biggest;
        int pick(Offset point) =>
            CreativePainter.hit(config.layers, size, point);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final i = pick(d.localPosition);
            if (i >= 0) widget.select(i);
          },
          onDoubleTapDown: (d) async {
            final i = pick(d.localPosition);
            if (i < 0 || config.layers[i].kind != LayerKind.text) return;
            widget.select(i);
            final value = await _input(context, config.layers[i].text);
            if (mounted && value != null) {
              ctrl.update(
                _replace(config, i, config.layers[i].change({'text': value})),
              );
            }
          },
          onDoubleTap: () {},
          onScaleStart: (d) {
            index = pick(d.localFocalPoint);
            if (index < 0 && d.pointerCount > 1) index = widget.selected;
            if (index < 0) return;
            start = config;
            origin = d.localFocalPoint;
            widget.select(index);
          },
          onScaleUpdate: (d) {
            final initial = start;
            if (initial == null || index < 0) return;
            final layer = initial.layers[index];
            final delta = d.localFocalPoint - origin;
            final x = layer.x + delta.dx / size.width,
                y = layer.y + delta.dy / size.height;
            snapX = (x - .5).abs() < .015;
            snapY = (y - .5).abs() < .015;
            ctrl.preview(
              _replace(
                initial,
                index,
                layer.change({
                  'x': snapX ? .5 : x,
                  'y': snapY ? .5 : y,
                  'size': layer.size * d.scale,
                  'angle':
                      (layer.angle + d.rotation * 180 / math.pi + 180) % 360 -
                      180,
                }),
              ),
            );
          },
          onScaleEnd: (_) {
            final previous = start;
            if (previous != null &&
                !identical(previous, ref.read(editHistoryProvider).current)) {
              ctrl.pushUndoSnapshot(previous);
            }
            setState(() {
              start = null;
              snapX = false;
              snapY = false;
            });
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: CreativePainter(
                  config.layers,
                  selected: widget.selected,
                ),
              ),
              if (snapX)
                Center(child: Container(width: 1, color: Colors.cyanAccent)),
              if (snapY)
                Center(child: Container(height: 1, color: Colors.cyanAccent)),
            ],
          ),
        );
      },
    );
  }
}

class CreativePanel extends ConsumerStatefulWidget {
  const CreativePanel({
    super.key,
    required this.selected,
    required this.select,
  });
  final int selected;
  final ValueChanged<int> select;
  @override
  ConsumerState<CreativePanel> createState() => _PanelState();
}

class _PanelState extends ConsumerState<CreativePanel> {
  EditConfig? drag;
  static const symbols = [
    Icons.text_fields,
    Icons.east,
    Icons.crop_square,
    Icons.circle_outlined,
    Icons.horizontal_rule,
    Icons.change_history,
    Icons.star_outline,
    Icons.favorite_outline,
  ];
  static const colors = [
    0xffffffff,
    0xff101114,
    0xff64748b,
    0xffef4444,
    0xfff97316,
    0xfffacc15,
    0xff22c55e,
    0xff06b6d4,
    0xff2563eb,
    0xffa855f7,
    0xffec4899,
  ];
  Widget strip(List<Widget> children) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(children: children),
  );
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final layers = config.layers;
    final i = widget.selected;
    final layer = i < 0 ? null : layers[i];
    final text = layer?.kind == LayerKind.text;
    void add(CreativeLayer next) {
      ctrl.update(
        config.copyWith(layers: List.unmodifiable([...layers, next])),
      );
      widget.select(layers.length);
    }

    void change(String key, dynamic v) =>
        ctrl.update(_replace(config, i, layer!.change({key: v})));
    Widget toggle(IconData icon, String key, bool active, String label) =>
        IconButton(
          tooltip: label,
          isSelected: active,
          color: active ? Theme.of(context).colorScheme.primary : null,
          onPressed: () => change(key, !active),
          icon: Icon(icon),
        );
    Widget slider(
      _Label label,
      String key,
      double value,
      double min,
      double max, {
      double factor = 1,
    }) => Row(
      children: [
        SizedBox(
          width: 86,
          child: Text(
            label(context),
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            onChangeStart: (_) => drag = config,
            onChanged: (v) =>
                ctrl.preview(_replace(config, i, layer!.change({key: v}))),
            onChangeEnd: (_) {
              if (drag != null) ctrl.pushUndoSnapshot(drag!);
              drag = null;
            },
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            '${(value * factor).round()}${key == "angle" ? "°" : "%"}',
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
    Widget palette(_Label label, String key, int current) => strip([
      Text(label(context)),
      const SizedBox(width: 8),
      for (final c in colors)
        IconButton(
          tooltip: '#${c.toRadixString(16).substring(2)}',
          onPressed: () => change(key, c),
          icon: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color(c),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: c == current
                ? Icon(
                    Icons.check,
                    size: 17,
                    color: Color(c).computeLuminance() > .45
                        ? Colors.black
                        : Colors.white,
                  )
                : null,
          ),
        ),
      TextButton(
        onPressed: () async {
          final v = await _input(
            context,
            current.toRadixString(16).substring(2),
            hex: true,
          );
          if (mounted && v != null) {
            change(
              key,
              0xff000000 | int.parse(v.replaceAll('#', ''), radix: 16),
            );
          }
        },
        child: const Text('HEX'),
      ),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        strip([
          FilledButton.tonalIcon(
            onPressed: () async {
              final v = await _input(context, '');
              if (mounted && v != null) {
                add(CreativeLayer(text: v, shadow: true));
              }
            },
            icon: const Icon(Icons.add),
            label: Text(l.trTextLabel),
          ),
          for (final shape in LayerKind.values.skip(1))
            IconButton(
              tooltip: shape.name,
              onPressed: () =>
                  add(CreativeLayer(kind: shape, size: .32, stroke: .05)),
              icon: Icon(symbols[shape.index]),
            ),
        ]),
        if (layer == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(_Label.hint(context)),
          )
        else ...[
          strip([
            if (text)
              IconButton(
                tooltip: _Label.edit(context),
                icon: const Icon(Icons.edit_outlined),
                onPressed: () async {
                  final v = await _input(context, layer.text);
                  if (mounted && v != null) change('text', v);
                },
              ),
            IconButton(
              tooltip: _Label.duplicate(context),
              onPressed: () => add(
                layer.change({
                  'x': layer.x > .9 ? layer.x - .06 : layer.x + .06,
                  'y': layer.y > .9 ? layer.y - .06 : layer.y + .06,
                }),
              ),
              icon: const Icon(Icons.copy),
            ),
            IconButton(
              tooltip: l.trDelete,
              onPressed: () {
                ctrl.update(
                  config.copyWith(
                    layers: List.unmodifiable([...layers]..removeAt(i)),
                  ),
                );
                widget.select(i - 1);
              },
              icon: const Icon(Icons.delete_outline),
            ),
            for (int n = 0; n < layers.length; n++)
              ChoiceChip(
                label: Text(
                  layers[n].kind == LayerKind.text
                      ? String.fromCharCodes(layers[n].text.runes.take(12))
                      : '${layers[n].kind.name} ${n + 1}',
                ),
                selected: i == n,
                onSelected: (_) => widget.select(n),
              ),
          ]),
          if (text) ...[
            strip([
              for (final f in LayerFont.values)
                ChoiceChip(
                  selected: layer.font == f,
                  onSelected: (_) => change('font', f.name),
                  label: Text(
                    const [
                      'Sans',
                      'Serif',
                      'Mono',
                      'Cursive',
                      'Condensed',
                    ][f.index],
                    style: TextStyle(fontFamily: layerFamilies[f.index]),
                  ),
                ),
            ]),
            strip([
              toggle(Icons.format_bold, 'bold', layer.bold, 'Bold'),
              toggle(Icons.format_italic, 'italic', layer.italic, 'Italic'),
              toggle(
                Icons.format_underline,
                'underline',
                layer.underline,
                'Underline',
              ),
              toggle(
                Icons.format_strikethrough,
                'strike',
                layer.strike,
                'Strike',
              ),
              toggle(
                Icons.blur_on,
                'shadow',
                layer.shadow,
                _Label.shadow(context),
              ),
              for (int a = 0; a < 3; a++)
                IconButton(
                  isSelected: a == layer.align,
                  onPressed: () => change('align', a),
                  icon: Icon(
                    [
                      Icons.format_align_left,
                      Icons.format_align_center,
                      Icons.format_align_right,
                    ][a],
                  ),
                ),
            ]),
          ] else if (layer.kind != LayerKind.line &&
              layer.kind != LayerKind.arrow)
            FilterChip(
              label: Text(_Label.fill(context)),
              selected: layer.filled,
              onSelected: (v) => change('filled', v),
            ),
          palette(_Label.color, 'color', layer.color),
          slider(_Label.size, 'size', layer.size, .025, .75, factor: 100),
          if (text) ...[
            strip([
              for (final badge in TextBadge.values)
                ChoiceChip(
                  selected: layer.badge == badge,
                  label: Text(
                    [
                      _Label.none,
                      _Label.solid,
                      _Label.pill,
                      _Label.outline,
                      _Label.gradient,
                    ][badge.index](context),
                  ),
                  onSelected: (_) => change('badge', badge.name),
                ),
            ]),
            palette(_Label.badge, 'background', layer.background),
          ],
          slider(_Label.angle, 'angle', layer.angle, -180, 180),
          slider(_Label.opacity, 'opacity', layer.opacity, 0, 1, factor: 100),
          if (!layer.filled)
            slider(_Label.stroke, 'stroke', layer.stroke, 0, .2, factor: 100),
          if (text) ...[
            slider(
              _Label.spacing,
              'spacing',
              layer.spacing,
              -.05,
              .3,
              factor: 100,
            ),
            slider(_Label.height, 'height', layer.height, .9, 2, factor: 100),
          ],
        ],
      ],
    );
  }
}
