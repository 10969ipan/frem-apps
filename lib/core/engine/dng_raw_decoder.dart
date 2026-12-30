import 'dart:typed_data';

import '../models/edit_config.dart';
import 'native_ffi_engine.dart';

/// Phase 2 DNG RAW header parser, embedded preview extractor, and XMP sidecar generator.
///
/// Calls native C++17 `frem_parse_dng_header` when linked on Android/iOS and
/// provides an identical pure-Dart TIFF/DNG IFD fallback for tests & Isolates.
abstract final class DngRawDecoder {
  static DngHeaderInfo parseHeader(Uint8List bytes) {
    // Avoid copying an entire JPEG/PNG into the native TIFF parser.
    if (bytes.length < 8 ||
        bytes[0] != bytes[1] ||
        (bytes[0] != 0x49 && bytes[0] != 0x4d)) {
      return const DngHeaderInfo();
    }
    final native = NativeFfiEngine.instance.parseDngHeader(bytes);
    if (native != null) return native;
    return _parseDartFallback(bytes);
  }

  /// Extracts embedded high-res JPEG preview bytes from a DNG RAW file, or returns
  /// the original bytes if already JPEG/PNG/WebP.
  static Uint8List extractDisplayableBytes(Uint8List fileBytes) {
    final info = parseHeader(fileBytes);
    if (info.hasEmbeddedPreview &&
        info.previewOffset + info.previewLength <= fileBytes.length) {
      return Uint8List.sublistView(
        fileBytes,
        info.previewOffset,
        info.previewOffset + info.previewLength,
      );
    }
    return fileBytes;
  }

  /// Estimates White Balance Kelvin temperature from DNG `AsShotNeutral` RGB multipliers.
  static int estimateKelvin(DngHeaderInfo info) {
    if (!info.hasAsShotNeutral || info.asShotNeutral[2] <= 0.01) return 5400;
    final rbRatio = info.asShotNeutral[0] / info.asShotNeutral[2];
    final kelvin = (5400.0 / rbRatio.clamp(0.45, 2.2)).round();
    return kelvin.clamp(2500, 9500);
  }

  /// Generates an Adobe Camera Raw / Lightroom-compatible non-destructive XMP sidecar.
  static String buildXmpSidecar(EditConfig config) {
    final exp = config.light.exposureEv.toStringAsFixed(2);
    final contrast = config.light.contrast.round();
    final hi = config.light.highlights.round();
    final sh = config.light.shadows.round();
    final temp = config.color.temperatureK;
    final tint = config.color.tint.round();
    final sat = config.color.saturation.round();
    final vib = config.color.vibrance.round();
    final angle = config.lens.horizonDegrees.toStringAsFixed(2);

    return '''<?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?>
<x:xmpmeta xmlns:x="adobe:ns:meta/">
 <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
  <rdf:Description rdf:about=""
    xmlns:crs="http://ns.adobe.com/camera-raw-settings/1.0/"
    xmlns:frem="https://frem.studio/ns/1.0/"
    crs:Version="15.0"
    crs:Exposure2012="$exp"
    crs:Contrast2012="$contrast"
    crs:Highlights2012="$hi"
    crs:Shadows2012="$sh"
    crs:Temperature="$temp"
    crs:Tint="$tint"
    crs:Saturation="$sat"
    crs:Vibrance="$vib"
    crs:CropAngle="$angle"
    crs:LensProfileEnable="${config.lens.lensDistortionEnabled ? 1 : 0}"
    crs:AutoLateralCA="${config.lens.chromaticAberrationFix ? 1 : 0}"
    frem:PresetId="${config.preset.presetId}"
    frem:PresetIntensity="${config.preset.intensity.toStringAsFixed(2)}"/>
 </rdf:RDF>
</x:xmpmeta>
<?xpacket end="w"?>''';
  }

  static DngHeaderInfo _parseDartFallback(Uint8List data) {
    if (data.length < 16) return const DngHeaderInfo();
    final bool le;
    if (data[0] == 0x49 && data[1] == 0x49) {
      le = true;
    } else if (data[0] == 0x4D && data[1] == 0x4D) {
      le = false;
    } else {
      return const DngHeaderInfo();
    }

    int u16(int off) => le
        ? (data[off] | (data[off + 1] << 8))
        : ((data[off] << 8) | data[off + 1]);
    int u32(int off) => le
        ? (data[off] |
            (data[off + 1] << 8) |
            (data[off + 2] << 16) |
            (data[off + 3] << 24))
        : ((data[off] << 24) |
            (data[off + 1] << 16) |
            (data[off + 2] << 8) |
            data[off + 3]);

    if (u16(2) != 42) return const DngHeaderInfo();

    var isDng = false;
    var version = [0, 0, 0, 0];
    var bestOff = 0;
    var bestLen = 0;
    var neutral = [1.0, 1.0, 1.0];
    var hasNeutral = false;

    void walkIfd(int ifdOff, int depth) {
      if (depth > 3 || ifdOff <= 0 || ifdOff + 2 > data.length) return;
      final count = u16(ifdOff);
      var pos = ifdOff + 2;
      var jpegOff = 0;
      var jpegLen = 0;
      var stripOff = 0;
      var stripLen = 0;
      var comp = 0;
      final subs = <int>[];

      for (var i = 0; i < count; i++) {
        if (pos + 12 > data.length) break;
        final tag = u16(pos);
        final type = u16(pos + 2);
        final cnt = u32(pos + 4);
        final val = u32(pos + 8);
        switch (tag) {
          case 0x0103:
            comp = type == 3 ? u16(pos + 8) : val;
          case 0x0111:
            if (cnt == 1) stripOff = val;
          case 0x0117:
            if (cnt == 1) stripLen = val;
          case 0x0201:
            jpegOff = val;
          case 0x0202:
            jpegLen = val;
          case 0x014A:
            if (cnt == 1) {
              subs.add(val);
            } else if (cnt > 1 && cnt <= 8 && val + cnt * 4 <= data.length) {
              for (var k = 0; k < cnt; k++) {
                subs.add(u32(val + k * 4));
              }
            }
          case 0xC612:
            isDng = true;
            version = [data[pos + 8], data[pos + 9], data[pos + 10], data[pos + 11]];
          case 0xC628:
            if (cnt == 3 && type == 5 && val + 24 <= data.length) {
              neutral = List<double>.generate(3, (c) {
                final num = u32(val + c * 8);
                final den = u32(val + c * 8 + 4);
                return den > 0 ? num / den : 1.0;
              });
              hasNeutral = true;
            }
        }
        pos += 12;
      }

      void checkJpeg(int off, int len) {
        if (off > 0 && len > 2048 && off + len <= data.length) {
          if (data[off] == 0xFF && data[off + 1] == 0xD8 && len > bestLen) {
            bestOff = off;
            bestLen = len;
          }
        }
      }

      checkJpeg(jpegOff, jpegLen);
      if (comp == 6 || comp == 7) checkJpeg(stripOff, stripLen);

      for (final s in subs) {
        walkIfd(s, depth + 1);
      }
      if (pos + 4 <= data.length) {
        final next = u32(pos);
        if (next > 0 && next != ifdOff) walkIfd(next, depth + 1);
      }
    }

    walkIfd(u32(4), 0);

    return DngHeaderInfo(
      isValidTiff: true,
      isDng: isDng,
      dngVersion: version,
      previewOffset: bestOff,
      previewLength: bestLen,
      asShotNeutral: neutral,
      hasAsShotNeutral: hasNeutral,
    );
  }
}
