import 'dart:async';
import 'dart:io';
import 'dart:ui' show FrameTiming;
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/photo_proxy_loader.dart';
import 'android_gallery.dart';
import 'photo_library_provider.dart';

enum PreviewBudget {
  full(1080, 192, 120, 1),
  balanced(720, 144, 200, 2),
  light(540, 96, 320, 4);

  const PreviewBudget(this.edge, this.histogramEdge, this.delayMs, this.stride);
  final int edge, histogramEdge, delayMs, stride;
}

/// Lower quality quickly, but require four quiet windows per recovery step.
class FramePolicy {
  FramePolicy({this.lowRam = false, bool compact = false})
    : _level = compact || lowRam ? 1 : 0;

  final bool lowRam;
  int _level, _floor = 0, _frames = 0, _slow = 0, _stable = 0;
  PreviewBudget get budget => PreviewBudget.values[_level];

  void _setLevel(int level) {
    _level = level;
    _frames = _slow = _stable = 0;
  }

  void pressure() => _setLevel(2);

  void environment({
    bool lowMemory = false,
    bool powerSave = false,
    int thermal = 0,
  }) {
    _floor = lowMemory || thermal >= 3
        ? 2
        : powerSave || thermal >= 2
        ? 1
        : 0;
    if (_floor > _level) _setLevel(_floor);
  }

  void frame(int micros) {
    if (micros > 20000) _slow++;
    if (++_frames < 30) return;
    final floor = math.max(_floor, lowRam ? 1 : 0);
    if (_slow >= 8) {
      _setLevel(math.min(2, _level + 1));
    } else {
      _stable = _level > floor && _slow <= 1 ? _stable + 1 : 0;
      if (_stable >= 4 && _level > floor) _setLevel(_level - 1);
    }
    _frames = _slow = 0;
  }
}

final adaptivePerformanceProvider = ChangeNotifierProvider.autoDispose(
  (ref) => AdaptivePerformance(ref.watch(photoProxyLoaderProvider)),
);

class AdaptivePerformance extends ChangeNotifier with WidgetsBindingObserver {
  AdaptivePerformance(this.loader)
    : policy = FramePolicy(
        lowRam: loader.maxPreviewEdgePx <= 720,
        compact: loader.previewEdge <= 720,
      ) {
    if (loader.previewEdge <= 540) policy.pressure();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addTimingsCallback(_timings);
    _resume();
  }

  final PhotoProxyLoader loader;
  final FramePolicy policy;
  PreviewBudget get budget => policy.budget;
  Timer? _timer;
  int _epoch = 0;
  bool _active = false;

  void _resume() {
    if (_active) return;
    _active = true;
    if (Platform.isAndroid) _poll(_epoch);
  }

  Future<void> _poll(int epoch) async {
    final flags = await AndroidGallery.performance();
    if (epoch != _epoch) return;
    final before = budget;
    policy.environment(
      lowMemory: flags?['lowMemory'] == true,
      powerSave: flags?['powerSave'] == true,
      thermal: flags?['thermal'] as int? ?? 0,
    );
    _apply(before);
    _timer = Timer(const Duration(seconds: 10), () => _poll(epoch));
  }

  void _apply(PreviewBudget before) {
    if (budget == before) return;
    loader.setPreviewLimit(budget.edge);
    notifyListeners();
  }

  void _timings(List<FrameTiming> timings) {
    if (!_active) return;
    final before = budget;
    for (final t in timings) {
      policy.frame(
        math.max(
          t.buildDuration.inMicroseconds,
          t.rasterDuration.inMicroseconds,
        ),
      );
    }
    _apply(before);
  }

  @override
  void didHaveMemoryPressure() {
    final before = budget;
    policy.pressure();
    _apply(before);
  }

  void _pause() {
    _active = false;
    _epoch++;
    _timer?.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resume();
    } else {
      _pause();
    }
  }

  @override
  void dispose() {
    _pause();
    WidgetsBinding.instance.removeTimingsCallback(_timings);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
