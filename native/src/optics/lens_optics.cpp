#include "frem_engine.h"

#include <algorithm>
#include <cmath>

namespace {

inline float clampf(float v, float lo, float hi) {
  return v < lo ? lo : (v > hi ? hi : v);
}

float sample_channel_bilinear(
    const uint8_t* rgba,
    int32_t width,
    int32_t height,
    float u,
    float v,
    int32_t channel) {
  const float fx = clampf(u, 0.0f, 1.0f) * static_cast<float>(width - 1);
  const float fy = clampf(v, 0.0f, 1.0f) * static_cast<float>(height - 1);
  const int32_t x0 = static_cast<int32_t>(fx);
  const int32_t y0 = static_cast<int32_t>(fy);
  const int32_t x1 = std::min(width - 1, x0 + 1);
  const int32_t y1 = std::min(height - 1, y0 + 1);
  const float tx = fx - static_cast<float>(x0);
  const float ty = fy - static_cast<float>(y0);

  const float c00 = rgba[(y0 * width + x0) * 4 + channel];
  const float c10 = rgba[(y0 * width + x1) * 4 + channel];
  const float c01 = rgba[(y1 * width + x0) * 4 + channel];
  const float c11 = rgba[(y1 * width + x1) * 4 + channel];

  const float top = c00 + (c10 - c00) * tx;
  const float bot = c01 + (c11 - c01) * tx;
  return top + (bot - top) * ty;
}

} // namespace

int32_t frem_apply_lens_optics_rgba(
    const uint8_t* src_rgba,
    uint8_t* dst_rgba,
    int32_t width,
    int32_t height,
    float distortion_k1,
    float ca_strength,
    float vignette_gain) {
  if (!src_rgba || !dst_rgba || width <= 1 || height <= 1) return -1;

  const float inv_w = 1.0f / static_cast<float>(width - 1);
  const float inv_h = 1.0f / static_cast<float>(height - 1);

  for (int32_t y = 0; y < height; ++y) {
    const float v = static_cast<float>(y) * inv_h;
    const float cy = v - 0.5f;
    for (int32_t x = 0; x < width; ++x) {
      const float u = static_cast<float>(x) * inv_w;
      const float cx = u - 0.5f;
      const float r2 = cx * cx + cy * cy;

      // Brown-Conrady radial distortion warp
      const float radial = 1.0f + distortion_k1 * r2;
      const float base_u = cx * radial + 0.5f;
      const float base_v = cy * radial + 0.5f;

      // Lateral Chromatic Aberration channel shift
      const float ca_u = cx * ca_strength;
      const float ca_v = cy * ca_strength;

      float r = sample_channel_bilinear(src_rgba, width, height, base_u - ca_u, base_v - ca_v, 0);
      float g = sample_channel_bilinear(src_rgba, width, height, base_u, base_v, 1);
      float b = sample_channel_bilinear(src_rgba, width, height, base_u + ca_u, base_v + ca_v, 2);
      const float a = src_rgba[(y * width + x) * 4 + 3];

      // Radial lens vignette correction (positive brightens corners, negative darkens)
      if (std::fabs(vignette_gain) > 0.001f) {
        const float gain = clampf(1.0f + vignette_gain * r2 * 2.2f, 0.25f, 2.2f);
        r *= gain;
        g *= gain;
        b *= gain;
      }

      const int32_t o = (y * width + x) * 4;
      dst_rgba[o] = static_cast<uint8_t>(clampf(r, 0.0f, 255.0f));
      dst_rgba[o + 1] = static_cast<uint8_t>(clampf(g, 0.0f, 255.0f));
      dst_rgba[o + 2] = static_cast<uint8_t>(clampf(b, 0.0f, 255.0f));
      dst_rgba[o + 3] = static_cast<uint8_t>(clampf(a, 0.0f, 255.0f));
    }
  }
  return 0;
}
