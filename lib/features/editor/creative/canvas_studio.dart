import '../../../core/widgets/color_wheel.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/engine/edit_history_controller.dart';
import '../../../core/engine/creative_renderer.dart';
import '../../../core/models/creative_layer.dart';
import '../../../core/models/edit_config.dart';
import '../../../core/services/gallery_saver_service.dart';
import 'creative_tools.dart';
import 'canvas_project.dart';
part 'canvas_dock.dart';

String _t(BuildContext c, String id, String en) =>
    Localizations.localeOf(c).languageCode == 'id' ? id : en;

Future<void> openCanvas(BuildContext context) async {
  final project = await showModalBottomSheet<CanvasProject>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const CanvasSetup(),
  );
  if (project == null || !context.mounted) return;
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => ProviderScope(
        overrides: [
          editHistoryProvider.overrideWith(EditHistoryController.new),
        ],
        child: CanvasStudio(project),
      ),
    ),
  );
}

class CanvasSetup extends StatefulWidget {
  const CanvasSetup({super.key, this.current});
  final CanvasProject? current;
  @override
  State<CanvasSetup> createState() => _Setup();
}

class _Setup extends State<CanvasSetup> {
  late Future<List<CanvasProject>> recent = CanvasProject.recent();
  final w = TextEditingController(text: '1080'),
      h = TextEditingController(text: '1080');
  int background = 0;
  bool busy = false;
  final colors = [
    TextEditingController(text: 'FFFFFF'),
    TextEditingController(text: '5266EC'),
  ];
  @override
  void initState() {
    super.initState();
    final source = widget.current;
    if (source == null) return;
    w.text = source.width.toString();
    h.text = source.height.toString();
    background = source.colors.length;
    for (final (i, v) in source.colors.indexed) {
      colors[i].text = v.toRadixString(16).substring(2).toUpperCase();
    }
  }

