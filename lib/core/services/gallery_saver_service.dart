import 'dart:io';
import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

class GallerySaveOutcome {
  const GallerySaveOutcome({
    required this.saved,
    required this.localPath,
    this.albumName,
    this.errorMessage,
  });

  final bool saved;
  final String localPath;
  final String? albumName;
  final String? errorMessage;
}

/// Multi-layer entry-level-safe gallery saver supporting Android 9–17 & iOS.
///
/// Strategy:
/// 1. Writes output file cleanly to temp cache directory (`frem_exports`).
/// 2. Tries `Gal.putImageBytes(..., album: 'Frem')`.
/// 3. If OEM scoped storage rejects custom album creation, retries `Gal.putImageBytes(...)`
///    directly into the primary Pictures/Gallery directory.
/// 4. Final fallback uses `PhotoManager.editor.saveImage(...)` so saves never fail silently.
abstract final class FremGallerySaver {
  static Future<GallerySaveOutcome> saveImageBytes({
    required Uint8List bytes,
    required String fileName,
    String album = 'Frem',
  }) async {
    String localPath = fileName;
    try {
      final dir = await getTemporaryDirectory();
      final outDir =
          Directory('${dir.path}${Platform.pathSeparator}frem_exports');
      if (!await outDir.exists()) {
        await outDir.create(recursive: true);
      }
      localPath = '${outDir.path}${Platform.pathSeparator}$fileName';
      await File(localPath).writeAsBytes(bytes, flush: true);
    } catch (_) {}

    if (!Platform.isAndroid && !Platform.isIOS) {
      return GallerySaveOutcome(
        saved: false,
        localPath: localPath,
        errorMessage: 'Penyimpanan galeri hanya tersedia di Android & iOS.',
      );
    }

    String? lastError;

    // Layer 1: Gal into dedicated "Frem" album
    try {
      var hasAccess = await Gal.hasAccess(toAlbum: true);
      if (!hasAccess) {
        hasAccess = await Gal.requestAccess(toAlbum: true);
      }
      if (hasAccess) {
        await Gal.putImageBytes(bytes, name: fileName, album: album);
        return GallerySaveOutcome(
          saved: true,
          localPath: localPath,
          albumName: album,
        );
      }
    } catch (e) {
      lastError = e.toString();
    }

    // Layer 2: Gal into default system gallery without custom album restriction
    try {
      var hasAccess = await Gal.hasAccess(toAlbum: false);
      if (!hasAccess) {
        hasAccess = await Gal.requestAccess(toAlbum: false);
      }
      if (hasAccess) {
        await Gal.putImageBytes(bytes, name: fileName);
        return GallerySaveOutcome(
          saved: true,
          localPath: localPath,
          albumName: 'Galeri',
        );
      }
    } catch (e) {
      lastError = e.toString();
    }

    // Layer 3: PhotoManager MediaStore / PhotoKit native fallback
    try {
      final perm = await PhotoManager.requestPermissionExtend();
      if (perm.isAuth || perm.hasAccess) {
        final savedEntity = await PhotoManager.editor.saveImage(
          bytes,
          filename: fileName,
          title: fileName.replaceAll(RegExp(r'\.[^.]+$'), ''),
          relativePath: Platform.isAndroid ? 'Pictures/$album' : null,
        );
        if (savedEntity.id.isNotEmpty) {
          return GallerySaveOutcome(
            saved: true,
            localPath: localPath,
            albumName: album,
          );
        }
      }
    } catch (e) {
      lastError = e.toString();
    }

    return GallerySaveOutcome(
      saved: false,
      localPath: localPath,
      errorMessage: lastError ?? 'Izin penyimpanan galeri belum diberikan.',
    );
  }
}
