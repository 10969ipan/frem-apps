import 'dart:math' as math;
import 'package:flutter/material.dart';

Future<int?> pickColor(BuildContext context, int initial) => showDialog<int>(
  context: context,
  builder: (_) => FremColorWheel(initial: initial),
);

class FremColorWheel extends StatefulWidget {
  const FremColorWheel({super.key, required this.initial});
  final int initial;
  @override
  State<FremColorWheel> createState() => _WheelState();
}

class _WheelState extends State<FremColorWheel> {
  late HSVColor hsv = HSVColor.fromColor(Color(widget.initial));
  late final hex = TextEditingController(text: code);
  bool manual = false, valid = true;
  String get code => hsv
      .toColor()
      .toARGB32()
      .toRadixString(16)
      .padLeft(8, '0')
      .substring(2)
      .toUpperCase();
  void change(HSVColor v) => setState(() {
    hsv = v;
    hex.text = code;
    valid = true;
  });
  @override
  void dispose() {
    hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = MaterialLocalizations.of(context);
    final id = Localizations.localeOf(context).languageCode == 'id';
    return AlertDialog(
      scrollable: true,
      title: Row(
        children: [
          Expanded(child: Text(id ? 'Pilih warna' : 'Choose color')),
          Container(
            width: 42,
            height: 30,
            decoration: BoxDecoration(
              color: hsv.toColor(),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 260,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, b) {
                  final radius = b.maxWidth / 2 - 9;
                  void select(Offset point) {
                    final delta = point - b.biggest.center(Offset.zero);
                    change(
                      HSVColor.fromAHSV(
                        1,
                        (delta.direction * 180 / math.pi + 360) % 360,
                        (delta.distance / radius).clamp(0, 1),
                        hsv.value == 0 ? 1 : hsv.value,
                      ),
                    );
                  }

                  return GestureDetector(
                    key: const ValueKey('color-wheel'),
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (d) => select(d.localPosition),
                    onPanUpdate: (d) => select(d.localPosition),
                    child: CustomPaint(painter: _Spectrum(hsv)),
                  );
                },
              ),
            ),
            Row(
              children: [
                const Icon(Icons.brightness_6_outlined, size: 20),
                Expanded(
                  child: Slider(
                    value: hsv.value,
                    onChanged: (v) => change(hsv.withValue(v)),
                  ),
                ),
                Text('${(hsv.value * 100).round()}%'),
              ],
            ),
            if (manual)
              TextField(
                controller: hex,
                autofocus: true,
                maxLength: 7,
                decoration: InputDecoration(
                  labelText: 'HEX',
                  hintText: '#2563EB',
                  errorText: valid ? null : '#RRGGBB',
                ),
                onChanged: (value) => setState(() {
                  final digits = value.trim().replaceFirst(RegExp('^#'), '');
                  valid = RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(digits);
                  if (valid) {
                    hsv = HSVColor.fromColor(
                      Color(0xff000000 | int.parse(digits, radix: 16)),
                    );
                  }
                }),
              )
            else
              TextButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text('HEX  #$code'),
                onPressed: () => setState(() => manual = true),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancelButtonLabel),
        ),
        FilledButton(
          onPressed: valid
              ? () => Navigator.pop(context, hsv.toColor().toARGB32())
              : null,
          child: Text(l.okButtonLabel),
        ),
      ],
    );
  }
}

class _Spectrum extends CustomPainter {
  const _Spectrum(this.value);
  final HSVColor value;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 9;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = SweepGradient(
          colors: [
            for (int i = 0; i <= 6; i++)
              HSVColor.fromAHSV(1, i * 60.0, 1, 1).toColor(),
          ],
        ).createShader(rect),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Colors.white, Color(0x00ffffff)],
        ).createShader(rect),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = Colors.black.withValues(alpha: 1 - value.value),
    );
    final cursor =
        center +
        Offset.fromDirection(
          value.hue * math.pi / 180,
          radius * value.saturation,
        );
    canvas.drawCircle(
      cursor,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.black87,
    );
    canvas.drawCircle(
      cursor,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_Spectrum old) => old.value != value;
}
