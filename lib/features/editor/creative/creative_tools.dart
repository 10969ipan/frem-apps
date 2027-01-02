import '../../../core/widgets/color_wheel.dart';
import 'dart:ui' as ui;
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
  style('Gaya', 'Style', 'スタイル', '样式', '스타일'),
  layout('Tata letak', 'Layout', '配置', '布局', '배치'),
  curve('Kurva', 'Curve', 'カーブ', '曲线', '곡선'),
  tilt('Putar Y', 'Rotate Y', 'Y 回転', 'Y 旋转', 'Y 회전'),
  perspective('Perspektif', 'Perspective', '遠近', '透视', '원근'),
  padding('Bantalan', 'Padding', '余白', '内边距', '여백'),
  tiltX('Putar X', 'Rotate X', 'Rotate X', 'Rotate X', 'Rotate X'),
  depthAngle('Arah', 'Direction', 'Direction', 'Direction', 'Direction'),
  depthAlpha('Opasitas', 'Opacity', 'Opacity', 'Opacity', 'Opacity'),
  castX('Posisi X', 'Position X', 'Position X', 'Position X', 'Position X'),
  castY('Posisi Y', 'Position Y', 'Position Y', 'Position Y', 'Position Y'),
  castSkew('Kemiringan', 'Slant', 'Slant', 'Slant', 'Slant'),
  castScale('Tinggi', 'Height', 'Height', 'Height', 'Height'),
  castAlpha('Opasitas', 'Opacity', 'Opacity', 'Opacity', 'Opacity'),
  castBlur('Buram', 'Blur', 'Blur', 'Blur', 'Blur'),
  castAngle('Sudut', 'Angle', 'Angle', 'Angle', 'Angle'),
  depth('Kedalaman', 'Depth', '奥行き', '深度', '깊이'),
  skew('Miring', 'Skew', '傾き', '倾斜', '기울기'),
  crop('Pangkas', 'Crop', '切り抜き', '裁剪', '자르기'),
  symbols('Simbol', 'Symbols', '記号', '符号', '기호'),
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

