#include "frem_engine.h"

#include <cmath>
#include <cstring>
#include <vector>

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

  const int32_t total = width * height;
  std::vector<float> luma(static_cast<size_t>(total));
  for (int32_t i = 0; i < total; ++i) {
    const int32_t o = i * 4;
    luma[static_cast<size_t>(i)] =
        0.2126f * rgba[o] + 0.7152f * rgba[o + 1] + 0.0722f * rgba[o + 2];
  }

  double weighted_sum = 0.0;
  double total_weight = 0.0;
  constexpr double kRadToDeg = 180.0 / 3.14159265358979323846;

  for (int32_t y = 1; y < height - 1; ++y) {
    for (int32_t x = 1; x < width - 1; ++x) {
      const float tl = luma[static_cast<size_t>((y - 1) * width + (x - 1))];
      const float tc = luma[static_cast<size_t>((y - 1) * width + x)];
      const float tr = luma[static_cast<size_t>((y - 1) * width + (x + 1))];
      const float ml = luma[static_cast<size_t>(y * width + (x - 1))];
      const float mr = luma[static_cast<size_t>(y * width + (x + 1))];
      const float bl = luma[static_cast<size_t>((y + 1) * width + (x - 1))];
      const float bc = luma[static_cast<size_t>((y + 1) * width + x)];
      const float br = luma[static_cast<size_t>((y + 1) * width + (x + 1))];

      const float gx = -tl + tr - 2.0f * ml + 2.0f * mr - bl + br;
      const float gy = -tl - 2.0f * tc - tr + bl + 2.0f * bc + br;
      const double mag = std::sqrt(static_cast<double>(gx * gx + gy * gy));
      if (mag < 65.0) continue;

      double deg = std::atan2(static_cast<double>(gy), static_cast<double>(gx)) * kRadToDeg - 90.0;
      while (deg <= -45.0) deg += 90.0;
      while (deg > 45.0) deg -= 90.0;

      if (std::fabs(deg) <= 12.0) {
        weighted_sum += deg * mag;
        total_weight += mag;
      }
    }
  }

  if (total_weight < 1200.0) return 0.0f;
  double correction = -(weighted_sum / total_weight);
  if (correction < -12.0) correction = -12.0;
  if (correction > 12.0) correction = 12.0;
  if (std::fabs(correction) < 0.35) return 0.0f;
  return static_cast<float>(std::round(correction * 10.0) / 10.0);
}
