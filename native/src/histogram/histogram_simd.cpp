#include "frem_engine.h"

#include <cmath>
#include <cstring>
#include <vector>
#if defined(__ARM_NEON)
#include <arm_neon.h>
#endif

namespace {
void load_luma_row(const uint8_t* src, int width, float* dst) {
  int x = 0;
#if defined(__ARM_NEON)
  // Deinterleave eight RGBA pixels, then widen each channel before weighting.
  const auto luma4 = [](uint16x4_t r, uint16x4_t g, uint16x4_t b) {
    const auto as_float = [](uint16x4_t v) {
      return vcvtq_f32_u32(vmovl_u16(v));
    };
    auto y = vmulq_n_f32(as_float(r), 0.2126f);
    y = vmlaq_n_f32(y, as_float(g), 0.7152f);
    return vmlaq_n_f32(y, as_float(b), 0.0722f);
  };
  for (; x <= width - 8; x += 8, src += 32) {
    const auto pixels = vld4_u8(src);
    const auto r = vmovl_u8(pixels.val[0]);
    const auto g = vmovl_u8(pixels.val[1]);
    const auto b = vmovl_u8(pixels.val[2]);
    vst1q_f32(dst + x, luma4(vget_low_u16(r), vget_low_u16(g), vget_low_u16(b)));
    vst1q_f32(dst + x + 4, luma4(vget_high_u16(r), vget_high_u16(g), vget_high_u16(b)));
  }
#endif
  for (; x < width; ++x, src += 4) {
    dst[x] = 0.2126f * src[0] + 0.7152f * src[1] + 0.0722f * src[2];
  }
}
}  // namespace

int32_t frem_compute_histogram_rgba(
    const uint8_t* rgba,
    int32_t pixel_count,
    FremHistogram* out_histogram) {
  if (!rgba || pixel_count <= 0 || !out_histogram) return -1;
  std::memset(out_histogram, 0, sizeof(FremHistogram));

  for (int32_t i = 0; i < pixel_count; ++i) {
    const int32_t o = i * 4;
    const uint8_t r = rgba[o];
    const uint8_t g = rgba[o + 1];
    const uint8_t b = rgba[o + 2];
    const uint32_t l = (54u * r + 183u * g + 19u * b) >> 8;
    out_histogram->red[r]++;
    out_histogram->green[g]++;
    out_histogram->blue[b]++;
    out_histogram->luma[l & 255u]++;
  }
  return 0;
}

float frem_estimate_horizon_deg(
    const uint8_t* rgba,
    int32_t width,
    int32_t height) {
  if (!rgba || width < 8 || height < 8) return 0.0f;

  // The Sobel stencil needs only three consecutive rows.
  const size_t stride = static_cast<size_t>(width) * 4;
  if (static_cast<size_t>(width) > SIZE_MAX / 4 / height) return 0.0f;
  std::vector<float> rows(static_cast<size_t>(width) * 3);
  float* top = rows.data();
  float* mid = top + width;
  float* bottom = mid + width;
  load_luma_row(rgba, width, top);
  load_luma_row(rgba + stride, width, mid);

  double weighted_sum = 0.0;
  double total_weight = 0.0;
  constexpr double kRadToDeg = 180.0 / 3.14159265358979323846;

  for (int32_t y = 1; y < height - 1; ++y) {
    load_luma_row(rgba + (y + 1) * stride, width, bottom);
    for (int32_t x = 1; x < width - 1; ++x) {
      const float gx = -top[x-1] + top[x+1] - 2.0f * mid[x-1] +
                       2.0f * mid[x+1] - bottom[x-1] + bottom[x+1];
      const float gy = -top[x-1] - 2.0f * top[x] - top[x+1] +
                       bottom[x-1] + 2.0f * bottom[x] + bottom[x+1];
      const float mag2 = gx * gx + gy * gy;
      if (mag2 < 65.0f * 65.0f) continue;
      // tan(12 degrees) < 0.213. Keep a margin and retain the exact check below.
      const float ax = std::fabs(gx), ay = std::fabs(gy);
      if (ax > 0.213f * ay && ay > 0.213f * ax) continue;

      double deg = std::atan2(static_cast<double>(gy), static_cast<double>(gx)) * kRadToDeg - 90.0;
      while (deg <= -45.0) deg += 90.0;
      while (deg > 45.0) deg -= 90.0;

      if (std::fabs(deg) <= 12.0) {
        const double mag = std::sqrt(static_cast<double>(mag2));
        weighted_sum += deg * mag;
        total_weight += mag;
      }
    }
    float* reuse = top;
    top = mid;
    mid = bottom;
    bottom = reuse;
  }

  if (total_weight < 1200.0) return 0.0f;
  double correction = -(weighted_sum / total_weight);
  if (correction < -12.0) correction = -12.0;
  if (correction > 12.0) correction = 12.0;
  if (std::fabs(correction) < 0.35) return 0.0f;
  return static_cast<float>(std::round(correction * 10.0) / 10.0);
}
