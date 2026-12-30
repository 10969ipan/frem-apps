import 'dart:io';

import 'package:flutter/services.dart';

abstract final class BackgroundExport {
  static const channel = MethodChannel('com.frem.frem/export');

  static Future<T> run<T>(
    Future<T> Function() work, {
    bool enabled = true,
  }) async {
    if (!enabled || !Platform.isAndroid) return work();
    return withService(work);
  }

  static Future<T> withService<T>(Future<T> Function() work) async {
    var started = false;
    try {
      started = await channel.invokeMethod<bool>('begin') ?? false;
    } on PlatformException {
      // Android may deny a foreground service if the app is already hidden.
    } on MissingPluginException {
      // Older hosts can still export in the foreground.
    }
    try {
      return await work();
    } finally {
      if (started) {
        try {
          await channel.invokeMethod<void>('end');
        } on PlatformException {
          // Preserve the actual export outcome.
        } on MissingPluginException {
          // The engine has already detached.
        }
      }
    }
  }
}
