import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/edit_config.dart';

/// High-smoothness edge-aware subject segmentation & interactive brush matte engine.
///
/// Operates at `320x320` (~100 KB matte) using RGB-guided joint bilateral edge
/// snapping, adaptive background-color fringe pruning (defringe), and separable
/// Gaussian feathering — eliminating colored halos around hair, ears, and collars.
abstract final class SubjectMaskEngine {
  static const int maskSize = 320;

  /// Generates a smooth continuous single-channel matte (`0..255`, length `192*192`)
  /// from `192x192` RGBA proxy bytes.
  static Uint8List computeBaseMatte(Uint8List rgba) {
    const w = maskSize;
    const h = maskSize;
    final matte = Float32List(w * h)..fillRange(0, w * h, 1.0);
    if (rgba.length < w * h * 4) {
      return Uint8List(w * h)..fillRange(0, w * h, 255);
    }

    // 1. Sample 4 border clusters (top-left, top-right, left-mid, right-mid)
    //    so slightly uneven studio/outdoor backgrounds segment cleanly.
    final seeds = <List<double>>[];
    void addAvgCluster(int x0, int y0, int x1, int y1) {
      double r = 0, g = 0, b = 0;
      var n = 0;
      for (var y = y0; y <= y1; y++) {
        for (var x = x0; x <= x1; x++) {
          final o = (y * w + x) * 4;
          r += rgba[o];
          g += rgba[o + 1];
          b += rgba[o + 2];
          n++;
        }
      }
      if (n > 0) seeds.add([r / n, g / n, b / n]);
    }

    addAvgCluster(0, 0, w ~/ 3, 4);
    addAvgCluster(w * 2 ~/ 3, 0, w - 1, 4);
    addAvgCluster(0, h ~/ 4, 4, h * 3 ~/ 4);
    addAvgCluster(w - 5, h ~/ 4, w - 1, h * 3 ~/ 4);

    double minClusterDist(int r, int g, int b) {
      var best = 1e9;
      for (final s in seeds) {
        final dr = r - s[0];
        final dg = g - s[1];
        final db = b - s[2];
        final d = math.sqrt(dr * dr + dg * dg + db * db);
        if (d < best) best = d;
      }
      return best;
    }

    // Estimate border spread for adaptive thresholds
    double spreadSum = 0;
    var spreadCount = 0;
    for (var y = 0; y < h; y += 3) {
      for (final x in [1, w - 2]) {
        final o = (y * w + x) * 4;
        spreadSum += minClusterDist(rgba[o], rgba[o + 1], rgba[o + 2]);
        spreadCount++;
      }
    }
    final avgSpread = spreadSum / math.max(1, spreadCount);
    final bgHardThreshold = (avgSpread * 1.45 + 36.0).clamp(38.0, 98.0);
    final stepThreshold = (avgSpread * 0.90 + 22.0).clamp(24.0, 56.0);

    // 2. Border-seeded BFS with soft boundary probability ramp
    final visited = Uint8List(w * h);
    final queue = Queue<int>();

    void trySeed(int x, int y) {
      final idx = y * w + x;
      if (visited[idx] != 0) return;
      final o = idx * 4;
      final d = minClusterDist(rgba[o], rgba[o + 1], rgba[o + 2]);
      if (d <= bgHardThreshold * 1.25) {
        visited[idx] = 1;
        matte[idx] = 0.0;
        queue.add(idx);
      }
    }

    for (var x = 0; x < w; x++) {
      trySeed(x, 0);
      trySeed(x, h - 1);
    }
    for (var y = 0; y < h; y++) {
      trySeed(0, y);
      trySeed(w - 1, y);
    }

    const dxList = [-1, 1, 0, 0];
    const dyList = [0, 0, -1, 1];
    while (queue.isNotEmpty) {
      final cur = queue.removeFirst();
      final cx = cur % w;
      final cy = cur ~/ w;
      final co = cur * 4;
      final cr = rgba[co];
      final cg = rgba[co + 1];
      final cb = rgba[co + 2];

      for (var k = 0; k < 4; k++) {
        final nx = cx + dxList[k];
        final ny = cy + dyList[k];
        if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
        final nIdx = ny * w + nx;
        if (visited[nIdx] != 0) continue;

        final no = nIdx * 4;
        final nr = rgba[no];
        final ng = rgba[no + 1];
        final nb = rgba[no + 2];

        final dBg = minClusterDist(nr, ng, nb);
        final dStep = math.sqrt(
          (nr - cr) * (nr - cr) +
              (ng - cg) * (ng - cg) +
              (nb - cb) * (nb - cb),
        );

        if (dBg <= bgHardThreshold && dStep <= stepThreshold) {
          visited[nIdx] = 1;
          // Soft ramp near threshold instead of abrupt binary step
          final softAlpha = ((dBg - bgHardThreshold * 0.72) /
                  math.max(1.0, bgHardThreshold * 0.45))
              .clamp(0.0, 1.0);
          matte[nIdx] = softAlpha * 0.25;
          queue.add(nIdx);
        }
      }
    }

    // Fallback center prior if foreground area is degenerate
    var fgCount = 0;
    for (var i = 0; i < matte.length; i++) {
      if (matte[i] > 0.5) fgCount++;
    }
    final fgRatio = fgCount / (w * h);
    if (fgRatio < 0.08 || fgRatio > 0.90) {
      for (var y = 0; y < h; y++) {
        final ny = y / (h - 1);
        for (var x = 0; x < w; x++) {
          final nx = x / (w - 1);
          final dx = (nx - 0.5) * 1.42;
          final dy = (ny - 0.52) * 0.96;
          final dist = math.sqrt(dx * dx + dy * dy);
          final t = ((dist - 0.34) / 0.18).clamp(0.0, 1.0);
          matte[y * w + x] = 1.0 - t * t * (3.0 - 2.0 * t);
        }
      }
    }

    // 3. RGB Color-Guided Edge-Aware Refinement (hugs hair & shirt boundaries cleanly)
    final guided = _jointBilateralRefineRgb(matte, rgba, w, h);

    // 4. Adaptive fringe color pruning + gentle Gaussian anti-aliasing
    final defringed = _pruneBackgroundColorFringe(guided, rgba, w, h);
    final smooth = _gaussianSmoothSeparable(defringed, w, h);

    final out = Uint8List(w * h);
    for (var i = 0; i < out.length; i++) {
      out[i] = (smooth[i].clamp(0.0, 1.0) * 255.0).round();
    }
    return out;
  }

