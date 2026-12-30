import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/edit_config.dart';

/// Aspect-preserving high-resolution single-channel subject alpha matte (`0..255`).
///
/// Storing the matte at native aspect ratio (up to `640px` long edge, ~230–307 KB)
/// avoids squishing non-square portrait/landscape photos and eliminates blocky
/// staircase edges on both live GPU preview and full-resolution export.
class SubjectMatte {
  const SubjectMatte({
    required this.width,
    required this.height,
    required this.data,
  });

  final int width;
  final int height;
  final Uint8List data;

  /// Smooth Hermite-bilinear sample at normalized `(u, v)` in `0.0..1.0`.
  /// Using a gentle cubic ease prevents diagonal stairstepping on large exports.
  double sampleSmooth(double u, double v) {
    if (width <= 1 || height <= 1 || data.length < width * height) {
      return 1.0;
    }
    final fx = u.clamp(0.0, 1.0) * (width - 1);
    final fy = v.clamp(0.0, 1.0) * (height - 1);
    final x0 = fx.floor().clamp(0, width - 1);
    final y0 = fy.floor().clamp(0, height - 1);
    final x1 = math.min(width - 1, x0 + 1);
    final y1 = math.min(height - 1, y0 + 1);
    var tx = fx - x0;
    var ty = fy - y0;
    tx = tx * tx * (3.0 - 2.0 * tx);
    ty = ty * ty * (3.0 - 2.0 * ty);

    final row0 = y0 * width;
    final row1 = y1 * width;
    final c00 = data[row0 + x0] / 255.0;
    final c10 = data[row0 + x1] / 255.0;
    final c01 = data[row1 + x0] / 255.0;
    final c11 = data[row1 + x1] / 255.0;
    final top = c00 + (c10 - c00) * tx;
    final bot = c01 + (c11 - c01) * tx;
    return top + (bot - top) * ty;
  }

  SubjectMatte copyWithData(Uint8List nextData) => SubjectMatte(
        width: width,
        height: height,
        data: nextData,
      );
}

/// Tiny bounded LRU cache (max 2 mattes, ~600 KB RAM) so `FremExportPipeline`
/// reuses the EXACT high-resolution refined ML Kit matte shown in the live editor
/// instead of falling back to a coarse square approximation.
abstract final class FremSubjectMatteCache {
  static const int _maxEntries = 2;
  static final LinkedHashMap<String, SubjectMatte> _cache =
      LinkedHashMap<String, SubjectMatte>();

  static void put(String photoId, SubjectMatte matte) {
    _cache.remove(photoId);
    _cache[photoId] = matte;
    while (_cache.length > _maxEntries) {
      _cache.remove(_cache.keys.first);
    }
  }

  static SubjectMatte? get(String photoId) => _cache[photoId];

  static void remove(String photoId) => _cache.remove(photoId);

  static void clear() => _cache.clear();
}

/// High-precision **Color-Guided Filter** subject segmentation & matte engine.
///
/// Pipeline (fast $O(N)$ per pixel, safe on 2–4 GB RAM entry-level phones):
/// 1. Aspect-preserving high-res matte up to `640px` long edge (zero squishing!)
/// 2. Conservative background-spill pruning (removes colored studio halos
///    without chewing into dark hair or white shirt collars)
/// 3. Exact $O(N)$ He et al. **3-channel RGB Guided Filter** (`r = 3`, `eps = 0.0012`)
///    snapping alpha tightly onto real sub-pixel hair, ear, and fabric edges —
///    eliminating BOTH pixelation AND blurry mush!
/// 4. Subtle alpha contrast tightening removing faint background haze while
///    preserving silky natural anti-aliased edge transitions.
abstract final class SubjectMaskEngine {
  static const int maskSize = 320;
  static const int maxMaskEdge = 640;

