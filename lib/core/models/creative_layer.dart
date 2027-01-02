enum LayerBlend { normal, multiply, screen, overlay, darken, lighten }

enum LayerKind {
  text,
  arrow,
  box,
  circle,
  line,
  triangle,
  star,
  heart,
  diamond,
  pentagon,
  hexagon,
  octagon,
  rounded,
  pill,
  cross,
  bolt,
  speech,
  burst,
  moon,
  doubleArrow,
}

enum TextBadge { none, solid, pill, outline, gradient }

enum LayerFont {
  sans,
  serif,
  mono,
  cursive,
  condensed,
  abrilfatface,
  anton,
  bangers,
  bebasneue,
  courgette,
  lobster,
  orbitron,
  pacifico,
  righteous,
}

/// Positions refer to the final cropped frame. Size is relative to its short edge.
class CreativeLayer {
  const CreativeLayer({
    this.kind = LayerKind.text,
    this.photo = '',
    this.aspect = 1,
    this.group = 0,
    this.path = const [],
    this.bezier = false,
    this.padding = .27,
    this.tiltX = 0,
    this.depthAngle = 45,
    this.depthAlpha = 0.7,
    this.castX = 0,
    this.castY = 0.65,
    this.castSkew = -0.6,
    this.castScale = 0.24,
    this.castAlpha = 0.7,
    this.castBlur = 0,
    this.castAngle = 0,
    this.depthColor = 4278190080,
    this.castColor = 4278190080,
    this.depth = 0,
    this.mask = false,
    this.crop = 0,
    this.skew = 0,
    this.curve = 0,
    this.tilt = 0,
    this.perspective = 0,
    this.emboss = false,
    this.inner = false,
    this.cast = false,
    this.texture = false,
    this.hidden = false,
    this.locked = false,
    this.blend = LayerBlend.normal,
    this.text = '',
    this.x = .5,
    this.y = .5,
    this.size = .09,
    this.angle = 0,
    this.stretchX = 1,
    this.stretchY = 1,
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
  final double tiltX;
  final double depthAngle;
  final double depthAlpha;
  final double castX;
  final double castY;
  final double castSkew;
  final double castScale;
  final double castAlpha;
  final double castBlur;
  final double castAngle;
  final int depthColor;
  final int castColor;
  final LayerKind kind;
  final String photo;
  final double aspect;
  final int group;
  final List<double> path;
  final bool bezier, mask, texture;
  final double padding, depth, crop, skew, curve, tilt, perspective;
  final bool emboss, inner, cast;
  final bool hidden, locked;
  final LayerBlend blend;
  bool get editable => !hidden && !locked;
  final String text;
  final double x,
      y,
      size,
      angle,
      stretchX,
      stretchY,
      opacity,
      stroke,
      spacing,
      height;
  final int color, background, align;
  final LayerFont font;
  final TextBadge badge;
  final bool bold, italic, underline, strike, shadow, filled;

  Map<String, dynamic> toJson() => {
    if (photo.isNotEmpty) ...{'photo': photo, 'aspect': aspect},
    if (path.isNotEmpty) ...{'path': path, 'bezier': bezier},
    if (mask) 'mask': true,
    if (texture) 'texture': true,
    if (padding != .27) 'padding': padding,
    if (tiltX != 0) 'tiltX': tiltX,
    if (depthAngle != 45) 'depthAngle': depthAngle,
    if (depthAlpha != 0.7) 'depthAlpha': depthAlpha,
    if (castX != 0) 'castX': castX,
    if (castY != 0.65) 'castY': castY,
    if (castSkew != -0.6) 'castSkew': castSkew,
    if (castScale != 0.24) 'castScale': castScale,
    if (castAlpha != 0.7) 'castAlpha': castAlpha,
    if (castBlur != 0) 'castBlur': castBlur,
    if (castAngle != 0) 'castAngle': castAngle,
    if (depthColor != 4278190080) 'depthColor': depthColor,
    if (castColor != 4278190080) 'castColor': castColor,
    if (depth != 0) 'depth': depth,
    if (crop != 0) 'crop': crop,
    if (curve != 0) 'curve': curve,
    if (tilt != 0) 'tilt': tilt,
    if (perspective != 0) 'perspective': perspective,
    if (emboss) 'emboss': true,
    if (inner) 'inner': true,
    if (cast) 'cast': true,
    if (skew != 0) 'skew': skew,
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
    if (stretchX != 1) 'stretchX': stretchX,
    if (stretchY != 1) 'stretchY': stretchY,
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
      path: List.unmodifiable(
        (map['path'] as List? ?? []).whereType<num>().map((n) => n.toDouble()),
      ),
      bezier: map['bezier'] == true,
      mask: map['mask'] == true,
      texture: map['texture'] == true,
      padding: value('padding', .27, 0, 1),
      tiltX: value('tiltX', 0, -1, 1),
      depthAngle: value('depthAngle', 45, -180, 180),
      depthAlpha: value('depthAlpha', 0.7, 0, 1),
      castX: value('castX', 0, -2, 2),
      castY: value('castY', 0.65, -2, 2),
      castSkew: value('castSkew', -0.6, -1.5, 1.5),
      castScale: value('castScale', 0.24, 0.05, 1.5),
      castAlpha: value('castAlpha', 0.7, 0, 1),
      castBlur: value('castBlur', 0, 0, 0.45),
      castAngle: value('castAngle', 0, -180, 180),
      depthColor: value('depthColor', 4278190080, 0, 4294967295).toInt(),
      castColor: value('castColor', 4278190080, 0, 4294967295).toInt(),
      depth: value('depth', 0, 0, .4),
      crop: value('crop', 0, 0, .45),
      curve: value('curve', 0, -1, 1),
      tilt: value('tilt', 0, -1, 1),
      perspective: value('perspective', 0, -.5, .5),
      emboss: map['emboss'] == true,
      inner: map['inner'] == true,
      cast: map['cast'] == true,
      skew: value('skew', 0, -.7, .7),
      group: map['group'] as int? ?? 0,
      hidden: map['hidden'] == true,
      locked: map['locked'] == true,
      blend: choice(LayerBlend.values, 'blend'),
      kind: choice(LayerKind.values, 'kind'),
      text: map['text'] as String? ?? '',
      x: value('x', .5, 0, 1),
      y: value('y', .5, 0, 1),
      size: value(
        'size',
        .09,
        .025,
        map['photo'] == null && map['path'] == null ? .75 : 64,
      ),
      stretchX: value('stretchX', 1, .1, 8),
      stretchY: value('stretchY', 1, .1, 8),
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