  /// Refines a raw ML Kit Selfie Segmentation matte (`320x320`) against the actual
  /// RGB proxy pixels to eliminate colored backdrop halos (e.g. red/green studio walls)
  /// around hair, ears, and shirt collars while preserving crisp portrait edges.
  static Uint8List refineMlKitMatte(Uint8List rawMatte, Uint8List rgba) {
    const w = maskSize;
    const h = maskSize;
    if (rawMatte.length < w * h || rgba.length < w * h * 4) return rawMatte;

    final fMatte = Float32List(w * h);
    for (var i = 0; i < w * h; i++) {
      fMatte[i] = rawMatte[i] / 255.0;
    }

    // 1. Prune background-colored fringe pixels FIRST so red/green backdrop spill
    //    never bleeds outward during bilateral edge-snapping!
    final defringed = _pruneBackgroundColorFringe(fMatte, rgba, w, h);

    // 2. RGB-guided joint bilateral snap to real hair/clothing boundaries
    final guided = _jointBilateralRefineRgb(defringed, rgba, w, h);

    // 3. Light 3-tap anti-alias pass so edges are silky smooth without losing hair detail
    final smooth = _lightAntiAlias3Tap(guided, w, h);

    final out = Uint8List(w * h);
    for (var i = 0; i < w * h; i++) {
      out[i] = (smooth[i].clamp(0.0, 1.0) * 255.0).round();
    }
    return out;
  }

  /// Applies manual `Pulihkan Area` / erase brush strokes onto a copy of [baseMatte].
  static Uint8List applyBrushStrokes(
    Uint8List baseMatte,
    List<MaskBrushStroke> strokes,
  ) {
    final result = Uint8List.fromList(baseMatte);
    if (strokes.isEmpty) return result;
    const w = maskSize;
    const h = maskSize;

    for (final s in strokes) {
      final cx = s.x * (w - 1);
      final cy = s.y * (h - 1);
      final rPx = (s.radius * w).clamp(4.0, 48.0);
      final r2 = rPx * rPx;
      final minX = math.max(0, (cx - rPx).floor());
      final maxX = math.min(w - 1, (cx + rPx).ceil());
      final minY = math.max(0, (cy - rPx).floor());
      final maxY = math.min(h - 1, (cy + rPx).ceil());

      for (var y = minY; y <= maxY; y++) {
        for (var x = minX; x <= maxX; x++) {
          final dx = x - cx;
          final dy = y - cy;
          final d2 = dx * dx + dy * dy;
          if (d2 > r2) continue;
          final norm = math.sqrt(d2) / rPx;
          // Smooth radial brush falloff
          final falloff = (1.0 - norm * norm);
          final strength = (falloff * 1.4).clamp(0.0, 1.0);
          final idx = y * w + x;
          final cur = result[idx] / 255.0;
          final target = s.restore ? 1.0 : 0.0;
          final blended = cur + (target - cur) * strength;
          result[idx] = (blended * 255.0).round().clamp(0, 255);
        }
      }
    }
    return result;
  }

