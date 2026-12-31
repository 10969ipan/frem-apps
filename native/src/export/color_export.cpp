#include "frem_engine.h"

#include <algorithm>
#include <cmath>
#include <thread>
#if defined(__aarch64__)
#include <arm_neon.h>
#endif

namespace {
double unit(double x) { return std::clamp(x, 0.0, 1.0); }
double luma(const double* c) {
  return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}

struct Grade {
  const double* p;
  uint8_t lut[3][256];
  bool independent;

  double tone(double v, int channel) const {
    v = unit((v - 0.5) * p[5] + 0.5);
    const double t = v * 3;
    const int i = std::min(2, static_cast<int>(t));
    const double* b = p + 8 + 4 * channel + i;
    const double bias = b[0] + (b[1] - b[0]) * (t - i);
    return unit(p[20 + static_cast<int>(std::round(v * 255))] / 255 + bias);
  }

  explicit Grade(const double* params) : p(params),
      independent(!p[3] && !p[4] && !p[6] && !p[7] && !p[276]) {
    if (independent) {
      for (int k = 0; k < 3; ++k)
        for (int i = 0; i < 256; ++i)
          lut[k][i] = static_cast<uint8_t>(tone(i / 255.0 * p[k], k) * 255);
    }
  }

#if defined(__aarch64__)
  uint8x16_t lookup(uint8x16_t index, int channel) const {
    auto result = vdupq_n_u8(0);
    for (int offset = 0; offset < 256; offset += 64) {
      const auto table = vld1q_u8_x4(lut[channel] + offset);
      result = vqtbx4q_u8(result, table, vsubq_u8(index, vdupq_n_u8(offset)));
    }
    return result;
  }
#endif

  void run(uint8_t* data, int n, int stride) const {
    if (independent) {
#if defined(__aarch64__)
      for (; n >= 16; n -= 16, data += stride * 16) {
        if (stride == 4) {
          auto block = vld4q_u8(data);
          for (int k = 0; k < 3; ++k) block.val[k] = lookup(block.val[k], k);
          vst4q_u8(data, block);
        } else {
          auto block = vld3q_u8(data);
          for (int k = 0; k < 3; ++k) block.val[k] = lookup(block.val[k], k);
          vst3q_u8(data, block);
        }
      }
#endif
      for (; n > 0; --n, data += stride)
        for (int k = 0; k < 3; ++k) data[k] = lut[k][data[k]];
      return;
    }
    for (; n > 0; --n, data += stride) {
      double c[3];
      for (int k = 0; k < 3; ++k) c[k] = data[k] / 255.0 * p[k];
      const double y = unit(luma(c));
      const double sh = p[3] * 0.55 * ((1-y) * (1-y));
      const double hi = p[4] * 0.40 * (y*y);
      for (int k = 0; k < 3; ++k) {
        const double v = c[k];
        c[k] = tone(v + (v * sh + (1-v) * hi), k);
      }
      const double lum = luma(c);
      const auto bounds = std::minmax_element(c, c + 3);
      const double sat = std::max(0.0, 1 + p[6] + p[7] * (1 - (*bounds.second - *bounds.first)));
      for (double& v : c) v = unit(lum + (v - lum) * sat);
      if (p[276] > 0) {
        const double film[] = {(c[0]*1.06 + 0.015 - 0.5)*1.12 + 0.5,
                               (c[1]*1.01 - 0.5)*1.12 + 0.5,
                               (c[2]*0.91 + 0.025 - 0.5)*1.12 + 0.5};
        const double l = luma(film);
        for (int k = 0; k < 3; ++k) {
          const double target = unit(l + (film[k] - l)*0.94);
          c[k] = unit(c[k] + (target - c[k])*p[276]);
        }
      }
      for (int k = 0; k < 3; ++k) data[k] = static_cast<uint8_t>(c[k] * 255);
    }
  }
};
}  // namespace

int32_t frem_export_color_v1(uint8_t* pixels, int32_t count, int32_t channels, const double* params) {
  if (!pixels || !params || count <= 0 || count > 524288 || (channels != 3 && channels != 4)) return -1;
  for (int i = 0; i < 277; ++i)
    if (!std::isfinite(params[i]) || std::abs(params[i]) > 1e6) return -1;
  const Grade grade(params);
  if (!grade.independent && count >= 131072 && std::thread::hardware_concurrency() >= 2) {
    const int half = count / 2;
    std::thread worker;
    try {
      worker = std::thread([&] { grade.run(pixels, half, channels); });
    } catch (...) {
      grade.run(pixels, count, channels);
      return 0;
    }
    grade.run(pixels + half * channels, count - half, channels);
    worker.join();
  } else {
    grade.run(pixels, count, channels);
  }
  return 0;
}
