import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../l10n/app_localizations.dart';
import '../l10n/frem_l10n_ext.dart';
import '../services/photo_library_provider.dart';
import '../services/app_startup.dart';

class CameraButton extends ConsumerWidget {
  const CameraButton({super.key});

  static const channel = MethodChannel('com.frem.frem/camera');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!Platform.isAndroid) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return IconButton(
      tooltip: l10n.trOpenCamera,
      icon: const Icon(Symbols.photo_camera_rounded, size: 22),
      onPressed: () async {
        final library = ref.read(photoLibraryProvider.notifier);
        var message = l10n.trCameraFailed;
        try {
          final path = await channel.invokeMethod<String>('capture', {
            'basic': ref.read(workspaceProvider) == WorkspaceMode.basic,
          });
          if (path == null) return;
          final asset = await library.importCameraPhoto(path);
          if (asset != null) {
            if (context.mounted) context.push('/editor/${asset.id}');
            return;
          }
        } on PlatformException catch (error) {
          if (error.code == 'busy') return;
          if (error.code == 'permission') message = l10n.trCameraPermission;
        } on MissingPluginException {
          // The Android host may predate the camera channel.
        }
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
      },
    );
  }
}