  /// Converts a single-channel `192x192` matte into a GPU-ready [ui.Image].
  static Future<ui.Image> matteToUiImage(Uint8List matte) {
    const w = maskSize;
    const h = maskSize;
    final rgba = Uint8List(w * h * 4);
    for (var i = 0; i < w * h; i++) {
      final v = matte[i];
      final o = i * 4;
      rgba[o] = v;
      rgba[o + 1] = v;
      rgba[o + 2] = v;
      rgba[o + 3] = 255;
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      w,
      h,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  /// Bilinear sample of [matte] at normalized `(u, v)` in `0.0..1.0` for full-res export.
  static double sampleBilinear(Uint8List matte, double u, double v) {
    const w = maskSize;
    const h = maskSize;
    final fx = (u.clamp(0.0, 1.0)) * (w - 1);
    final fy = (v.clamp(0.0, 1.0)) * (h - 1);
    final x0 = fx.floor().clamp(0, w - 1);
    final y0 = fy.floor().clamp(0, h - 1);
    final x1 = math.min(w - 1, x0 + 1);
    final y1 = math.min(h - 1, y0 + 1);
    final tx = fx - x0;
    final ty = fy - y0;

    final c00 = matte[y0 * w + x0] / 255.0;
    final c10 = matte[y0 * w + x1] / 255.0;
    final c01 = matte[y1 * w + x0] / 255.0;
    final c11 = matte[y1 * w + x1] / 255.0;
    final top = c00 + (c10 - c00) * tx;
    final bot = c01 + (c11 - c01) * tx;
    return top + (bot - top) * ty;
  }

  /// RGB Color-Guided Joint Bilateral Filter: snaps mask transitions cleanly
  /// onto true 3-channel RGB boundaries (separating e.g. bright red backdrop
  /// from dark hair & white collars far better than grayscale luminance alone).
  static Float32List _jointBilateralRefineRgb(
    Float32List matte,
    Uint8List rgba,
    int w,
    int h,
  ) {
    final dst = Float32List(w * h);
    const invTwoSigmaRgb2 = 1.0 / (2.0 * 32.0 * 32.0);

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final idx = y * w + x;
        final centerM = matte[idx];
        // Fast skip deep solid interior / deep solid background (saves >80% CPU!)
        if (centerM < 0.015 || centerM > 0.985) {
          var isBorder = false;
          if (x > 2 && x < w - 3 && y > 2 && y < h - 3) {
            if ((matte[idx - 2] - centerM).abs() > 0.05 ||
                (matte[idx + 2] - centerM).abs() > 0.05 ||
                (matte[idx - 2 * w] - centerM).abs() > 0.05 ||
                (matte[idx + 2 * w] - centerM).abs() > 0.05) {
              isBorder = true;
            }
          }
          if (!isBorder) {
            dst[idx] = centerM;
            continue;
          }
        }

        final co = idx * 4;
        final cr = rgba[co].toDouble();
        final cg = rgba[co + 1].toDouble();
        final cb = rgba[co + 2].toDouble();
        var sumW = 0.0;
        var sumV = 0.0;

        for (var dy = -2; dy <= 2; dy++) {
          final ny = y + dy;
          if (ny < 0 || ny >= h) continue;
          for (var dx = -2; dx <= 2; dx++) {
            final nx = x + dx;
            if (nx < 0 || nx >= w) continue;
            final nIdx = ny * w + nx;
            final no = nIdx * 4;
            final dr = rgba[no] - cr;
            final dg = rgba[no + 1] - cg;
            final db = rgba[no + 2] - cb;
            final dist2 = dr * dr + dg * dg + db * db;
            final spatialW = 1.0 / (1.0 + (dx * dx + dy * dy) * 0.35);
            final rangeW = math.exp(-dist2 * invTwoSigmaRgb2);
            final weight = spatialW * rangeW;
            sumW += weight;
            sumV += matte[nIdx] * weight;
          }
        }
        dst[idx] = sumW > 0 ? (sumV / sumW) : centerM;
      }
    }
    return dst;
  }

