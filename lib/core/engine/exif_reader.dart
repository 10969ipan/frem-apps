import 'dart:io';
import 'dart:typed_data';

import 'package:exif/exif.dart';

import '../services/android_gallery.dart';
import 'dng_raw_decoder.dart';

class PhotoExifSummary {
  factory PhotoExifSummary.fromAndroid(Map tags) {
    final f = (tags['aperture'] as num?) ?? 1.8;
    final aperture = 'f/${f.toStringAsFixed(1)}';
    final mm = tags['focal'] as num?;
    final focal = mm == null ? null : '${mm.round()}mm';
    final make = (tags['make'] as String? ?? '').trim();
    final model = (tags['model'] as String? ?? '').trim();
    final camera = model.toLowerCase().startsWith(make.toLowerCase())
        ? model
        : '$make $model'.trim();
    final lens = (tags['lens'] as String? ?? '').trim();
    final seconds = tags['seconds'] as num?;
    String? shutter;
    if (seconds != null && seconds > 0) {
      final reciprocal = 1 / seconds;
      shutter = seconds < 1 && (reciprocal - reciprocal.round()).abs() < 0.001
          ? '1/${reciprocal.round()}'
          : seconds.toString();
    }
    return PhotoExifSummary(
      iso: tags['iso'] as int? ?? 100,
      aperture: aperture,
      focalLengthMm: focal,
      shutterSpeed: shutter,
      dpi: (tags['dpi'] as num? ?? 300).round().clamp(72, 600),
      lensModel: lens.isNotEmpty
          ? lens
          : camera.isEmpty
          ? 'Camera Lens'
          : '$camera · ${[?focal, aperture].join(' ')}',
    );
  }

  const PhotoExifSummary({
    this.iso = 100,
    this.aperture = 'f/1.8',
    this.lensModel = 'Standard Lens',
    this.shutterSpeed,
    this.focalLengthMm,
    this.dpi = 300,
    this.isDng = false,
    this.estimatedKelvin,
  });

  final int iso;
  final String aperture;
  final String lensModel;
  final String? shutterSpeed;
  final String? focalLengthMm;
  final int dpi;
  final bool isDng;
  final int? estimatedKelvin;
}

/// Extracts real camera EXIF telemetry & DNG RAW header metadata from device photos.
abstract final class FremExifReader {
  static Future<PhotoExifSummary> readFromFile(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return const PhotoExifSummary();
      if (Platform.isAndroid &&
          RegExp(r'\.(jpe?g|heic|heif|png|webp)$', caseSensitive: false)
              .hasMatch(path)) {
        final tags = await AndroidGallery.readExif(path);
        if (tags != null) return PhotoExifSummary.fromAndroid(tags);
      }
      final bytes = await file.readAsBytes();
      return readFromBytes(bytes, fileName: path);
    } catch (_) {
      return const PhotoExifSummary();
    }
  }

  static Future<PhotoExifSummary> readFromBytes(
    Uint8List bytes, {
    String? fileName,
  }) async {
    final dngInfo = DngRawDecoder.parseHeader(bytes);
    final isDng = dngInfo.isDng ||
        (fileName != null && fileName.toLowerCase().endsWith('.dng'));

    var iso = 100;
    var aperture = 'f/1.8';
    var lensModel = 'Camera Lens';
    String? shutter;
    String? focal;
    var dpi = 300;

    try {
      final tags = await readExifFromBytes(bytes);

      // ISO
      final isoTag = tags['EXIF ISOSpeedRatings'] ?? tags['EXIF PhotographicSensitivity'];
      if (isoTag != null) {
        final parsed = int.tryParse(isoTag.printable.replaceAll(RegExp(r'[^0-9]'), ''));
        if (parsed != null && parsed > 0) iso = parsed;
      }

      // Aperture (FNumber)
      final fTag = tags['EXIF FNumber'];
      if (fTag != null && fTag.values.toList().isNotEmpty) {
        final val = fTag.values.toList().first;
        if (val is Ratio && val.denominator != 0) {
          final f = val.numerator / val.denominator;
          aperture = 'f/${f.toStringAsFixed(1)}';
        }
      }

      // Lens Model or Camera Make + Model
      final lensTag = tags['EXIF LensModel']?.printable.trim();
      final make = tags['Image Make']?.printable.trim() ?? '';
      final model = tags['Image Model']?.printable.trim() ?? '';
      final focalTag = tags['EXIF FocalLength'];
      if (focalTag != null && focalTag.values.toList().isNotEmpty) {
        final v = focalTag.values.toList().first;
        if (v is Ratio && v.denominator != 0) {
          focal = '${(v.numerator / v.denominator).toStringAsFixed(0)}mm';
        }
      }

      if (lensTag != null && lensTag.isNotEmpty) {
        lensModel = lensTag;
      } else if (model.isNotEmpty) {
        final fullCam =
            model.toLowerCase().startsWith(make.toLowerCase()) ? model : '$make $model'.trim();
        lensModel = focal != null ? '$fullCam · $focal $aperture' : '$fullCam · $aperture';
      }

      shutter = tags['EXIF ExposureTime']?.printable.trim();

      final xRes = tags['Image XResolution'];
      if (xRes != null && xRes.values.toList().isNotEmpty) {
        final v = xRes.values.toList().first;
        if (v is Ratio && v.denominator != 0) {
          dpi = (v.numerator / v.denominator).round().clamp(72, 600);
        }
      }
    } catch (_) {}

    return PhotoExifSummary(
      iso: iso,
      aperture: aperture,
      lensModel: lensModel,
      shutterSpeed: shutter,
      focalLengthMm: focal,
      dpi: dpi,
      isDng: isDng,
      estimatedKelvin:
          dngInfo.hasAsShotNeutral ? DngRawDecoder.estimateKelvin(dngInfo) : null,
    );
  }

  /// Extracts the raw JPEG EXIF `APP1` payload bytes (`Exif\0\0...`) from a source JPEG
  /// so export can preserve original camera EXIF verbatim without re-encoding tags.
  static Uint8List? extractJpegExifPayload(Uint8List jpegBytes) {
    if (jpegBytes.length < 4 || jpegBytes[0] != 0xFF || jpegBytes[1] != 0xD8) {
      return null;
    }
    var pos = 2;
    while (pos + 4 <= jpegBytes.length) {
      if (jpegBytes[pos] != 0xFF) break;
      final marker = jpegBytes[pos + 1];
      if (marker == 0xDA || marker == 0xD9) break; // SOS or EOI
      final segLen = (jpegBytes[pos + 2] << 8) | jpegBytes[pos + 3];
      if (segLen < 2 || pos + 2 + segLen > jpegBytes.length) break;
      if (marker == 0xE1 && segLen >= 8) {
        // Check "Exif\0\0"
        final start = pos + 4;
        if (jpegBytes[start] == 0x45 &&
            jpegBytes[start + 1] == 0x78 &&
            jpegBytes[start + 2] == 0x69 &&
            jpegBytes[start + 3] == 0x66 &&
            jpegBytes[start + 4] == 0x00 &&
            jpegBytes[start + 5] == 0x00) {
          return Uint8List.sublistView(jpegBytes, start, pos + 2 + segLen);
        }
      }
      pos += 2 + segLen;
    }
    return null;
  }
}
