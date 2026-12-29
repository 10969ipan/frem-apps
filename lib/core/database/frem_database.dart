import '../models/edit_config.dart';

/// Local SQLite repository contract (implemented with Drift/SQLite in Phase 1).
///
/// Persists non-destructive edit sessions (JSON), custom LUT presets,
/// and photo index flags (`RAW`, `Diedit`, `Tanpa Latar`).
abstract interface class FremDatabase {
  Future<void> saveEditSession(String photoId, EditConfig config);
  Future<EditConfig?> loadEditSession(String photoId);
  Future<void> saveCustomPreset(String name, EditConfig config);
}