  /// Suppresses colored background halo on boundary transition pixels by comparing
  /// each rim pixel's RGB color against nearby confident background vs foreground pixels
  /// (with wide 6px probe radius so thick 3-6px ML Kit studio backdrop halos are caught cleanly).
  static Float32List _pruneBackgroundColorFringe(
    Float32List matte,
    Uint8List rgba,
    int w,
    int h,
  ) {
    final dst = Float32List.fromList(matte);

    for (var y = 6; y < h - 6; y++) {
      for (var x = 6; x < w - 6; x++) {
        final idx = y * w + x;
        final m = matte[idx];
        // Also inspect outer 2px of hard foreground boundary in case ML Kit over-expanded onto backdrop
        var checkPixel = m > 0.02 && m < 0.96;
        if (!checkPixel && m >= 0.96) {
          if (matte[idx - 2] < 0.7 ||
              matte[idx + 2] < 0.7 ||
              matte[idx - 2 * w] < 0.7 ||
              matte[idx + 2 * w] < 0.7) {
            checkPixel = true;
          }
        }
        if (!checkPixel) continue;

        double bgR = 0, bgG = 0, bgB = 0;
        int bgCnt = 0;
        double fgR = 0, fgG = 0, fgB = 0;
        int fgCnt = 0;

        for (final dy in const [-6, -3, 0, 3, 6]) {
          for (final dx in const [-6, -3, 0, 3, 6]) {
            if (dx == 0 && dy == 0) continue;
            final nIdx = (y + dy) * w + (x + dx);
            final nm = matte[nIdx];
            final no = nIdx * 4;
            if (nm < 0.08) {
              bgR += rgba[no];
              bgG += rgba[no + 1];
              bgB += rgba[no + 2];
              bgCnt++;
            } else if (nm > 0.92) {
              fgR += rgba[no];
              fgG += rgba[no + 1];
              fgB += rgba[no + 2];
              fgCnt++;
            }
          }
        }

        if (bgCnt == 0 || fgCnt == 0) continue;
        bgR /= bgCnt;
        bgG /= bgCnt;
        bgB /= bgCnt;
        fgR /= fgCnt;
        fgG /= fgCnt;
        fgB /= fgCnt;

        final sep2 = (fgR - bgR) * (fgR - bgR) +
            (fgG - bgG) * (fgG - bgG) +
            (fgB - bgB) * (fgB - bgB);
        if (sep2 < 900.0) continue; // Similar fg & bg color -> leave untouched

        final co = idx * 4;
        final pr = rgba[co].toDouble();
        final pg = rgba[co + 1].toDouble();
        final pb = rgba[co + 2].toDouble();

        // Linear projection of pixel color onto the [bg -> fg] segment
        final vx = fgR - bgR;
        final vy = fgG - bgG;
        final vz = fgB - bgB;
        final proj = (((pr - bgR) * vx + (pg - bgG) * vy + (pb - bgB) * vz) /
                sep2)
            .clamp(0.0, 1.0);

        // If color closely matches background (red/green halo spill), cut alpha cleanly down
        if (proj < 0.35) {
          final cleanAlpha = (proj / 0.35).clamp(0.0, 1.0) * 0.18;
          dst[idx] = math.min(m, cleanAlpha);
        } else if (m < 0.96) {
          // Blend ML Kit matte with color-projected alpha for razor-smooth sub-pixel hair edge
          dst[idx] = (m * 0.35 + proj * 0.65).clamp(0.0, 1.0);
        }
      }
    }
    return dst;
  }

  static Float32List _lightAntiAlias3Tap(Float32List src, int w, int h) {
    final tmp = Float32List(w * h);
    final dst = Float32List(w * h);
    for (var y = 0; y < h; y++) {
      final row = y * w;
      for (var x = 0; x < w; x++) {
        final xl = x > 0 ? x - 1 : 0;
        final xr = x < w - 1 ? x + 1 : w - 1;
        tmp[row + x] = (src[row + xl] + src[row + x] * 2.0 + src[row + xr]) * 0.25;
      }
    }
    for (var y = 0; y < h; y++) {
      final yt = y > 0 ? y - 1 : 0;
      final yb = y < h - 1 ? y + 1 : h - 1;
      for (var x = 0; x < w; x++) {
        dst[y * w + x] =
            (tmp[yt * w + x] + tmp[y * w + x] * 2.0 + tmp[yb * w + x]) * 0.25;
      }
    }
    return dst;
  }

  /// Fast 5-tap separable Gaussian blur `[1, 4, 6, 4, 1] / 16` (horizontal + vertical).
  static Float32List _gaussianSmoothSeparable(
    Float32List src,
    int w,
    int h,
  ) {
    const k = [0.0625, 0.25, 0.375, 0.25, 0.0625];
    final tmp = Float32List(w * h);
    final dst = Float32List(w * h);

    for (var y = 0; y < h; y++) {
      final row = y * w;
      for (var x = 0; x < w; x++) {
        var acc = 0.0;
        for (var d = -2; d <= 2; d++) {
          final nx = (x + d).clamp(0, w - 1);
          acc += src[row + nx] * k[d + 2];
        }
        tmp[row + x] = acc;
      }
    }

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var acc = 0.0;
        for (var d = -2; d <= 2; d++) {
          final ny = (y + d).clamp(0, h - 1);
          acc += tmp[ny * w + x] * k[d + 2];
        }
        dst[y * w + x] = acc;
      }
    }
    return dst;
  }
}
