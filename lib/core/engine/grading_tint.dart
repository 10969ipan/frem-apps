/// Shared by the preview shader uniforms and the full-resolution export.
({(double, double, double) rgb, double saturation}) gradingTint(
  double hue,
  double saturation, {
  required bool active,
}) => (
  rgb: _hueToRgb(hue),
  saturation: active ? (saturation / 100).clamp(0.0, 1.0) : 0.0,
);

(double, double, double) _hueToRgb(double hueDeg) {
  final h = (((hueDeg % 360.0) + 360.0) % 360.0) / 60.0;
  final x = 1.0 - (h % 2.0 - 1.0).abs();
  if (h < 1) return (1.0, x, 0.0);
  if (h < 2) return (x, 1.0, 0.0);
  if (h < 3) return (0.0, 1.0, x);
  if (h < 4) return (0.0, x, 1.0);
  if (h < 5) return (x, 0.0, 1.0);
  return (1.0, 0.0, x);
}
