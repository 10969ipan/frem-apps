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

typedef enum FremImageFormat {
  FREM_FORMAT_JPEG = 0,
  FREM_FORMAT_PNG_TRANSPARENT = 1,
  FREM_FORMAT_WEBP = 2,
  FREM_FORMAT_DNG_RAW = 3
} FremImageFormat;

typedef enum FremColorSpace {
  FREM_COLOR_SPACE_SRGB = 0,
  FREM_COLOR_SPACE_DISPLAY_P3 = 1
} FremColorSpace;

typedef enum FremExportResolution {
  FREM_RES_ORIGINAL = 0,
  FREM_RES_4K = 1,
  FREM_RES_2K = 2,
  FREM_RES_WEB = 3
} FremExportResolution;

typedef enum FremBackgroundMode {
  FREM_BG_NONE = 0,
  FREM_BG_TRANSPARENT = 1,
  FREM_BG_BLACK = 2,
  FREM_BG_WHITE = 3,
  FREM_BG_BLUR = 4
} FremBackgroundMode;

typedef struct FremLightParams {
  float exposure_ev;   // -5.0 .. +5.0 EV
  float contrast;      // -100 .. +100
  float highlights;    // -100 .. +100
  float shadows;       // -100 .. +100
} FremLightParams;

typedef struct FremColorParams {
  float temperature_k; // 2000 .. 12000 K (default 5400K)
  float tint;          // -100 .. +100
  float saturation;    // -100 .. +100
  float vibrance;      // -100 .. +100
} FremColorParams;

typedef struct FremLensParams {
  float horizon_degrees;         // -45.0 .. +45.0
  bool lens_distortion_enabled;
  bool chromatic_aberration_fix;
} FremLensParams;

typedef struct FremPresetParams {
  int32_t lut_id;      // -1 = none
  float intensity;     // 0.0 .. 1.0
} FremPresetParams;

typedef struct FremBackgroundParams {
  FremBackgroundMode mode;
  float edge_smoothness; // 0.0 .. 1.0
} FremBackgroundParams;

typedef struct FremEditParams {
  FremLightParams light;
  FremColorParams color;
  FremLensParams lens;
  FremPresetParams preset;
  FremBackgroundParams background;
  bool show_original;  // Before / After toggle
} FremEditParams;

typedef struct FremHistogram {
  uint32_t red[256];
  uint32_t green[256];
  uint32_t blue[256];
  uint32_t luma[256];
} FremHistogram;

typedef struct FremExportConfig {
  const char* output_path;
  FremImageFormat format;
  FremExportResolution resolution;
  int32_t compression_quality; // 1 .. 100
  bool keep_transparency;
  bool include_exif;
  FremColorSpace color_space;
} FremExportConfig;

typedef void (*FremExportProgressCallback)(float progress, bool* cancel_flag, void* user_data);

// Lifecycle
FREM_API FremEngineHandle* frem_engine_create(int32_t max_preview_edge_px);
FREM_API void frem_engine_destroy(FremEngineHandle* handle);

// Session & Rendering
FREM_API int32_t frem_engine_load_image(FremEngineHandle* handle, const char* file_path);
FREM_API int32_t frem_engine_update_params(FremEngineHandle* handle, const FremEditParams* params);
FREM_API int32_t frem_engine_compute_histogram(FremEngineHandle* handle, FremHistogram* out_histogram);

// Full-Resolution Tiled Export
FREM_API int32_t frem_engine_export(
  FremEngineHandle* handle,
  const FremExportConfig* config,
  FremExportProgressCallback progress_cb,
  void* user_data
);

#ifdef __cplusplus
}
#endif

#endif // FREM_ENGINE_H
