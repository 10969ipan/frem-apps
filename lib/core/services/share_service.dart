import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme/frem_tokens.dart';
import '../../app/theme/frem_typography.dart';
import '../engine/export_pipeline.dart';
import '../models/edit_config.dart';
import '../models/export_options.dart';
import '../models/photo_asset.dart';

/// Modern OS-native Share sheet & social sharing helper.
///
/// Never hijacks the Export screen — opens the platform share sheet directly
/// (WhatsApp, Instagram, Telegram, TikTok, X, Nearby Share, etc.) or shares
/// app / preset links and copies shareable links to clipboard.
abstract final class FremShareService {
  static const String appShareUrl = 'https://github.com/10969ipan/frem-apps';

  static String buildPresetShareCode(EditConfig config, String presetName) {
    final compact = {
      'name': presetName,
      'ev': double.parse(config.light.exposureEv.toStringAsFixed(2)),
      'ct': config.light.contrast.round(),
      'k': config.color.temperatureK,
      'sat': config.color.saturation.round(),
      'preset': config.preset.presetId,
      'int': (config.preset.intensity * 100).round(),
    };
    final b64 = base64Url.encode(utf8.encode(jsonEncode(compact)));
    return '$appShareUrl#preset=$b64';
  }

  /// Opens a clean bottom share menu (like modern mobile apps) offering:
  /// 1. Share edited image file directly to WhatsApp / IG / Sosmed (OS Share Sheet)
  /// 2. Share preset link / text to other apps (OS Share Sheet)
  /// 3. Copy shareable preset & app link to clipboard
  static Future<void> showPhotoShareSheet({
    required BuildContext context,
    required PhotoAsset photo,
    required EditConfig config,
    String? readyFilePath,
    ExportOptions options = const ExportOptions(
      format: ExportFormat.jpeg,
      resolution: ExportResolution.qhd2k,
      compressionQuality: 92,
    ),
  }) async {
    final scheme = Theme.of(context).colorScheme;
    final presetLink = buildPresetShareCode(config, photo.presetLabel);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: scheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(FremRadius.lg)),
      ),
      builder: (ctx) => _PhotoShareBottomSheet(
        photo: photo,
        config: config,
        readyFilePath: readyFilePath,
        options: options,
        presetLink: presetLink,
      ),
    );
  }

  /// Shares an already-rendered local image file (e.g. Collage or Export Done)
  /// directly via OS Share Sheet to WhatsApp, Instagram, Telegram, etc.
  static Future<bool> shareImageFile(
    String path, {
    String? caption,
  }) async {
    try {
      final f = File(path);
      if (!await f.exists()) return false;
      await Share.shareXFiles(
        [XFile(path)],
        text: caption ?? 'Diedit dengan Frem Studio · $appShareUrl',
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Shares multiple rendered image files at once via OS Share Sheet.
  static Future<bool> shareMultipleFiles(
    List<String> paths, {
    String? caption,
  }) async {
    try {
      final valid = paths
          .where((p) => File(p).existsSync())
          .map(XFile.new)
          .toList();
      if (valid.isEmpty) return false;
      await Share.shareXFiles(
        valid,
        text: caption ?? 'Diedit dengan Frem Studio · $appShareUrl',
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Shares a text/URL link via OS Share Sheet (WhatsApp, X, Telegram, etc.).
  static Future<void> shareLink({
    required String text,
    String? subject,
  }) async {
    await Share.share(text, subject: subject);
  }
}

class _PhotoShareBottomSheet extends StatefulWidget {
  const _PhotoShareBottomSheet({
    required this.photo,
    required this.config,
    required this.readyFilePath,
    required this.options,
    required this.presetLink,
  });

  final PhotoAsset photo;
  final EditConfig config;
  final String? readyFilePath;
  final ExportOptions options;
  final String presetLink;

  @override
  State<_PhotoShareBottomSheet> createState() => _PhotoShareBottomSheetState();
}

class _PhotoShareBottomSheetState extends State<_PhotoShareBottomSheet> {
  bool _preparing = false;
  double _prepProgress = 0;

  Future<void> _sharePhotoToApps() async {
    setState(() {
      _preparing = true;
      _prepProgress = 0.08;
    });
    try {
      var targetPath = widget.readyFilePath;
      if (targetPath == null || !File(targetPath).existsSync()) {
        // Render quick shareable image in temp folder WITHOUT saving duplicate to gallery
        final res = await FremExportPipeline().export(
          asset: widget.photo,
          config: widget.config,
          options: widget.options,
          saveToGallery: false,
          onProgress: (p, _) {
            if (mounted) setState(() => _prepProgress = p);
          },
        );
        targetPath = res.outputPath;
      }

      if (mounted) Navigator.of(context).pop();
      await FremShareService.shareImageFile(
        targetPath,
        caption:
            '${widget.photo.title} · Preset ${widget.photo.presetLabel} di Frem Studio\n${FremShareService.appShareUrl}',
      );
    } catch (_) {
      if (mounted) {
        setState(() => _preparing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menyiapkan foto untuk dibagikan.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(FremRadius.full),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Bagikan',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                Text(
                  widget.photo.presetLabel,
                  style: FremTypography.mono(
                    fontSize: 11,
                    color: scheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Kirim foto hasil edit atau tautan preset ke WhatsApp, Instagram, Telegram, dan aplikasi lainnya.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),

            if (_preparing) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Menyiapkan foto untuk dibagikan...',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        Text(
                          '${(_prepProgress * 100).round()}%',
                          style: FremTypography.mono(
                            fontSize: 11,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(FremRadius.full),
                      child: LinearProgressIndicator(
                        value: _prepProgress,
                        minHeight: 5,
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              _ShareActionTile(
                icon: Icons.send_rounded,
                title: 'Bagikan Foto ke Sosmed / Aplikasi',
                subtitle: 'WhatsApp, Instagram, Telegram, X, Nearby Share, dll.',
                highlighted: true,
                onTap: _sharePhotoToApps,
              ),
              const SizedBox(height: 8),
              _ShareActionTile(
                icon: Icons.link_rounded,
                title: 'Bagikan Tautan Preset & Aplikasi',
                subtitle: 'Kirim link preset "${widget.photo.presetLabel}" via chat atau sosmed',
                onTap: () async {
                  Navigator.of(context).pop();
                  await FremShareService.shareLink(
                    subject: 'Preset ${widget.photo.presetLabel} — Frem Studio',
                    text:
                        'Coba preset "${widget.photo.presetLabel}" dari Frem Studio!\n${widget.presetLink}',
                  );
                },
              ),
              const SizedBox(height: 8),
              _ShareActionTile(
                icon: Icons.copy_rounded,
                title: 'Salin Tautan',
                subtitle: FremShareService.appShareUrl,
                onTap: () async {
                  await Clipboard.setData(
                    ClipboardData(text: widget.presetLink),
                  );
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Tautan preset & Frem berhasil disalin.'),
                      ),
                    );
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShareActionTile extends StatelessWidget {
  const _ShareActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(FremRadius.md),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: highlighted
              ? scheme.primaryContainer
              : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.md),
          border: Border.all(
            color: highlighted
                ? scheme.primaryContainer
                : scheme.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: highlighted
                  ? scheme.onPrimaryContainer
                  : scheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: highlighted
                              ? scheme.onPrimaryContainer
                              : scheme.onSurface,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: highlighted
                              ? scheme.onPrimaryContainer
                                  .withValues(alpha: 0.78)
                              : scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: highlighted
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