  /// Computes aspect-preserving matte dimensions capped at [maxEdge].
  static (int width, int height) computeMatteDimensions(
    int srcWidth,
    int srcHeight, {
    int maxEdge = maxMaskEdge,
  }) {
    final safeW = math.max(16, srcWidth);
    final safeH = math.max(16, srcHeight);
    final longest = math.max(safeW, safeH);
    if (longest <= maxEdge) return (safeW, safeH);
    final scale = maxEdge / longest;
    return (
      math.max(16, (safeW * scale).round()),
      math.max(16, (safeH * scale).round()),
    );
  }

  /// Generates a smooth aspect-preserving [SubjectMatte] from an RGBA proxy
  /// of dimensions `[width] × [height]`.
  static SubjectMatte computeBaseMatteWithSize(
    Uint8List rgba,
    int width,
    int height,
  ) {
    final w = width;
    final h = height;
    final nPix = w * h;
    final matte = Float32List(nPix)..fillRange(0, nPix, 1.0);
    if (rgba.length < nPix * 4 || w < 16 || h < 16) {
      return SubjectMatte(
        width: w,
        height: h,
        data: Uint8List(nPix)..fillRange(0, nPix, 255),
      );
    }

    // 1. Sample 4 border color clusters so uneven walls/outdoors segment cleanly
    final seeds = <List<double>>[];
    void addAvgCluster(int x0, int y0, int x1, int y1) {
      double r = 0, g = 0, b = 0;
      var n = 0;
      for (var y = y0; y <= y1; y++) {
        final row = y * w;
        for (var x = x0; x <= x1; x++) {
          final o = (row + x) * 4;
          r += rgba[o];
          g += rgba[o + 1];
          b += rgba[o + 2];
          n++;
        }
      }
      if (n > 0) seeds.add([r / n, g / n, b / n]);
    }

    final borderBand = math.max(3, (math.min(w, h) * 0.02).round());
    addAvgCluster(0, 0, w ~/ 3, borderBand);
    addAvgCluster(w * 2 ~/ 3, 0, w - 1, borderBand);
    addAvgCluster(0, h ~/ 4, borderBand, h * 3 ~/ 4);
    addAvgCluster(w - 1 - borderBand, h ~/ 4, w - 1, h * 3 ~/ 4);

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

    double spreadSum = 0;
    var spreadCount = 0;
    final yStep = math.max(2, h ~/ 80);
    for (var y = 0; y < h; y += yStep) {
      for (final x in [1, w - 2]) {
        final o = (y * w + x) * 4;
        spreadSum += minClusterDist(rgba[o], rgba[o + 1], rgba[o + 2]);
        spreadCount++;
      }
    }
    final avgSpread = spreadSum / math.max(1, spreadCount);
    final bgHardThreshold = (avgSpread * 1.45 + 34.0).clamp(36.0, 96.0);
    final stepThreshold = (avgSpread * 0.85 + 20.0).clamp(22.0, 52.0);

    // 2. Border-seeded flood-fill with soft probability ramp
    final visited = Uint8List(nPix);
    final queue = Queue<int>();

    void trySeed(int x, int y) {
      final idx = y * w + x;
      if (visited[idx] != 0) return;
      final o = idx * 4;
      final d = minClusterDist(rgba[o], rgba[o + 1], rgba[o + 2]);
      if (d <= bgHardThreshold * 1.22) {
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
          final softAlpha = ((dBg - bgHardThreshold * 0.72) /
                  math.max(1.0, bgHardThreshold * 0.45))
              .clamp(0.0, 1.0);
          matte[nIdx] = softAlpha * 0.22;
          queue.add(nIdx);
        }
      }
    }

    // Center portrait prior fallback if mask is degenerate
    var fgCount = 0;
    for (var i = 0; i < nPix; i++) {
      if (matte[i] > 0.5) fgCount++;
    }
    final fgRatio = fgCount / nPix;
    if (fgRatio < 0.08 || fgRatio > 0.90) {
      for (var y = 0; y < h; y++) {
        final ny = y / (h - 1);
        for (var x = 0; x < w; x++) {
          final nx = x / (w - 1);
          final dx = (nx - 0.5) * 1.42;
          final dy = (ny - 0.52) * 0.96;
          final dist = math.sqrt(dx * dx + dy * dy);
          final t = ((dist - 0.34) / 0.14).clamp(0.0, 1.0);
          matte[y * w + x] = 1.0 - t * t * (3.0 - 2.0 * t);
        }
      }
    }

