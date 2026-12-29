import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../models/export_options.dart';

/// Phase 2 binary color-profile (Display P3 / sRGB ICC v2.1) & EXIF metadata injector.
///
/// Injects spec-compliant `APP2` (`ICC_PROFILE\0`) + `APP1` (EXIF) segments into
/// JPEG exports and zlib-compressed `iCCP` + `eXIf` chunks (with IEEE CRC32) into
/// PNG exports, with zero native dependencies.
abstract final class IccExifWriter {
  /// Builds a valid compact ICC v2.1 RGB Matrix profile for [colorSpace].
  static Uint8List buildIccProfile(ExportColorSpace colorSpace) {
    final isP3 = colorSpace == ExportColorSpace.displayP3;
    final descText = isP3 ? 'Display P3' : 'sRGB IEC61966-2.1';

    // D50 Bradford-adapted XYZ primaries (s15Fixed16):
    // Display P3: r=(0.5151, 0.2412, -0.0011), g=(0.2920, 0.6922, 0.0419), b=(0.1571, 0.0666, 0.7841)
    // sRGB:       r=(0.4361, 0.2225,  0.0139), g=(0.3851, 0.7169, 0.0971), b=(0.1431, 0.0606, 0.7141)
    final rXyz = isP3 ? [0.51512, 0.24120, -0.00105] : [0.43607, 0.22249, 0.01392];
    final gXyz = isP3 ? [0.29198, 0.69225, 0.04189] : [0.38515, 0.71687, 0.09708];
    final bXyz = isP3 ? [0.15710, 0.06657, 0.78407] : [0.14307, 0.06061, 0.71410];
    const wtpt = [0.95045, 1.00000, 1.08905]; // D65 white point

    final descTag = _makeTextDescTag(descText);
    final cprtTag = _makeTextTag('Frem Studio');
    final wtptTag = _makeXyzTag(wtpt[0], wtpt[1], wtpt[2]);
    final rXyzTag = _makeXyzTag(rXyz[0], rXyz[1], rXyz[2]);
    final gXyzTag = _makeXyzTag(gXyz[0], gXyz[1], gXyz[2]);
    final bXyzTag = _makeXyzTag(bXyz[0], bXyz[1], bXyz[2]);
    // Pure gamma ~2.2 curv tag (u8Fixed8 = 0x0233 ≈ 2.2)
    final trcTag = _makeGammaCurvTag(2.2);

    final tags = <(String, Uint8List)>[
      ('desc', descTag),
      ('cprt', cprtTag),
      ('wtpt', wtptTag),
      ('rXYZ', rXyzTag),
      ('gXYZ', gXyzTag),
      ('bXYZ', bXyzTag),
      ('rTRC', trcTag),
      ('gTRC', trcTag),
      ('bTRC', trcTag),
    ];

    const headerSize = 128;
    final tableSize = 4 + tags.length * 12;
    var offset = headerSize + tableSize;

    final tagOffsets = <int>[];
    final uniqueBlocks = <Uint8List>[];
    final seenTrcOffset = <int>[];

    for (final t in tags) {
      if ((t.$1 == 'gTRC' || t.$1 == 'bTRC') && seenTrcOffset.isNotEmpty) {
        tagOffsets.add(seenTrcOffset.first);
      } else {
        tagOffsets.add(offset);
        if (t.$1 == 'rTRC') seenTrcOffset.add(offset);
        uniqueBlocks.add(t.$2);
        offset += _pad4(t.$2.length);
      }
    }

    final totalSize = offset;
    final out = ByteData(totalSize);

    // ICC v2.1 Header (128 bytes)
    out.setUint32(0, totalSize); // Profile size
    _writeAscii(out, 4, 'FREM'); // CMM
    out.setUint32(8, 0x02100000); // Version 2.1.0
    _writeAscii(out, 12, 'mntr'); // Display device class
    _writeAscii(out, 16, 'RGB '); // Color space
    _writeAscii(out, 20, 'XYZ '); // PCS
    // Creation date 2026-12-29
    out.setUint16(24, 2026);
    out.setUint16(26, 12);
    out.setUint16(28, 29);
    _writeAscii(out, 36, 'acsp'); // Profile signature
    _writeAscii(out, 40, 'APPL'); // Primary platform
    // PCS Illuminant D50 (0.9642, 1.0, 0.8249)
    out.setInt32(68, (0.9642 * 65536).round());
    out.setInt32(72, 65536);
    out.setInt32(76, (0.8249 * 65536).round());

    // Tag Table
    out.setUint32(headerSize, tags.length);
    for (var i = 0; i < tags.length; i++) {
      final entryPos = headerSize + 4 + i * 12;
      _writeAscii(out, entryPos, tags[i].$1);
      out.setUint32(entryPos + 4, tagOffsets[i]);
      out.setUint32(entryPos + 8, tags[i].$2.length);
    }

    // Write tag payloads
    final bytes = out.buffer.asUint8List();
    var writePos = headerSize + tableSize;
    for (final block in uniqueBlocks) {
      bytes.setRange(writePos, writePos + block.length, block);
      writePos += _pad4(block.length);
    }
    return bytes;
  }

