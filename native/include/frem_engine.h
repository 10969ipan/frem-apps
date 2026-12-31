#ifndef FREM_ENGINE_H
#define FREM_ENGINE_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32)
  #define FREM_API __declspec(dllexport)
#else
  #define FREM_API __attribute__((visibility("default"))) __attribute__((used))
#endif

typedef struct FremEngineHandle FremEngineHandle;

typedef struct FremHistogram {
  uint32_t red[256];
  uint32_t green[256];
  uint32_t blue[256];
  uint32_t luma[256];
} FremHistogram;

typedef struct FremDngInfo {
  bool is_valid_tiff;
  bool is_dng;
  uint8_t dng_version[4];
  int32_t preview_offset;
  int32_t preview_length;
  float as_shot_neutral[3];
  bool has_as_shot_neutral;
} FremDngInfo;

// Phase 2 Native C++17 FFI API
FREM_API int32_t frem_engine_version(void);

// In-place RGB8/RGBA8. Parameters: RGB gains, shadows, highlights, contrast,
// saturation, vibrance, 3 x 4 curve biases, 256 master curve samples, Filmic mix.
FREM_API int32_t frem_export_color_v1(
  uint8_t* pixels, int32_t count, int32_t channels, const double* params
);

FREM_API int32_t frem_compute_histogram_rgba(
  const uint8_t* rgba,
  int32_t pixel_count,
  FremHistogram* out_histogram
);

FREM_API float frem_estimate_horizon_deg(
  const uint8_t* rgba,
  int32_t width,
  int32_t height
);

FREM_API int32_t frem_parse_dng_header(
  const uint8_t* data,
  int32_t byte_len,
  FremDngInfo* out_info
);

FREM_API int32_t frem_apply_lens_optics_rgba(
  const uint8_t* src_rgba,
  uint8_t* dst_rgba,
  int32_t width,
  int32_t height,
  float distortion_k1,
  float ca_strength,
  float vignette_gain
);

#ifdef __cplusplus
}
#endif

#endif // FREM_ENGINE_H