    // 3. Defringe + Exact O(N) Color-Guided Filter + clean haze removal
    final defringed = _pruneBackgroundColorFringe(matte, rgba, w, h);
    final guided = _colorGuidedFilter(
      defringed,
      rgba,
      w,
      h,
      radius: math.max(2, (math.min(w, h) / 140).round()).clamp(2, 4),
      eps: 0.0014,
    );
    return SubjectMatte(
      width: w,
      height: h,
      data: _tightenAndQuantize(guided),
    );
  }

  /// Backward-compatible square helper operating at `[maskSize] × [maskSize]`.
  static Uint8List computeBaseMatte(Uint8List rgba) {
    return computeBaseMatteWithSize(rgba, maskSize, maskSize).data;
  }

  /// Refines a raw ML Kit Subject/Selfie Segmentation matte against the exact
  /// aspect-matched RGB proxy using **conservative halo pruning + exact $O(N)$
  /// 3-channel RGB Guided Filtering**.
  ///
  /// Unlike Gaussian blurring, the Guided Filter preserves razor-sharp hair,
  /// ears, and collar edges while removing jagged mask pixels & colored halos!
  static Uint8List refineMlKitMatteWithSize(
    Uint8List rawMatte,
    Uint8List rgba,
    int width,
    int height,
  ) {
    final nPix = width * height;
    if (rawMatte.length < nPix || rgba.length < nPix * 4) return rawMatte;

    final fMatte = Float32List(nPix);
    for (var i = 0; i < nPix; i++) {
      fMatte[i] = rawMatte[i] / 255.0;
    }

    // 1. Suppress obvious colored backdrop spill (red/blue/green studio walls)
    //    FIRST so halo pigment never pulls the Guided Filter outward.
    final defringed = _pruneBackgroundColorFringe(fMatte, rgba, width, height);

    // 2. Exact O(N) Color-Guided Filter snaps alpha cleanly onto real RGB edges
    final radius = (math.min(width, height) / 150).round().clamp(2, 4);
    final guided = _colorGuidedFilter(
      defringed,
      rgba,
      width,
      height,
      radius: radius,
      eps: 0.0010,
    );

    // 3. Remove faint misty haze while keeping silky sub-pixel anti-aliasing
    return _tightenAndQuantize(guided);
  }

  /// Backward-compatible square wrapper for `[maskSize] × [maskSize]`.
  static Uint8List refineMlKitMatte(Uint8List rawMatte, Uint8List rgba) {
    return refineMlKitMatteWithSize(rawMatte, rgba, maskSize, maskSize);
  }

  /// Applies manual `Pulihkan Area` / erase brush strokes onto a copy of [baseMatte].
  static SubjectMatte applyBrushStrokesToMatte(
    SubjectMatte baseMatte,
    List<MaskBrushStroke> strokes,
  ) {
    if (strokes.isEmpty) return baseMatte;
    final w = baseMatte.width;
    final h = baseMatte.height;
    final result = Uint8List.fromList(baseMatte.data);
    final shortSide = math.min(w, h);

    for (final s in strokes) {
      final cx = s.x * (w - 1);
      final cy = s.y * (h - 1);
      final rPx = (s.radius * shortSide).clamp(4.0, shortSide * 0.22);
      final r2 = rPx * rPx;
      final minX = math.max(0, (cx - rPx).floor());
      final maxX = math.min(w - 1, (cx + rPx).ceil());
      final minY = math.max(0, (cy - rPx).floor());
      final maxY = math.min(h - 1, (cy + rPx).ceil());

      for (var y = minY; y <= maxY; y++) {
        final row = y * w;
        final dy = y - cy;
        final dy2 = dy * dy;
        for (var x = minX; x <= maxX; x++) {
          final dx = x - cx;
          final d2 = dx * dx + dy2;
          if (d2 > r2) continue;
          final norm = math.sqrt(d2) / rPx;
          final falloff = (1.0 - norm * norm);
          final strength = (falloff * 1.45).clamp(0.0, 1.0);
          final idx = row + x;
          final cur = result[idx] / 255.0;
          final target = s.restore ? 1.0 : 0.0;
          final blended = cur + (target - cur) * strength;
          result[idx] = (blended * 255.0).round().clamp(0, 255);
        }
      }
    }
    return baseMatte.copyWithData(result);
  }

  /// Backward-compatible square helper.
  static Uint8List applyBrushStrokes(
    Uint8List baseMatte,
    List<MaskBrushStroke> strokes,
  ) {
    return applyBrushStrokesToMatte(
      SubjectMatte(width: maskSize, height: maskSize, data: baseMatte),
      strokes,
    ).data;
  }

  /// Converts a [SubjectMatte] into a crisp GPU-ready [ui.Image].
  static Future<ui.Image> matteObjToUiImage(SubjectMatte matte) {
    final w = matte.width;
    final h = matte.height;
    final nPix = w * h;
    final rgba = Uint8List(nPix * 4);
    final src = matte.data;
    for (var i = 0; i < nPix; i++) {
      final v = src[i];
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

  /// Backward-compatible square helper.
  static Future<ui.Image> matteToUiImage(Uint8List matte) {
    return matteObjToUiImage(
      SubjectMatte(width: maskSize, height: maskSize, data: matte),
    );
  }

  /// Bilinear sample of square `[maskSize] × [maskSize]` matte (backward-compat).
  static double sampleBilinear(Uint8List matte, double u, double v) {
    return SubjectMatte(width: maskSize, height: maskSize, data: matte)
        .sampleSmooth(u, v);
  }

  /// Exact $O(N)$ **He et al. Color Guided Filter** using separable box filters
  /// and analytic $3\times 3$ symmetric covariance inversion.
  ///
  /// Snaps coarse ML Kit edges cleanly onto individual hair strands and fabric
  /// seams without blurring across real color boundaries!
  static Float32List _colorGuidedFilter(
    Float32List p,
    Uint8List rgba,
    int w,
    int h, {
    required int radius,
    required double eps,
  }) {
    final n = w * h;
    final iR = Float32List(n);
    final iG = Float32List(n);
    final iB = Float32List(n);
    for (var i = 0; i < n; i++) {
      final o = i * 4;
      iR[i] = rgba[o] / 255.0;
      iG[i] = rgba[o + 1] / 255.0;
      iB[i] = rgba[o + 2] / 255.0;
    }

    final scratch = Float32List(n);
    final meanR = _boxMean(iR, w, h, radius, scratch);
    final meanG = _boxMean(iG, w, h, radius, scratch);
    final meanB = _boxMean(iB, w, h, radius, scratch);
    final meanP = _boxMean(p, w, h, radius, scratch);

    final tmp = Float32List(n);
    Float32List mulMean(Float32List a, Float32List b) {
      for (var i = 0; i < n; i++) {
        tmp[i] = a[i] * b[i];
      }
      return _boxMean(tmp, w, h, radius, scratch);
    }

    final meanRR = mulMean(iR, iR);
    final meanRG = mulMean(iR, iG);
    final meanRB = mulMean(iR, iB);
    final meanGG = mulMean(iG, iG);
    final meanGB = mulMean(iG, iB);
    final meanBB = mulMean(iB, iB);

    final meanRP = mulMean(iR, p);
    final meanGP = mulMean(iG, p);
    final meanBP = mulMean(iB, p);

    final aR = Float32List(n);
    final aG = Float32List(n);
    final aB = Float32List(n);
    final bField = Float32List(n);

    for (var i = 0; i < n; i++) {
      final mr = meanR[i];
      final mg = meanG[i];
      final mb = meanB[i];
      final mp = meanP[i];

      // Symmetric 3x3 covariance + eps * I
      final s00 = meanRR[i] - mr * mr + eps;
      final s01 = meanRG[i] - mr * mg;
      final s02 = meanRB[i] - mr * mb;
      final s11 = meanGG[i] - mg * mg + eps;
      final s12 = meanGB[i] - mg * mb;
      final s22 = meanBB[i] - mb * mb + eps;

      // Cross-covariance cov(I, p)
      final cr = meanRP[i] - mr * mp;
      final cg = meanGP[i] - mg * mp;
      final cb = meanBP[i] - mb * mp;

      // Analytic cofactors of symmetric 3x3 matrix
      final c00 = s11 * s22 - s12 * s12;
      final c01 = s02 * s12 - s01 * s22;
      final c02 = s01 * s12 - s02 * s11;
      final c11 = s00 * s22 - s02 * s02;
      final c12 = s01 * s02 - s00 * s12;
      final c22 = s00 * s11 - s01 * s01;

      final det = s00 * c00 + s01 * c01 + s02 * c02;
      if (det.abs() > 1e-12) {
        final invDet = 1.0 / det;
        final ar = (c00 * cr + c01 * cg + c02 * cb) * invDet;
        final ag = (c01 * cr + c11 * cg + c12 * cb) * invDet;
        final ab = (c02 * cr + c12 * cg + c22 * cb) * invDet;
        aR[i] = ar;
        aG[i] = ag;
        aB[i] = ab;
        bField[i] = mp - ar * mr - ag * mg - ab * mb;
      } else {
        bField[i] = mp;
      }
    }

    final meanAR = _boxMean(aR, w, h, radius, scratch);
    final meanAG = _boxMean(aG, w, h, radius, scratch);
    final meanAB = _boxMean(aB, w, h, radius, scratch);
    final meanBField = _boxMean(bField, w, h, radius, scratch);

    final out = Float32List(n);
    for (var i = 0; i < n; i++) {
      out[i] = (meanAR[i] * iR[i] +
              meanAG[i] * iG[i] +
              meanAB[i] * iB[i] +
              meanBField[i])
          .clamp(0.0, 1.0);
    }
    return out;
  }

  /// Fast $O(N)$ separable sliding-window box mean (radius-independent cost).
  static Float32List _boxMean(
    Float32List src,
    int w,
    int h,
    int r,
    Float32List tmp,
  ) {
    final dst = Float32List(w * h);

    // Horizontal pass
    for (var y = 0; y < h; y++) {
      final row = y * w;
      var sum = 0.0;
      for (var x = 0; x <= math.min(r, w - 1); x++) {
        sum += src[row + x];
      }
      for (var x = 0; x < w; x++) {
        final left = math.max(0, x - r);
        final right = math.min(w - 1, x + r);
        tmp[row + x] = sum / (right - left + 1);
        final addIdx = x + r + 1;
        if (addIdx < w) sum += src[row + addIdx];
        final subIdx = x - r;
        if (subIdx >= 0) sum -= src[row + subIdx];
      }
    }

    // Vertical pass
    for (var x = 0; x < w; x++) {
      var sum = 0.0;
      for (var y = 0; y <= math.min(r, h - 1); y++) {
        sum += tmp[y * w + x];
      }
      for (var y = 0; y < h; y++) {
        final top = math.max(0, y - r);
        final bot = math.min(h - 1, y + r);
        dst[y * w + x] = sum / (bot - top + 1);
        final addY = y + r + 1;
        if (addY < h) sum += tmp[addY * w + x];
        final subY = y - r;
        if (subY >= 0) sum -= tmp[subY * w + x];
      }
    }
    return dst;
  }

  /// Conservative background-color halo pruning:
  /// Only trims boundary pixels whose RGB color is strongly dominated by nearby
  /// confident background (high color separation `sep^2 > 1400`, strong projection
  /// onto BG), eliminating red/green/blue studio halos without erasing real hair!
  static Float32List _pruneBackgroundColorFringe(
    Float32List matte,
    Uint8List rgba,
    int w,
    int h,
  ) {
    final dst = Float32List.fromList(matte);
    final pad = math.max(4, (math.min(w, h) * 0.018).round()).clamp(4, 10);
    final step = math.max(2, pad ~/ 2);
    final offsets = <int>[-pad, -step, 0, step, pad];

    for (var y = pad; y < h - pad; y++) {
      final row = y * w;
      for (var x = pad; x < w - pad; x++) {
        final idx = row + x;
        final m = matte[idx];

        // Inspect soft rim AND outer 2px border of solid foreground
        var checkPixel = m > 0.02 && m < 0.96;
        if (!checkPixel && m >= 0.96) {
          if (matte[idx - 2] < 0.65 ||
              matte[idx + 2] < 0.65 ||
              matte[idx - 2 * w] < 0.65 ||
              matte[idx + 2 * w] < 0.65) {
            checkPixel = true;
          }
        }
        if (!checkPixel) continue;

        double bgR = 0, bgG = 0, bgB = 0;
        var bgCnt = 0;
        double fgR = 0, fgG = 0, fgB = 0;
        var fgCnt = 0;

        for (final dy in offsets) {
          final nRow = (y + dy) * w;
          for (final dx in offsets) {
            if (dx == 0 && dy == 0) continue;
            final nIdx = nRow + x + dx;
            final nm = matte[nIdx];
            final no = nIdx * 4;
            if (nm < 0.06) {
              bgR += rgba[no];
              bgG += rgba[no + 1];
              bgB += rgba[no + 2];
              bgCnt++;
            } else if (nm > 0.94) {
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

        final vx = fgR - bgR;
        final vy = fgG - bgG;
        final vz = fgB - bgB;
        final sep2 = vx * vx + vy * vy + vz * vz;
        if (sep2 < 1400.0) continue;

        final co = idx * 4;
        final pr = rgba[co].toDouble();
        final pg = rgba[co + 1].toDouble();
        final pb = rgba[co + 2].toDouble();
        final proj = (((pr - bgR) * vx + (pg - bgG) * vy + (pb - bgB) * vz) /
                sep2)
            .clamp(0.0, 1.0);

        if (proj < 0.30) {
          // Strong backdrop halo spill -> cleanly pull down to near zero
          final trimmed = (proj / 0.30).clamp(0.0, 1.0) * 0.14;
          dst[idx] = math.min(m, trimmed);
        } else if (m < 0.94 && proj > 0.72) {
          // True foreground strand (e.g. crisp hair tip) -> gently reinforce
          dst[idx] = math.max(m, (m * 0.55 + proj * 0.45).clamp(0.0, 1.0));
        } else if (m < 0.96) {
          // Balanced blend favoring ML Kit matte so shadows/hair don't erode
          dst[idx] = (m * 0.60 + proj * 0.40).clamp(0.0, 1.0);
        }
      }
    }
    return dst;
  }

  /// Removes faint background haze (`< 0.05`) and snaps solid interior (`> 0.95`)
  /// while keeping a razor-clean continuous anti-aliased edge ramp.
  static Uint8List _tightenAndQuantize(Float32List src) {
    final out = Uint8List(src.length);
    for (var i = 0; i < src.length; i++) {
      final v = ((src[i] - 0.05) / 0.90).clamp(0.0, 1.0);
      // Gentle S-curve keeps mid-transitions crisp instead of foggy
      final crisp = v * v * (3.0 - 2.0 * v);
      final balanced = v * 0.45 + crisp * 0.55;
      out[i] = (balanced.clamp(0.0, 1.0) * 255.0).round();
    }
    return out;
  }
}
