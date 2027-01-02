import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const installedBuild = 7;
const installedVersion = '1.4.0-beta.2';
const newsAsset = 'docs/updates.json';
const _feed =
    'https://raw.githubusercontent.com/10969ipan/frem-apps/main/$newsAsset';

class FremRelease {
  final int build;
  final String version;
  final Map<String, String> news;
  FremRelease.fromJson(Map<String, dynamic> data)
    : build = data['build'] as int,
      version = data['version'] as String,
      news = Map<String, String>.from(data['news'] as Map) {
    if (build < 1 ||
        !RegExp(r'^\d+\.\d+\.\d+(-beta\.\d+)?$').hasMatch(version) ||
        news['en'] == null ||
        news.values.any((s) => s.trim().isEmpty || s.length > 200)) {
      throw const FormatException('Invalid release');
    }
  }
  bool get newer => build > installedBuild && version != installedVersion;
  String message(String locale) => news[locale] ?? news['en']!;
}

Future<String> _fetch() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    Future<String> request() async {
      final req = await client.getUrl(Uri.parse(_feed));
      req.followRedirects = false;
      final response = await req.close();
      if (response.statusCode != 200) {
        throw const HttpException('Feed unavailable');
      }
      final bytes = BytesBuilder();
      await for (final part in response) {
        if (bytes.length + part.length > 16384) throw const FormatException();
        bytes.add(part);
      }
      final body = utf8.decode(bytes.takeBytes());
      final release = FremRelease.fromJson(jsonDecode(body));
      // A documentation push can precede publication of the APK.
      if (release.newer) {
        final url = Uri.https(
          'github.com',
          '/10969ipan/frem-apps/releases/download/v${release.version}/frem-apps.apk',
        );
        final probe = await client.headUrl(url);
        final asset = await probe.close();
        await asset.drain<void>();
        if (asset.statusCode != 200) {
          throw const HttpException('APK unavailable');
        }
      }
      return body;
    }

    return await request().timeout(const Duration(seconds: 10));
  } finally {
    client.close(force: true);
  }
}

final updatesProvider = ChangeNotifierProvider((ref) => FremUpdates());

class FremUpdates extends ChangeNotifier {
  FremUpdates({this.fetch = _fetch});
  final Future<String> Function() fetch;
  FremRelease? release;
  bool busy = false, failed = false;
  static const cacheKey = 'frem_update_cache';
  static const installedKey = 'frem_last_opened_build';
  static const seenKey = 'frem_update_seen';
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> check({bool manual = false}) async {
    if (busy) return;
    busy = true;
    failed = false;
    _notify();
    try {
      final prefs = await SharedPreferences.getInstance();
      release ??= FremRelease.fromJson(
        jsonDecode(await rootBundle.loadString(newsAsset)),
      );
      final cached = prefs.getString(cacheKey);
      if (cached != null) {
        try {
          final entry = jsonDecode(cached);
          final result = FremRelease.fromJson(entry['data']);
          final elapsed =
              DateTime.now().millisecondsSinceEpoch - (entry['time'] as int);
          if (result.build >= installedBuild) {
            release = result;
            if (!manual &&
                elapsed >= 0 &&
                elapsed < Duration.millisecondsPerDay) {
              return;
            }
          }
        } catch (_) {
          await prefs.remove(cacheKey);
        }
      }
      final data = jsonDecode(await fetch());
      final result = FremRelease.fromJson(data);
      if (result.build < installedBuild) return;
      release = result;
      await prefs.setString(
        cacheKey,
        jsonEncode({
          'data': data,
          'time': DateTime.now().millisecondsSinceEpoch,
        }),
      );
    } catch (_) {
      failed = true;
    } finally {
      busy = false;
      _notify();
    }
  }

  // Keep installed release notes independent of the download recommendation.
  Future<FremRelease?> installedNews({required bool returning}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!returning) {
      await prefs.setInt(installedKey, installedBuild);
      return null;
    }
    if ((prefs.getInt(installedKey) ?? 0) >= installedBuild) return null;
    final item = FremRelease.fromJson(
      jsonDecode(await rootBundle.loadString(newsAsset)),
    );
    return item.build == installedBuild && item.version == installedVersion
        ? item
        : null;
  }

  Future<void> markInstalled() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(installedKey, installedBuild);
  }

  Future<bool> claimPrompt(FremRelease item, {bool Function()? ready}) async {
    if (!item.newer) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getInt(seenKey) ?? 0) >= item.build) return false;
      if (ready != null && !ready()) return false;
      return await prefs.setInt(seenKey, item.build);
    } catch (_) {
      return false;
    }
  }
}
