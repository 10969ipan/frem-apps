import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

/// Color Grading & Selective HSL panel (`editor_warna_hsl`).
class ColorHslPanel extends ConsumerStatefulWidget {
  const ColorHslPanel({super.key});

  @override
  ConsumerState<ColorHslPanel> createState() => _ColorHslPanelState();
}

class _ColorHslPanelState extends ConsumerState<ColorHslPanel> {
  HslColorBand? _selectedBand;
  EditConfig? _dragStart;

  static const _bands = [
    (band: HslColorBand.blue, label: 'Biru', color: Color(0xFF3B82F6)),
    (band: HslColorBand.orange, label: 'Oranye', color: Color(0xFFF97316)),
    (band: HslColorBand.green, label: 'Hijau', color: Color(0xFF22C55E)),
    (band: HslColorBand.red, label: 'Merah', color: Color(0xFFEF4444)),
    (band: HslColorBand.yellow, label: 'Kuning', color: Color(0xFFEAB308)),
    (band: HslColorBand.aqua, label: 'Aqua', color: Color(0xFF06B6D4)),
    (band: HslColorBand.purple, label: 'Ungu', color: Color(0xFFA855F7)),
    (band: HslColorBand.magenta, label: 'Magenta', color: Color(0xFFEC4899)),
  ];

  String _signedInt(double v) {
    final n = v.round();
    return n > 0 ? '+$n' : '$n';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final config = ref.watch(editHistoryProvider).current;
    final ctrl = ref.read(editHistoryProvider.notifier);

    void beginDrag() => _dragStart = config;
    void endDrag() {
      if (_dragStart != null) {
        ctrl.pushUndoSnapshot(_dragStart!);
        _dragStart = null;
      }
    }

    final activeBand = _selectedBand;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              l10n.colorGradingHsl,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const Spacer(),
            GestureDetector(
              onTap: () {
                if (activeBand != null) {
                  ctrl.update(
                    config.copyWith(
                      color: config.color.withChannel(
                        activeBand,
                        const HslChannelAdjustment(),
                      ),
                    ),
                  );
                } else {
                  ctrl.update(
                    config.copyWith(color: const ColorAdjustment()),
                  );
                }
              },
              child: Text(
                l10n.resetLabel,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
          ],
        ),
        const SizedBox(height: FremSpacing.gutterXs),
        SizedBox(
          height: 28,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _bands.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              final item = _bands[index];
              final isSelected = activeBand == item.band;
              final ch = config.color.channelFor(item.band);
              final isModified =
                  ch.hue != 0 || ch.saturation != 0 || ch.luminance != 0;
              return GestureDetector(
                onTap: () => setState(() {
                  _selectedBand = isSelected ? null : item.band;
                }),
                child: AnimatedContainer(
                  duration: FremMotion.stateChange,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? scheme.primaryContainer
                        : scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(FremRadius.full),
                    border: Border.all(
                      color: isSelected
                          ? scheme.primaryContainer
                          : (isModified
                              ? scheme.primary
                              : scheme.outlineVariant),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? scheme.onPrimaryContainer
                              : item.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        item.label,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: isSelected
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: FremSpacing.gutterXs),

        if (activeBand == null) ...[
          Row(
            children: [
              Expanded(
                child: FremSlider(
                  compact: true,
                  label: l10n.temperatureLabel,
                  valueText: '${config.color.temperatureK}K',
                  value: config.color.temperatureK.toDouble(),
                  min: 2000,
                  max: 10000,
                  onChangeStart: (_) => beginDrag(),
                  onChangeEnd: (_) => endDrag(),
                  onChanged: (v) => ctrl.preview(
                    config.copyWith(
                      color: config.color.copyWith(temperatureK: v.round()),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: FremSpacing.gutterSm),
              Expanded(
                child: FremSlider(
                  compact: true,
                  label: 'Tint',
                  valueText: _signedInt(config.color.tint),
                  value: config.color.tint,
                  min: -100,
                  max: 100,
                  onChangeStart: (_) => beginDrag(),
                  onChangeEnd: (_) => endDrag(),
                  onChanged: (v) => ctrl.preview(
                    config.copyWith(color: config.color.copyWith(tint: v)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: FremSlider(
                  compact: true,
                  label: 'Saturasi',
                  valueText: _signedInt(config.color.saturation),
                  value: config.color.saturation,
                  min: -100,
                  max: 100,
                  onChangeStart: (_) => beginDrag(),
                  onChangeEnd: (_) => endDrag(),
                  onChanged: (v) => ctrl.preview(
                    config.copyWith(
                      color: config.color.copyWith(saturation: v),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: FremSpacing.gutterSm),
              Expanded(
                child: FremSlider(
                  compact: true,
                  label: 'Vibrance',
                  valueText: _signedInt(config.color.vibrance),
                  value: config.color.vibrance,
                  min: -100,
                  max: 100,
                  onChangeStart: (_) => beginDrag(),
                  onChangeEnd: (_) => endDrag(),
                  onChanged: (v) => ctrl.preview(
                    config.copyWith(color: config.color.copyWith(vibrance: v)),
                  ),
                ),
              ),
            ],
          ),
        ] else ...[
          _buildHslBandSliders(
            band: activeBand,
            channel: config.color.channelFor(activeBand),
            config: config,
            ctrl: ctrl,
            beginDrag: beginDrag,
            endDrag: endDrag,
          ),
        ],
      ],
    );
  }

  Widget _buildHslBandSliders({
    required HslColorBand band,
    required HslChannelAdjustment channel,
    required EditConfig config,
    required EditHistoryController ctrl,
    required VoidCallback beginDrag,
    required VoidCallback endDrag,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FremSlider(
          compact: true,
          label: 'Hue',
          valueText: _signedInt(channel.hue),
          value: channel.hue,
          min: -100,
          max: 100,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(
              color: config.color.withChannel(band, channel.copyWith(hue: v)),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: FremSlider(
                compact: true,
                label: 'Saturasi',
                valueText: _signedInt(channel.saturation),
                value: channel.saturation,
                min: -100,
                max: 100,
                onChangeStart: (_) => beginDrag(),
                onChangeEnd: (_) => endDrag(),
                onChanged: (v) => ctrl.preview(
                  config.copyWith(
                    color: config.color.withChannel(
                      band,
                      channel.copyWith(saturation: v),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: FremSpacing.gutterSm),
            Expanded(
              child: FremSlider(
                compact: true,
                label: 'Luminansi',
                valueText: _signedInt(channel.luminance),
                value: channel.luminance,
                min: -100,
                max: 100,
                onChangeStart: (_) => beginDrag(),
                onChangeEnd: (_) => endDrag(),
                onChanged: (v) => ctrl.preview(
                  config.copyWith(
                    color: config.color.withChannel(
                      band,
                      channel.copyWith(luminance: v),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