  Future<void> removeProject(CanvasProject project) async {
    final id = Localizations.localeOf(context).languageCode == 'id';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(id ? 'Hapus proyek?' : 'Delete project?'),
        content: Text(
          id
              ? 'Desain dan salinan foto proyek ini akan dihapus. Foto asli dan hasil ekspor tetap tersimpan.'
              : 'This deletes the design and its local copies. Original photos and exports are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(id ? 'Hapus' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await project.delete();
      if (mounted) setState(() => recent = CanvasProject.recent());
    } on FileSystemException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              id ? 'Proyek gagal dihapus' : 'Could not delete project',
            ),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    for (final field in [w, h, ...colors]) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String id, String en) => _t(context, id, en);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Studio Canvas',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (widget.current == null)
                FutureBuilder(
                  future: recent,
                  builder: (context, snapshot) {
                    final projects =
                        snapshot.connectionState == ConnectionState.done
                        ? snapshot.data ?? <CanvasProject>[]
                        : <CanvasProject>[];
                    if (projects.isEmpty) return const SizedBox(height: 12);
                    return Column(
                      children: [
                        for (final (i, p) in projects.indexed)
                          ListTile(
                            leading: const Icon(Icons.history),
                            title: Text(
                              i == 0
                                  ? t(
                                      'Lanjutkan proyek terakhir',
                                      'Resume latest project',
                                    )
                                  : p.dimensions,
                            ),
                            subtitle: Text(
                              '${p.dimensions} · ${p.file.lastModifiedSync().toString().substring(0, 16)}',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: t('Hapus proyek', 'Delete project'),
                              onPressed: () => removeProject(p),
                            ),
                            onTap: () => Navigator.pop(context, p),
                          ),
                        const Divider(),
                      ],
                    );
                  },
                ),
              Text(
                widget.current == null
                    ? t('Kanvas baru', 'New canvas')
                    : t('Ukuran dan latar', 'Size and background'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final (name, x, y) in [
                    ('1:1', 1080, 1080),
                    ('4:5', 1080, 1350),
                    ('9:16', 1080, 1920),
                    ('16:9', 1920, 1080),
                  ])
                    ChoiceChip(
                      label: Text(name),
                      showCheckmark: true,
                      selected:
                          (int.tryParse(w.text) ?? 0) > 0 &&
                          (int.tryParse(w.text) ?? 0) * y ==
                              (int.tryParse(h.text) ?? 0) * x,
                      onSelected: (_) {
                        setState(() {
                          w.text = '$x';
                          h.text = '$y';
                        });
                      },
                    ),
                ],
              ),
              Row(
                spacing: 14,
                children: [
                  for (final (ctrl, label) in [
                    (w, t('Lebar', 'Width')),
                    (h, t('Tinggi', 'Height')),
                  ])
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(labelText: '$label (px)'),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 5,
                children: [
                  for (final (i, label) in [
                    t('Transparan', 'Transparent'),
                    'Solid',
                    t('Gradasi', 'Gradient'),
                  ].indexed)
                    ChoiceChip(
                      label: Text(label),
                      showCheckmark: false,
                      selected: background == i,
                      onSelected: (_) => setState(() => background = i),
                    ),
                ],
              ),
              Row(
                spacing: 12,
                children: [
                  for (final ctrl in colors.take(background))
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).dividerColor,
                            ),
                            color: Color(
                              int.parse('ff${ctrl.text}', radix: 16),
                            ),
                          ),
                        ),
                        label: Text('${colors.indexOf(ctrl) + 1}'),
                        onPressed: () async {
                          final value = await pickColor(
                            context,
                            int.parse('ff${ctrl.text}', radix: 16),
                          );
                          if (mounted && value != null) {
                            setState(
                              () => ctrl.text = value
                                  .toRadixString(16)
                                  .substring(2)
                                  .toUpperCase(),
                            );
                          }
                        },
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        setState(() => busy = true);
                        try {
                          final palette = [
                            for (final ctrl in colors.take(background))
                              if (RegExp(
                                r'^[a-fA-F0-9]{6}$',
                              ).hasMatch(ctrl.text))
                                int.parse('ff${ctrl.text}', radix: 16),
                          ];
                          if (palette.length != background) {
                            throw const FormatException();
                          }
                          final dir = await CanvasProject.root();
                          final p = CanvasProject(
                            widget.current?.directory ??
                                Directory(
                                  '${dir.path}/${DateTime.now().microsecondsSinceEpoch}',
                                ),
                            int.parse(w.text),
                            int.parse(h.text),
                            palette,
                            [],
                          );
                          if (widget.current == null) p.save([]);
                          if (context.mounted) Navigator.pop(context, p);
                        } catch (_) {
                          if (context.mounted) {
                            await showDialog<void>(
                              context: context,
                              builder: (_) => AlertDialog(
                                content: Text(
                                  t(
                                    'Periksa ukuran (64–4096 px, maksimal 12 MP), warna HEX dan penyimpanan.',
                                    'Check size (64–4096 px, up to 12 MP), HEX colors and storage.',
                                  ),
                                ),
                              ),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => busy = false);
                        }
                      },
                child: Text(
                  widget.current == null
                      ? t('Buat kanvas', 'Create canvas')
                      : t('Terapkan', 'Apply'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CanvasStudio extends ConsumerStatefulWidget {
  const CanvasStudio(this.project, {super.key});
  final CanvasProject project;
  @override
  ConsumerState<CanvasStudio> createState() => _Studio();
}

class _Studio extends ConsumerState<CanvasStudio> with WidgetsBindingObserver {
  late CanvasProject project = widget.project;
  bool? drawing;
  void draw(bool bezier) => setState(() => drawing = bezier);
  void append(CreativeLayer layer) {
    setState(() {
      drawing = null;
      selected = layers.length;
    });
    update([...layers, layer]);
  }

  void remove(int i) {
    select(i - 1);
    update([...layers]..removeAt(i));
  }

  Future<void> editText(int i) async {
    final item = layers[i];
    final value = await creativeInput(context, item.text);
    if (mounted && value != null) {
      update([...layers]..[i] = item.change({'text': value}));
    }
  }

  void applySettings(CanvasProject next) {
    setState(() => project = next);
    dirty = true;
    save();
  }

  void transparent() => applySettings(
    CanvasProject(project.directory, project.width, project.height, [], layers),
  );
  Future<void> settings() async {
    final next = await showModalBottomSheet<CanvasProject>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => CanvasSetup(current: project),
    );
    if (mounted && next != null) applySettings(next);
  }

  final photos = <String, ui.Image>{};
  Timer? debounce;
  bool busy = true, failed = false, dirty = false, saveError = false;
  int selected = -1;
  late final EditHistoryController ctrl;
  late List<CreativeLayer> layers;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ctrl = ref.read(editHistoryProvider.notifier);
    layers = project.layers;
    ref.listenManual(editHistoryProvider, (old, state) {
      if (identical(layers, state.current.layers)) return;
      layers = state.current.layers;
      dirty = true;
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 450), save);
    });
    Future.microtask(restore);
  }

  Future<void> restore() async {
    if (!mounted) return;
    ctrl.loadSession(project.directory.path, EditConfig(layers: layers));
    try {
      for (final id
          in layers.map((l) => l.photo).where((id) => id.isNotEmpty).toSet()) {
        final image = await project.decode(id);
        if (!mounted) {
          image.dispose();
          return;
        }
        photos[id] = image;
      }
      selected = layers.lastIndexWhere((l) => l.editable);
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => busy = false);
  }

  void save() {
    if (!dirty) return;
    try {
      project.save(layers);
      dirty = false;
      if (saveError) setState(() => saveError = false);
    } catch (_) {
      if (mounted) setState(() => saveError = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) save();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    debounce?.cancel();
    if (dirty) {
      try {
        project.save(layers);
      } on FileSystemException catch (e) {
        debugPrint('$e');
      }
    }
    for (final photo in photos.values) {
      photo.dispose();
    }
    super.dispose();
  }

  String t(String id, String en) => _t(context, id, en);
  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  void select(int i) => setState(() => selected = i);
  void update(List<CreativeLayer> next) =>
      ctrl.update(EditConfig(layers: List.unmodifiable(next)));
  Future<void> addPhotos() async {
    setState(() => busy = true);
    try {
      final picks = await ImagePicker().pickMultiImage();
      final added = <CreativeLayer>[];
      for (final pick in picks) {
        if (!mounted) return;
        final id = DateTime.now().microsecondsSinceEpoch.toString();
        await pick.saveTo(project.asset(id).path);
        final image = await project.decode(id);
        if (!mounted) {
          image.dispose();
          return;
        }
        photos[id] = image;
        final aspect = image.width / image.height;
        final width = project.size.width.clamp(
          0.0,
          project.size.height * aspect,
        );
        added.add(
          CreativeLayer(
            kind: LayerKind.box,
            photo: id,
            aspect: aspect,
            size: (.8 * width / project.size.shortestSide).clamp(.025, 4.0),
            x: .4 + .05 * (added.length % 5),
          ),
        );
      }
      if (mounted && added.isNotEmpty) {
        selected = layers.length + added.length - 1;
        update([...layers, ...added]);
      }
    } catch (_) {
      if (mounted) message(t('Foto gagal dibuka', 'Cannot open photo'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> export(String format) async {
    setState(() => busy = true);
    try {
      final bytes = await project.encode(layers, photos, format);
      final result = await FremGallerySaver.saveImageBytes(
        bytes: bytes,
        fileName: 'Frem-${DateTime.now().millisecondsSinceEpoch}.$format',
      );
      if (mounted) {
        message(
          result.saved
              ? t('Tersimpan di galeri', 'Saved to gallery')
              : result.localPath,
        );
      }
    } catch (_) {
      if (mounted) message(t('Ekspor gagal', 'Export failed'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> manage() async {
    final checked = <int>{};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, refresh) {
          void apply(List<CreativeLayer> next) {
            update(next);
            refresh(() {});
          }

          void patch(int i, Map<String, dynamic> values) =>
              apply([...layers]..[i] = layers[i].change(values));
          void group(int id) {
            apply([
              for (final (n, l) in layers.indexed)
                if (checked.contains(n)) l.change({'group': id}) else l,
            ]);
            checked.clear();
          }

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * .65,
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          'Layers · ${layers.length}',
                          style: Theme.of(ctx).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: t('Gabungkan', 'Group'),
                        onPressed: checked.length < 2
                            ? null
                            : () =>
                                  group(DateTime.now().microsecondsSinceEpoch),
                        icon: const Icon(Icons.group_work_outlined),
                      ),
                      IconButton(
                        tooltip: t('Pisahkan', 'Ungroup'),
                        onPressed: checked.isEmpty ? null : () => group(0),
                        icon: const Icon(Icons.layers_clear_outlined),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Expanded(
                    child: ReorderableListView.builder(
                      buildDefaultDragHandles: false,
                      itemCount: layers.length,
                      onReorder: (from, to) {
                        if (to > from) to--;
                        final list = layers.reversed.toList();
                        list.insert(to, list.removeAt(from));
                        final active = selected >= 0 && selected < layers.length
                            ? layers[selected]
                            : null;
                        checked.clear();
                        apply(list.reversed.toList());
                        if (active != null) select(layers.indexOf(active));
                      },
                      itemBuilder: (context, row) {
                        final i = layers.length - 1 - row;
                        final l = layers[i];
                        return Column(
                          key: ObjectKey(l),
                          children: [
                            Row(
                              children: [
                                ReorderableDragStartListener(
                                  index: row,
                                  child: const Padding(
                                    padding: EdgeInsets.all(10),
                                    child: Icon(Icons.drag_indicator),
                                  ),
                                ),
                                Checkbox(
                                  value: checked.contains(i),
                                  onChanged: (on) => refresh(() {
                                    if (on == true) {
                                      checked.add(i);
                                    } else {
                                      checked.remove(i);
                                    }
                                  }),
                                ),
                                Expanded(
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    selected: selected == i,
                                    title: Text(
                                      l.photo.isNotEmpty
                                          ? t('Foto', 'Photo')
                                          : l.kind == LayerKind.text
                                          ? l.text
                                          : l.kind.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: l.group == 0
                                        ? null
                                        : Text(
                                            'Group ${layers.map((o) => o.group).where((v) => v != 0).toSet().toList().indexOf(l.group) + 1}',
                                          ),
                                    onTap: () {
                                      select(i);
                                      Navigator.pop(ctx);
                                    },
                                  ),
                                ),
                                Column(
                                  children: [
                                    Row(
                                      children: [
                                        IconButton(
                                          icon: Icon(
                                            l.locked
                                                ? Icons.lock
                                                : Icons.lock_open,
                                          ),
                                          onPressed: () =>
                                              patch(i, {'locked': !l.locked}),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined),
                                          onPressed: l.locked
                                              ? null
                                              : () async {
                                                  if (l.kind ==
                                                      LayerKind.text) {
                                                    await editText(i);
                                                    if (ctx.mounted) {
                                                      refresh(() {});
                                                    }
                                                  } else {
                                                    if (l.hidden) {
                                                      patch(i, {
                                                        'hidden': false,
                                                      });
                                                    }
                                                    select(i);
                                                    Navigator.pop(ctx);
                                                  }
                                                },
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        IconButton(
                                          icon: Icon(
                                            l.hidden
                                                ? Icons.visibility_off
                                                : Icons.visibility_outlined,
                                          ),
                                          onPressed: () =>
                                              patch(i, {'hidden': !l.hidden}),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                          onPressed: l.locked
                                              ? null
                                              : () {
                                                  checked.clear();
                                                  remove(i);
                                                  if (layers.isEmpty) {
                                                    Navigator.pop(ctx);
                                                  } else {
                                                    refresh(() {});
                                                  }
                                                },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (!l.locked)
                              DropdownButton<LayerBlend>(
                                value: l.blend,
                                isDense: true,
                                items: [
                                  for (final mode in LayerBlend.values)
                                    DropdownMenuItem(
                                      value: mode,
                                      child: Text(mode.name),
                                    ),
                                ],
                                onChanged: (v) {
                                  if (v != null) patch(i, {'blend': v.name});
                                },
                              ),
                            const Divider(),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(editHistoryProvider);
    final i =
        selected >= 0 && selected < layers.length && layers[selected].editable
        ? selected
        : layers.lastIndexWhere((l) => l.editable);
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            project.dimensions,
            style: Theme.of(context).textTheme.labelSmall,
          ),
          actions: [
            IconButton(
              onPressed: !busy && history.canUndo ? ctrl.undo : null,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              onPressed: !busy && history.canRedo ? ctrl.redo : null,
              icon: const Icon(Icons.redo),
            ),
            if (!busy && !failed)
              PopupMenuButton<String>(
                icon: const Icon(Icons.download_outlined),
                onSelected: export,
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'png', child: Text('PNG')),
                  PopupMenuItem(
                    value: 'jpg',
                    child: Text(
                      t('JPEG · latar putih', 'JPEG · white background'),
                    ),
                  ),
                  const PopupMenuItem(value: 'webp', child: Text('WebP')),
                ],
              ),
          ],
        ),
        body: busy
            ? const Center(child: CircularProgressIndicator())
            : failed
            ? Center(
                child: Text(
                  t('Foto proyek tidak ditemukan', 'Project photo unavailable'),
                ),
              )
            : SafeArea(
                child: Column(
                  children: [
                    if (saveError)
                      TextButton(
                        onPressed: save,
                        child: Text(
                          t(
                            'Gagal menyimpan · Coba lagi',
                            'Save failed · Retry',
                          ),
                        ),
                      ),
                    Expanded(
                      child: ColoredBox(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: AspectRatio(
                              aspectRatio: project.size.aspectRatio,
                              child: ClipRect(
                                child: CustomPaint(
                                  painter: CanvasBackground(
                                    project.colors,
                                    preview: true,
                                  ),
                                  child: drawing != null
                                      ? Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            CustomPaint(
                                              painter: CreativePainter(
                                                layers,
                                                photos: photos,
                                              ),
                                            ),
                                            _Sketch(drawing!, append),
                                          ],
                                        )
                                      : CreativeOverlay(
                                          selected: i,
                                          select: select,
                                          photos: photos,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (drawing != null)
                      ListTile(
                        title: Text(
                          drawing!
                              ? t(
                                  'Ketuk titik awal, kontrol, dan akhir',
                                  'Tap start, control and end points',
                                )
                              : t('Geser untuk menggambar', 'Drag to draw'),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => drawing = null),
                        ),
                      )
                    else
                      _CanvasDock(studio: this, index: i),
                  ],
                ),
              ),
      ),
    );
  }
}