  /// Injects ICC Profile (`APP2`) and optional EXIF (`APP1`) into JPEG bytes right after `FF D8`.
  static Uint8List injectIntoJpeg({
    required Uint8List jpegBytes,
    required ExportColorSpace colorSpace,
    Uint8List? exifPayload,
  }) {
    if (jpegBytes.length < 4 || jpegBytes[0] != 0xFF || jpegBytes[1] != 0xD8) {
      return jpegBytes;
    }

    final icc = buildIccProfile(colorSpace);
    final builder = BytesBuilder(copy: false);
    // SOI
    builder.add(const [0xFF, 0xD8]);

    // Optional APP1 EXIF segment
    if (exifPayload != null && exifPayload.length + 2 <= 65535) {
      final len = exifPayload.length + 2;
      builder.add([0xFF, 0xE1, (len >> 8) & 0xFF, len & 0xFF]);
      builder.add(exifPayload);
    }

    // APP2 ICC_PROFILE segment (single chunk: seq 1 of 1)
    final header = utf8.encode('ICC_PROFILE\x00');
    final app2Len = 2 + header.length + 2 + icc.length;
    builder.add([0xFF, 0xE2, (app2Len >> 8) & 0xFF, app2Len & 0xFF]);
    builder.add(header);
    builder.add(const [1, 1]);
    builder.add(icc);

    // Remainder of JPEG after SOI
    builder.add(Uint8List.sublistView(jpegBytes, 2));
    return builder.takeBytes();
  }

  /// Injects zlib-compressed `iCCP` chunk and optional `eXIf` chunk into PNG bytes after `IHDR`.
  static Uint8List injectIntoPng({
    required Uint8List pngBytes,
    required ExportColorSpace colorSpace,
    Uint8List? exifPayload,
  }) {
    // PNG signature (8 bytes) + IHDR chunk (4 len + 4 type + 13 data + 4 crc = 25 bytes) = 33 bytes
    if (pngBytes.length < 33 || pngBytes[0] != 0x89 || pngBytes[1] != 0x50) {
      return pngBytes;
    }

    final icc = buildIccProfile(colorSpace);
    final compressedIcc = zlib.encode(icc);
    final profileName =
        utf8.encode(colorSpace == ExportColorSpace.displayP3 ? 'Display P3' : 'sRGB');

    final iccpPayload = BytesBuilder(copy: false)
      ..add(profileName)
      ..addByte(0) // Null terminator
      ..addByte(0) // Compression method 0 (deflate)
      ..add(compressedIcc);

    final builder = BytesBuilder(copy: false);
    builder.add(Uint8List.sublistView(pngBytes, 0, 33));
    builder.add(_makePngChunk('iCCP', iccpPayload.takeBytes()));

    // PNG eXIf chunk expects raw TIFF header (skip leading 6-byte "Exif\0\0" if present)
    if (exifPayload != null && exifPayload.length > 8) {
      final tiffStart = (exifPayload[0] == 0x45 && exifPayload[1] == 0x78) ? 6 : 0;
      builder.add(
        _makePngChunk('eXIf', Uint8List.sublistView(exifPayload, tiffStart)),
      );
    }

    builder.add(Uint8List.sublistView(pngBytes, 33));
    return builder.takeBytes();
  }

  static Uint8List _makePngChunk(String type, Uint8List payload) {
    final typeBytes = ascii.encode(type);
    final len = payload.length;
    final chunk = Uint8List(4 + 4 + len + 4);
    final bd = ByteData.sublistView(chunk);
    bd.setUint32(0, len);
    chunk.setRange(4, 8, typeBytes);
    chunk.setRange(8, 8 + len, payload);
    final crc = _crc32(chunk, 4, 4 + len);
    bd.setUint32(8 + len, crc);
    return chunk;
  }

  static int _crc32(Uint8List bytes, int start, int length) {
    var crc = 0xFFFFFFFF;
    for (var i = start; i < start + length; i++) {
      crc ^= bytes[i];
      for (var k = 0; k < 8; k++) {
        crc = (crc & 1) != 0 ? (crc >>> 1) ^ 0xEDB88320 : (crc >>> 1);
      }
    }
    return (~crc) & 0xFFFFFFFF;
  }

  static int _pad4(int len) => (len + 3) & ~3;

  static void _writeAscii(ByteData bd, int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      bd.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  static Uint8List _makeXyzTag(double x, double y, double z) {
    final bd = ByteData(20);
    _writeAscii(bd, 0, 'XYZ ');
    bd.setInt32(8, (x * 65536).round());
    bd.setInt32(12, (y * 65536).round());
    bd.setInt32(16, (z * 65536).round());
    return bd.buffer.asUint8List();
  }

  static Uint8List _makeGammaCurvTag(double gamma) {
    final bd = ByteData(14);
    _writeAscii(bd, 0, 'curv');
    bd.setUint32(8, 1); // count = 1 -> u8Fixed8 gamma value
    bd.setUint16(12, (gamma * 256).round().clamp(1, 65535));
    return bd.buffer.asUint8List();
  }

  static Uint8List _makeTextTag(String text) {
    final raw = ascii.encode('$text\x00');
    final bd = ByteData(8 + raw.length);
    _writeAscii(bd, 0, 'text');
    bd.buffer.asUint8List().setRange(8, 8 + raw.length, raw);
    return bd.buffer.asUint8List();
  }

  static Uint8List _makeTextDescTag(String text) {
    final raw = ascii.encode('$text\x00');
    final len = 12 + raw.length + 78;
    final bd = ByteData(len);
    _writeAscii(bd, 0, 'desc');
    bd.setUint32(8, raw.length);
    bd.buffer.asUint8List().setRange(12, 12 + raw.length, raw);
    return bd.buffer.asUint8List();
  }
}
