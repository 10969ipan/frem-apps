part of 'canvas_studio.dart';

class _CanvasDock extends StatefulWidget {
  const _CanvasDock({required this.studio, required this.index});
  final _Studio studio;
  final int index;
  @override
  State<_CanvasDock> createState() => _DockState();
}

class _DockState extends State<_CanvasDock> {
  String category = 'object';
  String? tool;
  _Studio get studio => widget.studio;
  String t(String id, String en) => _t(context, id, en);
  void choose(String? name) => setState(() => tool = name);

  @override
  void didUpdateWidget(_CanvasDock old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) tool = null;
  }

  void add(CreativeLayer item) {
    studio.append(item);
    setState(() {
      category = 'object';
      tool = null;
    });
  }

  Future<void> input() async {
    final value = await creativeInput(context, '');
    if (mounted && value != null) add(CreativeLayer(text: value, shadow: true));
  }

  Future<void> stickers() async {
    final sticker = await showModalBottomSheet<String>(
      context: context,
      sheetAnimationStyle: AnimationStyle.noAnimation,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            children: [
              for (final symbol in [
                '✨',
                '🌻',
                '🌈',
                '🔥',
                '😎',
                '🐈',
                '🌙',
                '⭐',
                '📸',
                '💬',
                '❤️',
                '🎉',
                '🍀',
                '✅',
                '👋',
                '⚡',
                '😄',
                '🤩',
                '😂',
                '😍',
                '🥳',
                '🥰',
                '🤔',
                '😮',
                '😭',
                '😴',
                '😜',
                '🫶',
                '👑',
                '💖',
                '💙',
                '💚',
                '💜',
                '🖤',
                '🐶',
                '🐼',
                '🐱',
                '🦊',
                '🐯',
                '🐸',
                '🐰',
                '🦋',
                '🐝',
                '🐢',
                '🦄',
                '🐬',
                '🐧',
                '🌴',
                '🌵',
                '🌹',
                '🌸',
                '🌷',
                '🌊',
                '🌍',
                '☀️',
                '☁️',
                '🌧️',
                '☃️',
                '🍓',
                '🍉',
                '🍒',
                '🍎',
                '🍕',
                '🍔',
                '🍩',
                '🍰',
                '🍦',
                '☕',
                '🎂',
                '🎁',
                '🎈',
                '🎨',
                '🎧',
                '🎵',
                '🚀',
                '✈️',
                '🚗',
                '🚲',
                '🍂',
                '🍁',
                '💎',
                '💡',
                '🏆',
                '⚽',
                '🏀',
                '💯',
                '❌',
                '📌',
                '📍',
                '❗',
                '❓',
                '➡️',
                '⬆️',
                '⬇️',
                '⬅️',
              ])
                TextButton(
                  onPressed: () => Navigator.pop(ctx, symbol),
                  child: Text(symbol, style: const TextStyle(fontSize: 30)),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && sticker != null) {
      add(CreativeLayer(text: sticker, size: .23));
    }
  }

  Widget action(
    IconData icon,
    String title,
    VoidCallback callback, {
    bool active = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: active,
      child: InkWell(
        onTap: callback,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 78,
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
          decoration: BoxDecoration(
            color: active ? scheme.surfaceContainerHighest : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 23,
                color: active ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget option(IconData icon, String title, String name) =>
      action(icon, title, () => choose(name));
  @override
  Widget build(BuildContext context) {
    final layers = studio.layers;
    final i = widget.index;
    final item = i < 0 ? null : layers[i];
    final text = item?.kind == LayerKind.text;
    final photo = item?.photo.isNotEmpty ?? false;
    final tab = item == null && category == 'object' ? 'add' : category;
    void patch(Map<String, dynamic> values) =>
        studio.update([...layers]..[i] = item!.change(values));
    void move(bool front) {
      final next = [...layers]..removeAt(i);
      final n = front ? next.length : 0;
      next.insert(n, item!);
      studio.update(next);
      studio.select(n);
    }

    final showTool = tool != null && item != null && tab == 'object';
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showTool)
            Row(
              children: [
                IconButton(
                  onPressed: () => choose(null),
                  icon: const Icon(Icons.arrow_back),
                ),
                Expanded(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * .24,
                    ),
                    child: SingleChildScrollView(
                      child: CreativePanel(
                        key: ValueKey(tool),
                        tool: tool,
                        frame: studio.project.size,
                        selected: i,
                        select: studio.select,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => choose(null),
                  icon: const Icon(Icons.check),
                ),
              ],
            )
          else
            SingleChildScrollView(
              key: ValueKey(tab),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  if (tab == 'add') ...[
                    action(Icons.text_fields, t('Teks', 'Text'), input),
                    action(
                      Icons.today_outlined,
                      t('Tanggal', 'Date'),
                      () => add(
                        CreativeLayer(
                          text: MaterialLocalizations.of(
                            context,
                          ).formatMediumDate(DateTime.now()),
                          shadow: true,
                        ),
                      ),
                    ),
                    action(
                      Icons.emoji_emotions_outlined,
                      t('Stiker', 'Stickers'),
                      stickers,
                    ),
                    action(
                      Icons.category_outlined,
                      t('Bentuk', 'Shapes'),
                      () => setState(() => category = 'shapes'),
                    ),
                    action(
                      Icons.photo_library_outlined,
                      t('Dari galeri', 'Gallery'),
                      studio.addPhotos,
                    ),
                    action(
                      Icons.brush_outlined,
                      t('Gambar', 'Draw'),
                      () => studio.draw(false),
                    ),
                    action(Icons.gesture, 'Bézier', () => studio.draw(true)),
                  ] else if (tab == 'shapes') ...[
                    for (final (kind, icon, label) in [
                      (LayerKind.arrow, Icons.east, t('Panah', 'Arrow')),
                      (LayerKind.box, Icons.crop_square, t('Kotak', 'Box')),
                      (
                        LayerKind.circle,
                        Icons.circle_outlined,
                        t('Lingkaran', 'Circle'),
                      ),
                      (
                        LayerKind.triangle,
                        Icons.change_history,
                        t('Segitiga', 'Triangle'),
                      ),
                      (
                        LayerKind.line,
                        Icons.horizontal_rule,
                        t('Garis', 'Line'),
                      ),
                      (
                        LayerKind.star,
                        Icons.star_outline,
                        t('Bintang', 'Star'),
                      ),
                      (
                        LayerKind.heart,
                        Icons.favorite_outline,
                        t('Hati', 'Heart'),
                      ),
                      (
                        LayerKind.diamond,
                        Icons.diamond_outlined,
                        t('Wajik', 'Diamond'),
                      ),
                      (
                        LayerKind.pentagon,
                        Icons.pentagon_outlined,
                        t('Segi lima', 'Pentagon'),
                      ),
                      (
                        LayerKind.hexagon,
                        Icons.hexagon_outlined,
                        t('Segi enam', 'Hexagon'),
                      ),
                      (
                        LayerKind.octagon,
                        Icons.stop_circle_outlined,
                        t('Segi delapan', 'Octagon'),
                      ),
                      (
                        LayerKind.rounded,
                        Icons.rounded_corner,
                        t('Sudut bulat', 'Rounded'),
                      ),
                      (
                        LayerKind.pill,
                        Icons.stadium_outlined,
                        t('Kapsul', 'Pill'),
                      ),
                      (LayerKind.cross, Icons.add, t('Plus', 'Plus')),
                      (LayerKind.bolt, Icons.bolt, t('Petir', 'Bolt')),
                      (
                        LayerKind.speech,
                        Icons.chat_bubble_outline,
                        t('Dialog', 'Bubble'),
                      ),
                      (
                        LayerKind.burst,
                        Icons.brightness_7_outlined,
                        t('Sinar', 'Burst'),
                      ),
                      (
                        LayerKind.moon,
                        Icons.dark_mode_outlined,
                        t('Bulan', 'Moon'),
                      ),
                      (
                        LayerKind.doubleArrow,
                        Icons.swap_horiz,
                        t('Dua arah', 'Two way'),
                      ),
                    ])
                      action(
                        icon,
                        label,
                        () => add(
                          CreativeLayer(kind: kind, size: .32, stroke: .05),
                        ),
                      ),
                  ] else if (tab == 'canvas') ...[
                    action(
                      Icons.palette_outlined,
                      t('Latar', 'Background'),
                      () => studio.settings(),
                    ),
                    action(
                      Icons.grid_on,
                      t('Transparan', 'Transparent'),
                      studio.transparent,
                    ),
                    action(
                      Icons.aspect_ratio,
                      t('Ukuran', 'Size'),
                      () => studio.settings(),
                    ),
                    action(
                      Icons.add_photo_alternate_outlined,
                      t('Foto', 'Photo'),
                      studio.addPhotos,
                    ),
                  ] else if (item != null) ...[
                    action(
                      Icons.flip_to_front,
                      t('Ke depan', 'To front'),
                      () => move(true),
                    ),
                    action(
                      Icons.flip_to_back,
                      t('Ke belakang', 'To back'),
                      () => move(false),
                    ),
                    option(Icons.open_with, t('Posisi', 'Position'), 'align'),
                    option(Icons.format_size, t('Ukuran', 'Size'), 'size'),
                    if (text) option(Icons.padding, 'Padding', 'padding'),
                    if (!photo)
                      option(
                        Icons.format_color_fill,
                        t('Warna', 'Color'),
                        'color',
                      ),
                    option(Icons.opacity, t('Opasitas', 'Opacity'), 'opacity'),
                    option(
                      Icons.rotate_90_degrees_cw,
                      t('Putar', 'Rotate'),
                      'angle',
                    ),
                    if (photo) ...[
                      option(Icons.crop, t('Pangkas', 'Crop'), 'crop'),
                      action(
                        Icons.circle_outlined,
                        'Mask',
                        () => patch({'mask': !item.mask}),
                        active: item.mask,
                      ),
                    ],
                    if (text) ...[
                      option(Icons.font_download_outlined, 'Font', 'font'),
                      option(Icons.format_bold, t('Gaya', 'Style'), 'style'),
                      option(
                        Icons.branding_watermark_outlined,
                        t('Latar', 'Badge'),
                        'badge',
                      ),
                      option(
                        Icons.format_line_spacing,
                        t('Jarak', 'Spacing'),
                        'spacing',
                      ),
                      action(
                        Icons.texture,
                        t('Tekstur', 'Texture'),
                        () => patch({'texture': !item.texture}),
                        active: item.texture,
                      ),
                      action(
                        Icons.blur_on,
                        t('Bayangan', 'Shadow'),
                        () => patch({'shadow': !item.shadow}),
                        active: item.shadow,
                      ),
                      option(
                        Icons.view_in_ar,
                        t('Teks 3D', '3D text'),
                        'depth',
                      ),
                      option(Icons.architecture, t('Kurva', 'Curve'), 'curve'),
                      option(
                        Icons.threed_rotation,
                        t('Putar 3D', '3D rotate'),
                        'tilt',
                      ),
                      option(
                        Icons.view_in_ar_outlined,
                        t('Perspektif', 'Perspective'),
                        'perspective',
                      ),
                      action(
                        Icons.gradient,
                        'Emboss',
                        () => patch({'emboss': !item.emboss}),
                        active: item.emboss,
                      ),
                      action(
                        Icons.tonality,
                        t('Bayang dalam', 'Inner shadow'),
                        () => patch({'inner': !item.inner}),
                        active: item.inner,
                      ),
                      action(
                        Icons.layers_outlined,
                        t('Bayang 3D', '3D shadow'),
                        () {
                          if (!item.cast) patch({'cast': true});
                          choose('cast');
                        },
                        active: item.cast,
                      ),
                      option(Icons.transform, t('Miring', 'Skew'), 'skew'),
                    ],
                    if (!photo && !item.filled)
                      option(
                        Icons.border_style,
                        t('Garis tepi', 'Stroke'),
                        'stroke',
                      ),
                  ],
                ],
              ),
            ),
          const Divider(height: 1),
          Row(
            children: [
              for (final (name, icon, label) in [
                ('add', Icons.add, t('Tambah', 'Add')),
                ('object', Icons.tune, t('Objek', 'Object')),
                ('shapes', Icons.category_outlined, t('Bentuk', 'Shapes')),
                (
                  'canvas',
                  Icons.dashboard_customize_outlined,
                  t('Kanvas', 'Canvas'),
                ),
                ('layers', Icons.layers_outlined, 'Layers (${layers.length})'),
              ])
                Expanded(
                  child: action(icon, label, () {
                    if (name == 'layers') {
                      if (layers.isNotEmpty) {
                        studio.manage();
                      } else {
                        studio.message(
                          t(
                            'Tambahkan objek terlebih dahulu',
                            'Add an object first',
                          ),
                        );
                      }
                      return;
                    }
                    if (name == 'object' && item == null) {
                      studio.message(
                        t(
                          'Tambahkan atau buka kunci objek',
                          'Add or unlock an object',
                        ),
                      );
                      return;
                    }
                    setState(() {
                      category = name;
                      tool = null;
                    });
                  }, active: name == tab),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Sketch extends StatefulWidget {
  const _Sketch(this.bezier, this.add);
  final bool bezier;
  final ValueChanged<CreativeLayer> add;
  @override
  State<_Sketch> createState() => _SketchState();
}

class _SketchState extends State<_Sketch> {
  final points = <Offset>[];
  void finish(Size size) {
    if (points.length < 2) return;
    final bounds = Path()..addPolygon(points, false);
    final rect = bounds.getBounds();
    final scale = rect.longestSide.clamp(
      size.shortestSide * .025,
      size.longestSide,
    );
    final middle = rect.center;
    widget.add(
      CreativeLayer(
        kind: LayerKind.line,
        bezier: widget.bezier,
        x: middle.dx / size.width,
        y: middle.dy / size.height,
        size: scale / size.shortestSide,
        stroke: (3 / scale).clamp(.003, .2),
        path: [
          for (final p in points) ...[
            (p.dx - middle.dx) / scale,
            (p.dy - middle.dy) / scale,
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (ctx, constraints) {
      final size = constraints.biggest;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: widget.bezier
            ? (d) {
                setState(() => points.add(d.localPosition));
                if (points.length == 3) finish(size);
              }
            : null,
        onPanStart: widget.bezier
            ? null
            : (d) => setState(() {
                points
                  ..clear()
                  ..add(d.localPosition);
              }),
        onPanUpdate: widget.bezier
            ? null
            : (d) {
                final point = Offset(
                  d.localPosition.dx.clamp(0, size.width),
                  d.localPosition.dy.clamp(0, size.height),
                );
                if ((point - points.last).distance >= 1) {
                  setState(() => points.add(point));
                }
              },
        onPanEnd: widget.bezier ? null : (_) => finish(size),
        child: CustomPaint(painter: _StrokePainter([...points], widget.bezier)),
      );
    },
  );
}

class _StrokePainter extends CustomPainter {
  _StrokePainter(this.points, this.bezier);
  final List<Offset> points;
  final bool bezier;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    if (bezier) {
      for (final point in points) {
        canvas.drawCircle(point, 5, paint);
      }
    }
    for (int i = 1; i < points.length; i++) {
      canvas.drawLine(points[i - 1], points[i], paint);
    }
  }

  @override
  bool shouldRepaint(_StrokePainter old) => true;
}
