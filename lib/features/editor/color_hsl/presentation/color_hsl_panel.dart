import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/frem_tokens.dart';
import '../../../../app/theme/frem_typography.dart';
import '../../../../core/engine/edit_history_controller.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/l10n/frem_l10n_ext.dart';
import '../../../../core/models/edit_config.dart';
import '../../../../core/widgets/frem_slider.dart';

enum _GradingWheelTarget { shadows, midtones, highlights }

/// Color Grading, Selective 8-Band HSL, and 3-Way Color Wheel panel (`editor_warna_hsl`).
class ColorHslPanel extends ConsumerStatefulWidget {
  const ColorHslPanel({this.basic = false, super.key});
  final bool basic;

  @override
  ConsumerState<ColorHslPanel> createState() => _ColorHslPanelState();
}

class _ColorHslPanelState extends ConsumerState<ColorHslPanel> {
  bool _grading3WayMode = false;
  _GradingWheelTarget _wheelTarget = _GradingWheelTarget.shadows;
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

    final activeBand = widget.basic ? null : _selectedBand;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Top header: Mode switch (Warna & HSL | Grading 3-Way) + Reset
        Row(
          children: [
            if (widget.basic)
              Text(l10n.tabColor)
            else
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(FremRadius.base),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ModeChip(
                      label: l10n.tabColor,
                      selected: !_grading3WayMode,
                      onTap: () => setState(() => _grading3WayMode = false),
                    ),
                    _ModeChip(
                      label: l10n.trColorGrading3Way,
                      selected: _grading3WayMode,
                      onTap: () => setState(() => _grading3WayMode = true),
                    ),
                  ],
                ),
              ),
            const Spacer(),
            GestureDetector(
              onTap: () {
                if (widget.basic) {
                  ctrl.update(
                    config.copyWith(
                      color: config.color.copyWith(
                        temperatureK: 5400,
                        tint: 0,
                        saturation: 0,
                        vibrance: 0,
                      ),
                    ),
                  );
                } else if (_grading3WayMode) {
                  ctrl.update(
                    config.copyWith(
                      colorGrading: const ColorGradingAdjustment(),
                    ),
                  );
                } else if (activeBand != null) {
                  ctrl.update(
                    config.copyWith(
                      color: config.color.withChannel(
                        activeBand,
                        const HslChannelAdjustment(),
                      ),
                    ),
                  );
                } else {
                  ctrl.update(config.copyWith(color: const ColorAdjustment()));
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
        const SizedBox(height: FremSpacing.gutterSm),

        if (!widget.basic && _grading3WayMode)
          _build3WayGrading(context, l10n, config, ctrl, beginDrag, endDrag)
        else ...[
          if (!widget.basic)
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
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
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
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
          const SizedBox(height: FremSpacing.gutterSm),
          if (activeBand == null) ...[
            FremSlider(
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
            const SizedBox(height: 8),
            FremSlider(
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
            const SizedBox(height: 8),
            FremSlider(
              label: 'Saturasi',
              valueText: _signedInt(config.color.saturation),
              value: config.color.saturation,
              min: -100,
              max: 100,
              onChangeStart: (_) => beginDrag(),
              onChangeEnd: (_) => endDrag(),
              onChanged: (v) => ctrl.preview(
                config.copyWith(color: config.color.copyWith(saturation: v)),
              ),
            ),
            const SizedBox(height: 8),
            FremSlider(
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
      ],
    );
  }

  Widget _build3WayGrading(
    BuildContext context,
    AppLocalizations l10n,
    EditConfig config,
    EditHistoryController ctrl,
    VoidCallback beginDrag,
    VoidCallback endDrag,
  ) {
    final cg = config.colorGrading;
    final (double activeHue, double activeSat) = switch (_wheelTarget) {
      _GradingWheelTarget.shadows => (cg.shadowHue, cg.shadowSat),
      _GradingWheelTarget.midtones => (cg.midtoneHue, cg.midtoneSat),
      _GradingWheelTarget.highlights => (cg.highlightHue, cg.highlightSat),
    };

    void updateWheel(double hue, double sat) {
      final nextCg = switch (_wheelTarget) {
        _GradingWheelTarget.shadows => cg.copyWith(
          shadowHue: hue,
          shadowSat: sat,
        ),
        _GradingWheelTarget.midtones => cg.copyWith(
          midtoneHue: hue,
          midtoneSat: sat,
        ),
        _GradingWheelTarget.highlights => cg.copyWith(
          highlightHue: hue,
          highlightSat: sat,
        ),
      };
      ctrl.preview(config.copyWith(colorGrading: nextCg));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _GradeZoneTab(
                label: l10n.trShadowsShort,
                hue: cg.shadowHue,
                sat: cg.shadowSat,
                selected: _wheelTarget == _GradingWheelTarget.shadows,
                onTap: () =>
                    setState(() => _wheelTarget = _GradingWheelTarget.shadows),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _GradeZoneTab(
                label: l10n.trMidtonesShort,
                hue: cg.midtoneHue,
                sat: cg.midtoneSat,
                selected: _wheelTarget == _GradingWheelTarget.midtones,
                onTap: () =>
                    setState(() => _wheelTarget = _GradingWheelTarget.midtones),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _GradeZoneTab(
                label: l10n.trHighlightsShort,
                hue: cg.highlightHue,
                sat: cg.highlightSat,
                selected: _wheelTarget == _GradingWheelTarget.highlights,
                onTap: () => setState(
                  () => _wheelTarget = _GradingWheelTarget.highlights,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _ColorGradeWheel(
              size: 108,
              hueDeg: activeHue,
              saturation: activeSat,
              onDragStart: beginDrag,
              onDragEnd: endDrag,
              onChanged: updateWheel,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FremSlider(
                    compact: true,
                    label: 'Hue',
                    valueText: '${activeHue.round()}°',
                    value: activeHue,
                    min: 0,
                    max: 360,
                    onChangeStart: (_) => beginDrag(),
                    onChangeEnd: (_) => endDrag(),
                    onChanged: (v) => updateWheel(v, activeSat),
                  ),
                  const SizedBox(height: 6),
                  FremSlider(
                    compact: true,
                    label: 'Saturasi',
                    valueText: '${activeSat.round()}%',
                    value: activeSat,
                    min: 0,
                    max: 100,
                    onChangeStart: (_) => beginDrag(),
                    onChangeEnd: (_) => endDrag(),
                    onChanged: (v) => updateWheel(activeHue, v),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FremSlider(
          label: l10n.trBalanceLabel,
          valueText: _signedInt(cg.balance),
          value: cg.balance,
          min: -100,
          max: 100,
          onChangeStart: (_) => beginDrag(),
          onChangeEnd: (_) => endDrag(),
          onChanged: (v) => ctrl.preview(
            config.copyWith(colorGrading: cg.copyWith(balance: v)),
          ),
        ),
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
        const SizedBox(height: 8),
        FremSlider(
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
        const SizedBox(height: 8),
        FremSlider(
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
      ],
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: FremMotion.stateChange,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? scheme.surfaceContainerHighest : Colors.transparent,
          borderRadius: BorderRadius.circular(FremRadius.sm + 2),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _GradeZoneTab extends StatelessWidget {
  const _GradeZoneTab({
    required this.label,
    required this.hue,
    required this.sat,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final double hue;
  final double sat;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final swatch = HSVColor.fromAHSV(
      1.0,
      hue.clamp(0.0, 360.0),
      (sat / 100.0).clamp(0.0, 1.0),
      1.0,
    ).toColor();
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: FremMotion.stateChange,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(FremRadius.full),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: sat > 1
                    ? swatch
                    : scheme.onSurfaceVariant.withValues(alpha: 0.3),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
              ),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 10.5,
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorGradeWheel extends StatelessWidget {
  const _ColorGradeWheel({
    required this.size,
    required this.hueDeg,
    required this.saturation,
    required this.onDragStart,
    required this.onDragEnd,
    required this.onChanged,
  });

  final double size;
  final double hueDeg;
  final double saturation;
  final VoidCallback onDragStart;
  final VoidCallback onDragEnd;
  final void Function(double hueDeg, double saturation) onChanged;

  void _emit(Offset localPos) {
    final radius = size * 0.5;
    final dx = localPos.dx - radius;
    final dy = localPos.dy - radius;
    final dist = math.sqrt(dx * dx + dy * dy);
    final normR = (dist / (radius - 6)).clamp(0.0, 1.0);
    var deg = math.atan2(dy, dx) * 180.0 / math.pi;
    if (deg < 0) deg += 360.0;
    onChanged(deg, normR * 100.0);
  }

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.5;
    final rad = hueDeg * math.pi / 180.0;
    final puckDist = (saturation / 100.0).clamp(0.0, 1.0) * (radius - 8);
    final puckPos = Offset(
      radius + math.cos(rad) * puckDist,
      radius + math.sin(rad) * puckDist,
    );
    final activeColor = HSVColor.fromAHSV(
      1.0,
      hueDeg.clamp(0.0, 360.0),
      (saturation / 100.0).clamp(0.0, 1.0),
      1.0,
    ).toColor();

    return GestureDetector(
      onPanStart: (d) {
        onDragStart();
        _emit(d.localPosition);
      },
      onPanUpdate: (d) => _emit(d.localPosition),
      onPanEnd: (_) => onDragEnd(),
      onTapDown: (d) {
        onDragStart();
        _emit(d.localPosition);
        onDragEnd();
      },
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _WheelPainter(puckPos: puckPos, activeColor: activeColor),
          child: Center(
            child: Text(
              '${saturation.round()}%',
              style: FremTypography.mono(
                fontSize: 9,
                color: Colors.white.withValues(alpha: 0.72),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  const _WheelPainter({required this.puckPos, required this.activeColor});

  final Offset puckPos;
  final Color activeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final r = size.shortestSide * 0.5;
    final rect = Rect.fromCircle(center: center, radius: r);

    // Hue ring sweep gradient + neutral radial core
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFFF3B30),
            Color(0xFFFFCC00),
            Color(0xFF34C759),
            Color(0xFF00C7BE),
            Color(0xFF007AFF),
            Color(0xFFAF52DE),
            Color(0xFFFF3B30),
          ],
        ).createShader(rect),
    );
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF272A33),
            const Color(0xFF272A33).withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
    // Subtle center crosshair
    final cross = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(center.dx - 5, center.dy),
      Offset(center.dx + 5, center.dy),
      cross,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - 5),
      Offset(center.dx, center.dy + 5),
      cross,
    );

    // Outer subtle ring
    canvas.drawCircle(
      center,
      r - 0.8,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Line from center to active puck
    canvas.drawLine(
      center,
      puckPos,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 1.1,
    );

    // Active color puck
    canvas.drawCircle(puckPos, 7.5, Paint()..color = activeColor);
    canvas.drawCircle(
      puckPos,
      7.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) =>
      oldDelegate.puckPos != puckPos || oldDelegate.activeColor != activeColor;
}
