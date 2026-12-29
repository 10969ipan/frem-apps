#include "frem_engine.h"

#include <cstring>
#include <string>

struct FremEngineHandle {
  int32_t max_preview_edge_px = 1280;
  std::string current_path;
  FremEditParams current_params{};
};

FremEngineHandle* frem_engine_create(int32_t max_preview_edge_px) {
  auto* handle = new FremEngineHandle();
  handle->max_preview_edge_px = max_preview_edge_px > 0 ? max_preview_edge_px : 1280;
  return handle;
}

void frem_engine_destroy(FremEngineHandle* handle) {
  delete handle;
}

int32_t frem_engine_load_image(FremEngineHandle* handle, const char* file_path) {
  if (!handle || !file_path) return -1;
  handle->current_path = file_path;
  // TODO(Phase 1): Decode proxy image (embedded JPEG / half-size LibRaw for DNG) and upload GPU texture.
  return 0;
}

int32_t frem_engine_update_params(FremEngineHandle* handle, const FremEditParams* params) {
  if (!handle || !params) return -1;
  handle->current_params = *params;
  // TODO(Phase 1): Trigger GPU shader pass into FlutterTexture target.
  return 0;
}

int32_t frem_engine_compute_histogram(FremEngineHandle* handle, FremHistogram* out_histogram) {
  if (!handle || !out_histogram) return -1;
  std::memset(out_histogram, 0, sizeof(FremHistogram));
  // TODO(Phase 1): Compute 256-bin RGB+Luma histogram from 160x160 downsampled output buffer.
  return 0;
}

int32_t frem_engine_export(
    FremEngineHandle* handle,
    const FremExportConfig* config,
    FremExportProgressCallback progress_cb,
    void* user_data) {
  if (!handle || !config || !config->output_path) return -1;
  bool cancel = false;
  if (progress_cb) {
    progress_cb(0.0f, &cancel, user_data);
    if (cancel) return 1;
    // TODO(Phase 1): Tiled 1024x1024 full-res render + Display P3 ICC + EXIF + codec encode.
    progress_cb(1.0f, &cancel, user_data);
  }
  return 0;
}