Future<String?> creativeInput(BuildContext context, String value) async {
  final l = AppLocalizations.of(context);
  var draft = value;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) {
        final valid = draft.trim().isNotEmpty;
        return AlertDialog(
          title: Text(l.trTextLabel),
          content: TextFormField(
            initialValue: value,
            autofocus: true,
            maxLength: 400,
            maxLines: 4,
            decoration: InputDecoration(hintText: l.trTextLabel),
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

EditConfig transformGroup(
  EditConfig config,
  int index,
  CreativeLayer next,
  Size frame,
) {
  final pivot = config.layers[index];
  if (pivot.group == 0) return _replace(config, index, next);
  final ratio = next.size / pivot.size;
  final angle = next.angle - pivot.angle;
  final a = angle * math.pi / 180;
  return config.copyWith(
    layers: List.unmodifiable([
      for (final (i, l) in config.layers.indexed)
        if (i == index)
          next
        else if (l.group != pivot.group || !l.editable)
          l
        else
          l.change({
            'x':
                next.x +
                ratio *
                    ((l.x - pivot.x) * math.cos(a) -
                        (l.y - pivot.y) * math.sin(a) / frame.aspectRatio),
            'y':
                next.y +
                ratio *
                    ((l.y - pivot.y) * math.cos(a) +
                        (l.x - pivot.x) * math.sin(a) * frame.aspectRatio),
            'size': l.size * ratio,
            'angle': (l.angle + angle + 180) % 360 - 180,
          }),
    ]),
  );
}

class CreativeOverlay extends ConsumerStatefulWidget {
  final VoidCallback? onEmptyTap;
  const CreativeOverlay({
    this.onEmptyTap,
    super.key,
    this.photos = const {},

    required this.selected,
    required this.select,
  });

  final Map<String, ui.Image> photos;
  final int selected;
  final ValueChanged<int> select;
  @override
  ConsumerState<CreativeOverlay> createState() => _OverlayState();
}

class _OverlayState extends ConsumerState<CreativeOverlay> {
  EditConfig? rotationStart;
  double rotationOrigin = 0;
  EditConfig? start;
  int index = -1;
  int nextOnTap = -1;
  final touches = <int, Offset>{};
  EditConfig? baseline;
  Offset origin = Offset.zero, vector = Offset.zero;
  Offset? handle;
  bool get corner => handle != null;
  bool transformed = false;
  Offset doubleTapPoint = Offset.zero;
  double guideX = .5, guideY = .5;
  bool snapX = false, snapY = false;
  @override
  Widget build(BuildContext context) {
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    return LayoutBuilder(
      builder: (context, bounds) {
        final size = bounds.biggest;

        Offset center(CreativeLayer layer) =>
            Offset(layer.x * size.width, layer.y * size.height);
        void anchor() {
          baseline = ref.read(editHistoryProvider).current;
          final first = touches.values.first;
          final last = touches.values.last;
          origin = (first + last) / 2;
          vector = touches.length == 2
              ? last - first
              : first - center(baseline!.layers[index]);
        }

        void finish(PointerEvent event) {
          if (touches.remove(event.pointer) == null) return;
          if (touches.isNotEmpty) {
            if (index >= 0) anchor();
            return;
          }
          if (!transformed && event is PointerUpEvent && nextOnTap >= 0) {
            widget.select(nextOnTap);
          }
          nextOnTap = -1;
          if (transformed && start != null) ctrl.pushUndoSnapshot(start!);
          start = baseline = null;
          index = -1;
          if (snapX || snapY) {
            setState(() {
              snapX = snapY = false;
            });
          }
        }

        final i = widget.selected;
        final layer = i >= 0 && i < config.layers.length
            ? config.layers[i]
            : null;

        Future<void> edit(int target) async {
          final value = await creativeInput(
            context,
            config.layers[target].text,
          );
          if (mounted &&
              value != null &&
              identical(config, ref.read(editHistoryProvider).current)) {
            ctrl.update(
              _replace(
                config,
                target,
                config.layers[target].change({'text': value}),
              ),
            );
          }
        }

        Rect toolbar(CreativeLayer item) {
          final rect = CreativePainter.selectionBounds(item, size);
          final width = math.min(
            size.width,
            item.kind == LayerKind.text ? 228.0 : 184.0,
          );
          final left = (rect.center.dx - width / 2).clamp(
            0.0,
            size.width - width,
          );
          final above = rect.top - 52;
          final below = rect.bottom + 8;
          final bottom = math.max(0.0, size.height - 44);
          final handleBelow = math.cos(item.angle * math.pi / 180) >= 0;
          final top = handleBelow
              ? (above >= 0 ? above : 0.0)
              : (below <= bottom ? below : bottom);
          return Rect.fromLTWH(left, top, width, 44);
        }

        Widget rotateHandle(CreativeLayer item) {
          final box = CreativePainter.selectionBounds(
            item.change({'angle': 0}),
            size,
          );
          final pivot = center(item);
          final angle = item.angle * math.pi / 180;
          final direction = Offset(-math.sin(angle), math.cos(angle));
          final proposed = pivot + direction * (box.height / 2 + 26);
          final bar = toolbar(item);
          var position = proposed;
          if (bar.inflate(22).contains(position)) {
            position = Offset(
              position.dx,
              bar.top < 22 ? bar.bottom + 23 : bar.top - 23,
            );
          }
          double bearing(Offset global) =>
              ((context.findRenderObject() as RenderBox).globalToLocal(global) -
                      pivot)
                  .direction;
          void finishRotation() {
            final old = rotationStart;
            if (old != null &&
                !identical(old, ref.read(editHistoryProvider).current)) {
              ctrl.pushUndoSnapshot(old);
            }
            rotationStart = null;
          }

          return Positioned(
            left: (position.dx - 22).clamp(0.0, math.max(0.0, size.width - 44)),
            top: (position.dy - 22).clamp(0.0, math.max(0.0, size.height - 44)),
            child: GestureDetector(
              key: const ValueKey('canvas-rotate'),
              behavior: HitTestBehavior.opaque,
              onPanDown: (d) {
                rotationStart = config;
                rotationOrigin = bearing(d.globalPosition);
              },
              onPanUpdate: (d) {
                final initial = rotationStart;
                if (initial == null) return;
                final original = initial.layers[i];
                final delta = bearing(d.globalPosition) - rotationOrigin;
                final next = original.change({
                  'angle':
                      (original.angle + delta * 180 / math.pi + 180) % 360 -
                      180,
                });
                ctrl.preview(transformGroup(initial, i, next, size));
              },
              onPanEnd: (_) => finishRotation(),
              onPanCancel: finishRotation,
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black87,
                      border: Border.all(color: Colors.white70),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Icon(
                        Icons.rotate_left,
                        size: 19,
                        color: Colors.white,
                        semanticLabel: _Label.angle(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        Widget actions(CreativeLayer item) {
          final bar = toolbar(item);
          final isText = item.kind == LayerKind.text;
          Widget action(IconData icon, String tooltip, VoidCallback run) =>
              IconButton(
                icon: Icon(icon, size: 20),
                tooltip: tooltip,
                onPressed: run,
                color: Colors.white,
                constraints: const BoxConstraints.tightFor(
                  width: 44,
                  height: 44,
                ),
              );
          return Positioned(
            top: bar.top,
            left: bar.left,
            width: bar.width,
            child: Material(
              color: const Color(0xF01B1B1E),
              shape: const StadiumBorder(
                side: BorderSide(color: Colors.white38),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 52,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${item.angle.toStringAsFixed(1)}°',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    if (isText)
                      action(
                        Icons.edit_outlined,
                        _Label.edit(context),
                        () => edit(i),
                      ),
                    action(Icons.copy, _Label.duplicate(context), () {
                      final copy = item.change({
                        'group': 0,
                        'x': item.x > .9 ? item.x - .06 : item.x + .06,
                        'y': item.y > .9 ? item.y - .06 : item.y + .06,
                      });
                      ctrl.update(
                        config.copyWith(
                          layers: List.unmodifiable([...config.layers, copy]),
                        ),
                      );
                      widget.select(config.layers.length);
                    }),
                    action(Icons.rotate_right, _Label.angle(context), () {
                      ctrl.update(
                        transformGroup(
                          config,
                          i,
                          item.change({
                            'angle': (item.angle + 270) % 360 - 180,
                          }),
                          size,
                        ),
                      );
                    }),
                    action(
                      Icons.delete_outline,
                      MaterialLocalizations.of(context).deleteButtonTooltip,
                      () {
                        ctrl.update(
                          config.copyWith(
                            layers: List.unmodifiable(
                              [...config.layers]..removeAt(i),
                            ),
                          ),
                        );
                        widget.select(i - 1);
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // Keep actions outside the photo listener so taps cannot move the object.
        return Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) {
                if (touches.length >= 2) return;
                touches[event.pointer] = event.localPosition;
                if (touches.length == 1) {
                  transformed = false;
                  start = config;
                  final selected = widget.selected;
                  handle = selected >= 0 && selected < config.layers.length
                      ? CreativePainter.resizeHandle(
                          config.layers[selected],
                          size,
                          event.localPosition,
                        )
                      : null;
                  final hits = CreativePainter.hits(
                    config.layers,
                    size,
                    event.localPosition,
                  ).toList();
                  final position = hits.indexOf(selected);
                  // Drag the active layer, or tap through overlapping layers.
                  index = corner || position >= 0
                      ? selected
                      : hits.firstOrNull ?? -1;
                  nextOnTap = position >= 0 && hits.length > 1
                      ? hits[(position + 1) % hits.length]
                      : -1;
                } else {
                  nextOnTap = -1;
                  handle = null;
                  if (index < 0) index = widget.selected;
                }
                if (index < 0 || index >= config.layers.length) return;
                anchor();
                if (index != widget.selected) widget.select(index);
              },
              onPointerMove: (event) {
                if (!touches.containsKey(event.pointer)) return;
                touches[event.pointer] = event.localPosition;
                final initial = baseline;
                if (initial == null || index < 0) return;
                final layer = initial.layers[index];
                final first = touches.values.first;
                final last = touches.values.last;
                final pinch = touches.length == 2;
                final delta = (first + last) / 2 - origin;
                final current = pinch ? last - first : first - center(layer);
                if (!transformed &&
                    delta.distance < 2 &&
                    (!pinch || (current - vector).distance < 3)) {
                  return;
                }
                transformed = true;
                final scale = pinch && vector.distance > 1
                    ? current.distance / vector.distance
                    : 1.0;
                final rotation = pinch
                    ? (current.direction - vector.direction) * 180 / math.pi
                    : 0.0;
                var move = delta;
                var sx = layer.stretchX, sy = layer.stretchY;
                final grip = handle;
                if (grip != null) {
                  final radians = layer.angle * math.pi / 180;
                  final cos = math.cos(radians), sin = math.sin(radians);
                  final dx = delta.dx * cos + delta.dy * sin,
                      dy = delta.dy * cos - delta.dx * sin;
                  if (grip.dx != 0) {
                    sx = (sx * (1 + dx / (2 * grip.dx))).clamp(.1, 8.0);
                  }
                  if (grip.dy != 0) {
                    sy = (sy * (1 + dy / (2 * grip.dy))).clamp(.1, 8.0);
                  }
                  // Translate by half the actual resize to pin the opposite edge.
                  final mx = (sx / layer.stretchX - 1) * grip.dx;
                  final my = (sy / layer.stretchY - 1) * grip.dy;
                  move = Offset(mx * cos - my * sin, mx * sin + my * cos);
                }
                final x = layer.x + move.dx / size.width;
                final y = layer.y + move.dy / size.height;
                guideX = guideY = .5;
                for (final (n, peer) in initial.layers.indexed) {
                  if (n == index ||
                      peer.hidden ||
                      layer.group != 0 && layer.group == peer.group) {
                    continue;
                  }
                  if ((x - peer.x).abs() < (x - guideX).abs()) guideX = peer.x;
                  if ((y - peer.y).abs() < (y - guideY).abs()) guideY = peer.y;
                }
                snapX = !corner && !pinch && (x - guideX).abs() < .015;
                snapY = !corner && !pinch && (y - guideY).abs() < .015;
                ctrl.preview(
                  transformGroup(
                    initial,
                    index,
                    layer.change({
                      'x': snapX ? guideX : x,
                      'y': snapY ? guideY : y,
                      'size': layer.size * scale,
                      'stretchX': sx,
                      'stretchY': sy,
                      'angle': (layer.angle + rotation + 180) % 360 - 180,
                    }),
                    size,
                  ),
                );
              },
              onPointerUp: finish,
              onPointerCancel: finish,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: widget.onEmptyTap == null
                    ? null
                    : (d) {
                        if (CreativePainter.hits(
                          config.layers,
                          size,
                          d.localPosition,
                        ).isEmpty) {
                          widget.onEmptyTap!();
                        }
                      },
                onDoubleTapDown: (d) => doubleTapPoint = d.localPosition,
                onDoubleTap: () async {
                  if (transformed) return;
                  final i =
                      CreativePainter.hits(
                        config.layers,
                        size,
                        doubleTapPoint,
                      ).firstOrNull ??
                      -1;
                  if (i < 0 || config.layers[i].kind != LayerKind.text) return;
                  widget.select(i);
                  await edit(i);
                },

                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: CreativePainter(
                        config.layers,
                        photos: widget.photos,
                        selected: widget.selected,
                      ),
                    ),
                    if (snapX)
                      Positioned(
                        left: guideX * size.width,
                        top: 0,
                        bottom: 0,
                        child: Container(width: 1, color: Colors.white),
                      ),
                    if (snapY)
                      Positioned(
                        top: guideY * size.height,
                        left: 0,
                        right: 0,
                        child: Container(height: 1, color: Colors.white),
                      ),
                  ],
                ),
              ),
            ),
            if (layer != null) actions(layer),
            if (layer != null) rotateHandle(layer),
          ],
        );
      },
    );
  }
}

class CreativePanel extends ConsumerStatefulWidget {
  final Size frame;
  final String? tool;
  const CreativePanel({
    this.tool,
    this.frame = const Size.square(1000),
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
  int section = 0;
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
    Icons.diamond_outlined,
    Icons.pentagon_outlined,
    Icons.hexagon_outlined,
    Icons.stop_circle_outlined,
    Icons.rounded_corner,
    Icons.stadium_outlined,
    Icons.add,
    Icons.bolt,
    Icons.chat_bubble_outline,
    Icons.brightness_7_outlined,
    Icons.dark_mode_outlined,
    Icons.swap_horiz,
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
    child: Row(spacing: 4, children: children),
  );
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);
    final layers = config.layers;
    final i = widget.selected;
    final layer = i < 0 || i >= layers.length ? null : layers[i];
    final text = layer?.kind == LayerKind.text;
    final tool = widget.tool;
    bool show(String name) => tool == null || tool == name;
    final active = tool == null
        ? (!text && section == 1 ? 0 : section)
        : switch (tool) {
            'badge' => 1,
            'size' || 'font' || 'style' || 'color' => 0,
            _ => 2,
          };
    void add(CreativeLayer next) {
      section = 0;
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
            onChanged: (v) => ctrl.preview(
              transformGroup(config, i, layer!.change({key: v}), widget.frame),
            ),
            onChangeEnd: (_) {
              if (drag != null) ctrl.pushUndoSnapshot(drag!);
              drag = null;
            },
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            '${(value * factor).round()}${const {"angle", "depthAngle", "castAngle", "tilt", "tiltX"}.contains(key) ? "°" : "%"}',
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
    Widget palette(_Label label, String key, int current) => strip([
      Text(label(context)),
      IconButton(
        icon: const Icon(Icons.palette_outlined),
        tooltip: label(context),
        onPressed: () async {
          final v = await pickColor(context, current);
          if (mounted && v != null) change(key, v);
        },
      ),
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
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tool == null)
          strip([
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: () async {
                final v = await creativeInput(context, '');
                if (mounted && v != null) {
                  add(CreativeLayer(text: v, shadow: true));
                }
              },
              icon: const Icon(Icons.add),
              label: Text(l.trTextLabel),
            ),
            IconButton.outlined(
              icon: const Icon(Icons.category_outlined),
              tooltip: _Label.symbols(context),
              onPressed: () async {
                final shape = await showModalBottomSheet<LayerKind>(
                  context: context,
                  sheetAnimationStyle: AnimationStyle.noAnimation,
                  builder: (ctx) => SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _Label.symbols(ctx),
                            style: Theme.of(ctx).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final kind in LayerKind.values.skip(1))
                                IconButton.outlined(
                                  tooltip: kind.name,
                                  onPressed: () => Navigator.pop(ctx, kind),
                                  icon: Icon(symbols[kind.index]),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
                if (mounted && shape != null) {
                  add(CreativeLayer(kind: shape, size: .32, stroke: .05));
                }
              },
            ),
            if (layer != null)
              for (final entry in [
                _Label.style,
                _Label.badge,
                _Label.layout,
              ].indexed)
                if (text || entry.$1 != 1)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(entry.$2(context)),
                    selected: active == entry.$1,
                    onSelected: (_) => setState(() => section = entry.$1),
                  ),
          ]),
        if (layer == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(_Label.hint(context)),
          )
        else ...[
          if (tool == null) const Divider(height: 14),
          if (active == 0) ...[
            if (text) ...[
              if (show("font"))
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
                          'AbrilFatface',
                          'Anton',
                          'Bangers',
                          'BebasNeue',
                          'Courgette',
                          'Lobster',
                          'Orbitron',
                          'Pacifico',
                          'Righteous',
                        ][f.index],
                        style: TextStyle(fontFamily: layerFamilies[f.index]),
                      ),
                    ),
                ]),
              if (show("style"))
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
            ] else if (show("color") &&
                layer.photo.isEmpty &&
                layer.kind != LayerKind.line &&
                layer.kind != LayerKind.arrow)
              FilterChip(
                label: Text(_Label.fill(context)),
                selected: layer.filled,
                onSelected: (v) => change('filled', v),
              ),
            if (show("color") && layer.photo.isEmpty)
              palette(_Label.color, 'color', layer.color),
            if (show("size"))
              slider(
                _Label.size,
                'size',
                layer.size,
                .025,
                layer.path.isNotEmpty
                    ? math.max(4.0, layer.size)
                    : layer.photo.isEmpty
                    ? .75
                    : math.max(4.0, layer.size),
                factor: 100,
              ),
          ],
          if (text && active == 1) ...[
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
            if (layer.badge != TextBadge.none)
              palette(_Label.badge, 'background', layer.background),
          ],
          if (active == 2) ...[
            if (show("align"))
              strip([
                for (final (icon, x, y) in [
                  (Icons.align_horizontal_left, 0.0, null),
                  (Icons.align_horizontal_center, .5, null),
                  (Icons.align_horizontal_right, 1.0, null),
                  (Icons.align_vertical_top, null, 0.0),
                  (Icons.align_vertical_center, null, .5),
                  (Icons.align_vertical_bottom, null, 1.0),
                ])
                  IconButton(
                    icon: Icon(icon),
                    onPressed: () {
                      final frame = widget.frame;
                      final bounds = CreativePainter.selectionBounds(
                        layer,
                        frame,
                      );
                      final dx = math.max(
                        0.0,
                        (frame.width - bounds.width) / 2,
                      );
                      final dy = math.max(
                        0.0,
                        (frame.height - bounds.height) / 2,
                      );
                      ctrl.update(
                        transformGroup(
                          config,
                          i,
                          layer.change({
                            if (x != null)
                              'x': .5 + (2 * x - 1) * dx / frame.width,
                            if (y != null)
                              'y': .5 + (2 * y - 1) * dy / frame.height,
                          }),
                          frame,
                        ),
                      );
                    },
                  ),
              ]),
            if (tool == 'padding')
              slider(
                _Label.padding,
                'padding',
                layer.padding,
                0,
                1,
                factor: 100,
              ),
            if (tool == 'curve')
              slider(_Label.curve, 'curve', layer.curve, -1, 1, factor: 100),
            if (tool == 'tilt') ...[
              slider(
                _Label.tiltX,
                'tiltX',
                layer.tiltX,
                -1,
                1,
                factor: 1.2 * 180 / math.pi,
              ),
              slider(
                _Label.tilt,
                'tilt',
                layer.tilt,
                -1,
                1,
                factor: 1.2 * 180 / math.pi,
              ),
            ],
            if (tool == 'perspective')
              slider(
                _Label.perspective,
                'perspective',
                layer.perspective,
                -.5,
                .5,
                factor: 100,
              ),

            if (tool == 'cast') ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_Label.shadow(context)),
                value: layer.cast,
                onChanged: (v) => change('cast', v),
              ),
              if (layer.cast) ...[
                slider(_Label.castX, 'castX', layer.castX, -2, 2, factor: 100),
                slider(_Label.castY, 'castY', layer.castY, -2, 2, factor: 100),
                slider(
                  _Label.castSkew,
                  'castSkew',
                  layer.castSkew,
                  -1.5,
                  1.5,
                  factor: 100,
                ),
                slider(
                  _Label.castScale,
                  'castScale',
                  layer.castScale,
                  0.05,
                  1.5,
                  factor: 100,
                ),
                slider(
                  _Label.castAlpha,
                  'castAlpha',
                  layer.castAlpha,
                  0,
                  1,
                  factor: 100,
                ),
                slider(
                  _Label.castBlur,
                  'castBlur',
                  layer.castBlur,
                  0,
                  0.45,
                  factor: 100,
                ),
                slider(
                  _Label.castAngle,
                  'castAngle',
                  layer.castAngle,
                  -180,
                  180,
                  factor: 1,
                ),
                palette(_Label.color, 'castColor', layer.castColor),
              ],
            ],
            if (tool == 'depth') ...[
              slider(_Label.depth, 'depth', layer.depth, 0, .4, factor: 100),
              slider(
                _Label.depthAngle,
                'depthAngle',
                layer.depthAngle,
                -180,
                180,
                factor: 1,
              ),
              slider(
                _Label.depthAlpha,
                'depthAlpha',
                layer.depthAlpha,
                0,
                1,
                factor: 100,
              ),
              palette(_Label.color, 'depthColor', layer.depthColor),
            ],
            if (tool == 'skew')
              slider(_Label.skew, 'skew', layer.skew, -.7, .7, factor: 100),
            if (tool == 'crop')
              slider(_Label.crop, 'crop', layer.crop, 0, .45, factor: 100),
            if (show("angle"))
              slider(_Label.angle, 'angle', layer.angle, -180, 180),
            if (show("opacity"))
              slider(
                _Label.opacity,
                'opacity',
                layer.opacity,
                0,
                1,
                factor: 100,
              ),
            if (show("stroke") && !layer.filled && layer.photo.isEmpty)
              slider(_Label.stroke, 'stroke', layer.stroke, 0, .2, factor: 100),
            if (text && show("spacing")) ...[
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
      ],
    );
  }
}
