import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/dng_raw_decoder.dart';
import 'package:frem/core/engine/icc_exif_writer.dart';
import 'package:frem/core/models/edit_config.dart';
import 'package:frem/core/models/export_options.dart';
import 'package:image/image.dart' as img;

void main() {
  group('Phase 2 DngRawDecoder', () {
    test('detects valid little-endian TIFF/DNG header with DNGVersion tag', () {
      // Minimal valid little-endian TIFF with 1 IFD entry: tag 0xC612 (DNGVersion = 1.4.0.0)
      final data = Uint8List(32);
      final bd = ByteData.sublistView(data);
      data[0] = 0x49; // 'I'
      data[1] = 0x49; // 'I'
      bd.setUint16(2, 42, Endian.little);
      bd.setUint32(4, 8, Endian.little); // IFD0 offset = 8
      bd.setUint16(8, 1, Endian.little); // 1 entry
      bd.setUint16(10, 0xC612, Endian.little); // DNGVersion tag
      bd.setUint16(12, 1, Endian.little); // BYTE
      bd.setUint32(14, 4, Endian.little); // count = 4
      data[18] = 1;
      data[19] = 4;
      data[20] = 0;
      data[21] = 0;

      final info = DngRawDecoder.parseHeader(data);
      expect(info.isValidTiff, isTrue);
      expect(info.isDng, isTrue);
      expect(info.versionString, '1.4.0.0');
    });

    test('builds valid Adobe CRS / Frem XMP sidecar', () {
      const config = EditConfig(
        light: LightAdjustment(exposureEv: 0.45, contrast: 15),
        lens: LensAdjustment(
          horizonDegrees: -1.5,
          lensDistortionEnabled: true,
          distortionStrength: -22,
          vignetteCorrection: 18,
          chromaticAberrationFix: true,
        ),
      );
      final xmp = DngRawDecoder.buildXmpSidecar(config);
      expect(xmp, contains('crs:Exposure2012="0.45"'));
      expect(xmp, contains('crs:LensProfileEnable="1"'));
      expect(xmp, contains('crs:AutoLateralCA="1"'));
    });
  });

  group('Phase 2 IccExifWriter (Display P3 + EXIF)', () {
    test('builds valid Display P3 ICC v2.1 profile and injects into JPEG & PNG', () {
      final icc = IccExifWriter.buildIccProfile(ExportColorSpace.displayP3);
      expect(icc.length, greaterThan(250));
      expect(ascii.decode(icc.sublist(36, 40)), 'acsp');

      final tiny = img.Image(width: 4, height: 4);
      final jpg = Uint8List.fromList(img.encodeJpg(tiny));
      final jpgWithP3 = IccExifWriter.injectIntoJpeg(
        jpegBytes: jpg,
        colorSpace: ExportColorSpace.displayP3,
      );
      expect(jpgWithP3[0], 0xFF);
      expect(jpgWithP3[1], 0xD8);
      expect(jpgWithP3[2], 0xFF);
      expect(jpgWithP3[3], 0xE2); // APP2 ICC_PROFILE marker

      final png = Uint8List.fromList(img.encodePng(tiny));
      final pngWithP3 = IccExifWriter.injectIntoPng(
        pngBytes: png,
        colorSpace: ExportColorSpace.displayP3,
      );
      // After 8-byte signature + 25-byte IHDR = byte 33 -> iCCP chunk type at 37..41
      expect(ascii.decode(pngWithP3.sublist(37, 41)), 'iCCP');
      // Still decodes cleanly with standard PNG decoder
      expect(img.decodePng(pngWithP3)?.width, 4);
    });
  });
}
