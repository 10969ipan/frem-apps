enum LayerBlend { normal, multiply, screen, overlay, darken, lighten }

enum LayerKind { text, arrow, box, circle, line, triangle, star, heart }

enum TextBadge { none, solid, pill, outline, gradient }

enum LayerFont { sans, serif, mono, cursive, condensed }

/// Positions refer to the final cropped frame. Size is relative to its short edge.
class CreativeLayer {
  const CreativeLayer({
    this.kind = LayerKind.text,
    this.photo = '',
    this.aspect = 1,
    this.group = 0,
    this.hidden = false,
    this.locked = false,
    this.blend = LayerBlend.normal,
    this.text = '',
    this.x = .5,
    this.y = .5,
    this.size = .09,
    this.angle = 0,
    this.opacity = 1,
    this.color = 0xffffffff,
    this.background = 0xff2563eb,
    this.font = LayerFont.sans,
    this.badge = TextBadge.none,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.shadow = false,
    this.filled = false,
    this.stroke = 0,
    this.spacing = 0,
    this.height = 1.15,
    this.align = 1,
  });
  final LayerKind kind;
  final String photo;
  final double aspect;
  final int group;
  final bool hidden, locked;
  final LayerBlend blend;
  bool get editable => !hidden && !locked;
  final String text;
  final double x, y, size, angle, opacity, stroke, spacing, height;
  final int color, background, align;
  final LayerFont font;
  final TextBadge badge;
  final bool bold, italic, underline, strike, shadow, filled;

  Map<String, dynamic> toJson() => {
    if (photo.isNotEmpty) ...{'photo': photo, 'aspect': aspect},
    if (group != 0) 'group': group,
    if (hidden) 'hidden': true,
    if (locked) 'locked': true,
    if (blend != LayerBlend.normal) 'blend': blend.name,
    'kind': kind.name,
    'text': text,
    'x': x,
    'y': y,
    'size': size,
    'angle': angle,
    'opacity': opacity,
    'color': color,
    'background': background,
    'font': font.name,
    'badge': badge.name,
    'bold': bold,
    'italic': italic,
    'underline': underline,
    'strike': strike,
    'shadow': shadow,
    'filled': filled,
    'stroke': stroke,
    'spacing': spacing,
    'height': height,
    'align': align,
  };

  CreativeLayer change(Map<String, dynamic> patch) =>
      CreativeLayer.fromJson({...toJson(), ...patch});

  factory CreativeLayer.fromJson(Map<String, dynamic> map) {
    double value(String key, double fallback, double low, double high) {
      final v = map[key];
      return v is num && v.isFinite ? v.clamp(low, high).toDouble() : fallback;
    }

    T choice<T extends Enum>(List<T> items, String key) =>
        items.where((e) => e.name == map[key]).firstOrNull ?? items.first;
    return CreativeLayer(
      photo: map['photo'] as String? ?? '',
      aspect: value('aspect', 1, .001, 1000),
      group: map['group'] as int? ?? 0,
      hidden: map['hidden'] == true,
      locked: map['locked'] == true,
      blend: choice(LayerBlend.values, 'blend'),
      kind: choice(LayerKind.values, 'kind'),
      text: map['text'] as String? ?? '',
      x: value('x', .5, 0, 1),
      y: value('y', .5, 0, 1),
      size: value('size', .09, .025, map['photo'] == null ? .75 : 4),
      angle: value('angle', 0, -180, 180),
      opacity: value('opacity', 1, 0, 1),
      color: map['color'] as int? ?? 0xffffffff,
      background: map['background'] as int? ?? 0xff2563eb,
      font: choice(LayerFont.values, 'font'),
      badge: choice(TextBadge.values, 'badge'),
      bold: map['bold'] == true,
      italic: map['italic'] == true,
      underline: map['underline'] == true,
      strike: map['strike'] == true,
      shadow: map['shadow'] == true,
      filled: map['filled'] == true,
      stroke: value('stroke', 0, 0, .2),
      spacing: value('spacing', 0, -.05, .3),
      height: value('height', 1.15, .9, 2),
      align: value('align', 1, 0, 2).toInt(),
    );
  }
}
