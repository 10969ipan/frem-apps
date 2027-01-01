import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

final collageProjectsProvider =
    StateNotifierProvider<CollageProjects, List<CollageProject>>(
      (ref) => CollageProjects(getApplicationSupportDirectory),
    );

enum CollageLayout { splitVertical, splitHorizontal, threeGrid, fourGrid }

enum CollageRatio {
  square('1:1', 1.0, 1600, 1600),
  portrait45('4:5', 4 / 5, 1440, 1800),
  portrait34('3:4', 3 / 4, 1440, 1920),
  landscape169('16:9', 16 / 9, 1920, 1080);

  const CollageRatio(this.label, this.aspect, this.outW, this.outH);
  final String label;
  final double aspect;
  final int outW;
  final int outH;
}

class CollageProject {
  CollageProject({
    required this.id,
    required this.updatedAt,
    required List<String?> slots,
    required this.layout,
    required this.ratio,
    required this.spacing,
    required this.radius,
    required this.color,
  }) : slots = List.unmodifiable(slots) {
    if (!RegExp(r'^[0-9]+$').hasMatch(id) || slots.length != 4) {
      throw const FormatException();
    }
  }
  final String id;
  final DateTime updatedAt;
  final List<String?> slots;
  final CollageLayout layout;
  final CollageRatio ratio;
  final double spacing, radius;
  final int color;

  Map<String, dynamic> encode(List<String?> files) => {
    'time': updatedAt.millisecondsSinceEpoch,
    'slots': files,
    'layout': layout.name,
    'ratio': ratio.name,
    'spacing': spacing,
    'radius': radius,
    'color': color,
  };
  factory CollageProject.read(Directory dir, Map<String, dynamic> data) {
    final paths = (data['slots'] as List).cast<String?>().map((name) {
      if (name == null) return null;
      if (!RegExp(r'^[0-9]+_[0-3]\.img$').hasMatch(name)) {
        throw const FormatException();
      }
      return '${dir.path}/$name';
    }).toList();
    return CollageProject(
      id: dir.uri.pathSegments.where((s) => s.isNotEmpty).last,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(data['time']),
      slots: paths,
      layout: CollageLayout.values.byName(data['layout']),
      ratio: CollageRatio.values.byName(data['ratio']),
      spacing: (data['spacing'] as num).toDouble(),
      radius: (data['radius'] as num).toDouble(),
      color: data['color'],
    );
  }
}

class CollageProjects extends StateNotifier<List<CollageProject>> {
  CollageProjects(this.directory) : super([]) {
    _queue = _load();
  }
  final Future<Directory> Function() directory;
  late Future<void> _queue;
  Future<void> get ready => _queue;
  final _copies = <String, String>{};
  Future<Directory> _root() async =>
      Directory('${(await directory()).path}/collages');
  Future<void> _load() async {
    final items = <CollageProject>[];
    try {
      final root = await _root();
      if (!await root.exists()) return;
      await for (final dir in root.list(followLinks: false)) {
        if (dir is! Directory) continue;
        try {
          items.add(
            CollageProject.read(
              dir,
              jsonDecode(await File('${dir.path}/project.json').readAsString()),
            ),
          );
        } catch (_) {
          continue;
        }
      }
    } catch (_) {
      return;
    }
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    if (mounted) state = items;
  }

  Future<void> _enqueue(Future<void> Function() op) {
    final task = _queue.then((_) => op());
    _queue = task.catchError((Object _) {});
    return task;
  }

  Future<void> save(CollageProject project) => _enqueue(() async {
    final id = project.id;
    final dir = await Directory(
      '${(await _root()).path}/$id',
    ).create(recursive: true);
    final files = <String?>[];
    final stamp = DateTime.now().microsecondsSinceEpoch;
    for (final path in project.slots) {
      if (path == null) {
        files.add(null);
        continue;
      }
      final key = '$id:$path';
      var name = path.startsWith('${dir.path}/')
          ? File(path).uri.pathSegments.last
          : _copies[key];
      if (name == null || !await File('${dir.path}/$name').exists()) {
        name = '${stamp}_${files.length}.img';
        await File(path).copy('${dir.path}/$name');
        _copies[key] = name;
      }
      files.add(name);
    }
    final data = project.encode(files);
    final saved = CollageProject.read(dir, data);
    final temp = File('${dir.path}/project.tmp');
    await temp.writeAsString(jsonEncode(data), flush: true);
    await temp.rename('${dir.path}/project.json');
    if (mounted) state = [saved, ...state.where((p) => p.id != id)];
    // Retire replaced sources only after publishing the new project.
    await for (final file in dir.list(followLinks: false)) {
      if (file is File &&
          file.path.endsWith('.img') &&
          !files.contains(file.uri.pathSegments.last)) {
        try {
          await file.delete();
        } on FileSystemException {
          continue;
        }
      }
    }
  });

  Future<void> remove(String id) => _enqueue(() async {
    if (!RegExp(r'^[0-9]+$').hasMatch(id)) throw const FormatException();
    final dir = Directory('${(await _root()).path}/$id');
    if (await dir.exists()) await dir.delete(recursive: true);
    _copies.removeWhere((key, _) => key.startsWith('$id:'));
    if (mounted) state = state.where((p) => p.id != id).toList();
  });
}
