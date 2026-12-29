#include "frem_engine.h"

#include <cstring>
#include <vector>

namespace {

uint16_t read_u16(const uint8_t* data, int32_t offset, bool little_endian) {
  if (little_endian) {
    return static_cast<uint16_t>(data[offset] | (data[offset + 1] << 8));
  }
  return static_cast<uint16_t>((data[offset] << 8) | data[offset + 1]);
}

uint32_t read_u32(const uint8_t* data, int32_t offset, bool little_endian) {
  if (little_endian) {
    return static_cast<uint32_t>(data[offset]) |
           (static_cast<uint32_t>(data[offset + 1]) << 8) |
           (static_cast<uint32_t>(data[offset + 2]) << 16) |
           (static_cast<uint32_t>(data[offset + 3]) << 24);
  }
  return (static_cast<uint32_t>(data[offset]) << 24) |
         (static_cast<uint32_t>(data[offset + 1]) << 16) |
         (static_cast<uint32_t>(data[offset + 2]) << 8) |
         static_cast<uint32_t>(data[offset + 3]);
}

void parse_ifd(
    const uint8_t* data,
    int32_t byte_len,
    uint32_t ifd_offset,
    bool little_endian,
    int depth,
    FremDngInfo* out) {
  if (depth > 3 || ifd_offset == 0 ||
      static_cast<int64_t>(ifd_offset) + 2 > byte_len) {
    return;
  }

  const uint16_t entry_count =
      read_u16(data, static_cast<int32_t>(ifd_offset), little_endian);
  int32_t pos = static_cast<int32_t>(ifd_offset) + 2;

  int32_t jpeg_offset = 0;
  int32_t jpeg_length = 0;
  int32_t strip_offset = 0;
  int32_t strip_bytes = 0;
  uint16_t compression = 0;
  std::vector<uint32_t> sub_ifds;

  for (uint16_t i = 0; i < entry_count; ++i) {
    if (pos + 12 > byte_len) break;
    const uint16_t tag = read_u16(data, pos, little_endian);
    const uint16_t type = read_u16(data, pos + 2, little_endian);
    const uint32_t count = read_u32(data, pos + 4, little_endian);
    const uint32_t val_or_off = read_u32(data, pos + 8, little_endian);

    switch (tag) {
      case 0x0103: // Compression (6 or 7 = JPEG)
        compression = (type == 3)
            ? read_u16(data, pos + 8, little_endian)
            : static_cast<uint16_t>(val_or_off);
        break;
      case 0x0111: // StripOffsets
        if (count == 1) strip_offset = static_cast<int32_t>(val_or_off);
        break;
      case 0x0117: // StripByteCounts
        if (count == 1) strip_bytes = static_cast<int32_t>(val_or_off);
        break;
      case 0x0201: // JPEGInterchangeFormat
        jpeg_offset = static_cast<int32_t>(val_or_off);
        break;
      case 0x0202: // JPEGInterchangeFormatLength
        jpeg_length = static_cast<int32_t>(val_or_off);
        break;
      case 0x014A: // SubIFDs
        if (count == 1) {
          sub_ifds.push_back(val_or_off);
        } else if (count > 1 && count <= 8 &&
                   static_cast<int64_t>(val_or_off) + count * 4 <= byte_len) {
          for (uint32_t k = 0; k < count; ++k) {
            sub_ifds.push_back(read_u32(
                data, static_cast<int32_t>(val_or_off + k * 4), little_endian));
          }
        }
        break;
      case 0xC612: // DNGVersion (4 bytes)
        out->is_dng = true;
        out->dng_version[0] = data[pos + 8];
        out->dng_version[1] = data[pos + 9];
        out->dng_version[2] = data[pos + 10];
        out->dng_version[3] = data[pos + 11];
        break;
      case 0xC628: // AsShotNeutral (3 RATIONALs = 24 bytes)
        if (count == 3 && type == 5 &&
            static_cast<int64_t>(val_or_off) + 24 <= byte_len) {
          for (int c = 0; c < 3; ++c) {
            const int32_t ro = static_cast<int32_t>(val_or_off) + c * 8;
            const uint32_t num = read_u32(data, ro, little_endian);
            const uint32_t den = read_u32(data, ro + 4, little_endian);
            out->as_shot_neutral[c] =
                den > 0 ? static_cast<float>(num) / static_cast<float>(den) : 1.0f;
          }
          out->has_as_shot_neutral = true;
        }
        break;
      default:
        break;
    }

    pos += 12;
  }

  auto consider_preview = [&](int32_t off, int32_t len) {
    if (off > 0 && len > 2048 && static_cast<int64_t>(off) + len <= byte_len) {
      // Verify JPEG SOI marker (FF D8)
      if (data[off] == 0xFF && data[off + 1] == 0xD8 && len > out->preview_length) {
        out->preview_offset = off;
        out->preview_length = len;
      }
    }
  };

  consider_preview(jpeg_offset, jpeg_length);
  if (compression == 6 || compression == 7) {
    consider_preview(strip_offset, strip_bytes);
  }

  for (uint32_t sub : sub_ifds) {
    parse_ifd(data, byte_len, sub, little_endian, depth + 1, out);
  }

  // Follow NextIFD chain at end of directory
  if (pos + 4 <= byte_len) {
    const uint32_t next_ifd = read_u32(data, pos, little_endian);
    if (next_ifd > 0 && next_ifd != ifd_offset) {
      parse_ifd(data, byte_len, next_ifd, little_endian, depth + 1, out);
    }
  }
}

} // namespace

int32_t frem_parse_dng_header(
    const uint8_t* data,
    int32_t byte_len,
    FremDngInfo* out_info) {
  if (!data || byte_len < 16 || !out_info) return -1;
  std::memset(out_info, 0, sizeof(FremDngInfo));
  out_info->as_shot_neutral[0] = 1.0f;
  out_info->as_shot_neutral[1] = 1.0f;
  out_info->as_shot_neutral[2] = 1.0f;

  bool little_endian = false;
  if (data[0] == 'I' && data[1] == 'I') {
    little_endian = true;
  } else if (data[0] == 'M' && data[1] == 'M') {
    little_endian = false;
  } else {
    return 0;
  }

  const uint16_t magic = read_u16(data, 2, little_endian);
  if (magic != 42) return 0;

  out_info->is_valid_tiff = true;
  const uint32_t ifd0 = read_u32(data, 4, little_endian);
  parse_ifd(data, byte_len, ifd0, little_endian, 0, out_info);
  return 0;
}
