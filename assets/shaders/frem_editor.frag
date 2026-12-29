#version 460 core

#include <flutter/runtime_effect.glsl>

out vec4 fragColor;

uniform vec2 u_size;
uniform vec2 u_imageSize;

// Light: x=exposureEv (-3..3), y=contrast (-1..1), z=highlights (-1..1), w=shadows (-1..1)
uniform vec4 u_light;
// Color: x=tempNorm (-1..1 around 5400K), y=tint (-1..1), z=saturation (-1..1), w=vibrance (-1..1)
uniform vec4 u_color;
// Lens: x=horizonRad, y=distortionK1 (-0.5..+0.5), z=caStrength (0..0.01), w=showOriginal (0/1)
uniform vec4 u_lens;
// Optics extra: x=vignetteGain (-1..1), y=unused, z=unused, w=unused
uniform vec4 u_optics;
// Preset & BG: x=presetIdx (0..4), y=presetIntensity (0..1), z=bgMode (0..4), w=edgeSmooth (0..1)
uniform vec4 u_preset;
// Selective Masks: x=skyEv (-2..2), y=skyEnabled (0/1), z=gradContrast (-1..1), w=gradEnabled (0/1)
uniform vec4 u_mask;
// Extra Masks: x=radialEv (-2..2), y=radialEnabled (0/1), z=hasSubjectMaskTex (0/1), w=refineStrength (0..1)
uniform vec4 u_maskExtra;

// 16-sample Master Tone Curve LUT packed into 4 vec4s (no dynamic array indexing for ES 3.0 safety)
uniform vec4 u_curve0;
uniform vec4 u_curve1;
uniform vec4 u_curve2;
uniform vec4 u_curve3;

// Per-channel curve bias (shadows, darkMid, lightMid, highlights)
uniform vec4 u_curveR;
uniform vec4 u_curveG;
uniform vec4 u_curveB;

// 8 HSL Bands: x=hue (-1..1), y=sat (-1..1), z=lum (-1..1)
uniform vec4 u_hslRed;
uniform vec4 u_hslOrange;
uniform vec4 u_hslYellow;
uniform vec4 u_hslGreen;
uniform vec4 u_hslAqua;
uniform vec4 u_hslBlue;
uniform vec4 u_hslPurple;
uniform vec4 u_hslMagenta;

uniform sampler2D u_image;
uniform sampler2D u_subjectMask;

float getLuma(vec3 c) {
  return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

float curveAt(int i) {
  if (i <= 0) return u_curve0.x;
  if (i == 1) return u_curve0.y;
  if (i == 2) return u_curve0.z;
  if (i == 3) return u_curve0.w;
  if (i == 4) return u_curve1.x;
  if (i == 5) return u_curve1.y;
  if (i == 6) return u_curve1.z;
  if (i == 7) return u_curve1.w;
  if (i == 8) return u_curve2.x;
  if (i == 9) return u_curve2.y;
  if (i == 10) return u_curve2.z;
  if (i == 11) return u_curve2.w;
  if (i == 12) return u_curve3.x;
  if (i == 13) return u_curve3.y;
  if (i == 14) return u_curve3.z;
  return u_curve3.w;
}

float sampleCurve16(float x) {
  float t = clamp(x, 0.0, 1.0) * 15.0;
  float idx = floor(t);
  float frac = t - idx;
  int i0 = int(clamp(idx, 0.0, 15.0));
  int i1 = int(clamp(idx + 1.0, 0.0, 15.0));
  return mix(curveAt(i0), curveAt(i1), frac);
}

float sampleChannelBias(float x, vec4 bias) {
  float t = clamp(x, 0.0, 1.0) * 3.0;
  if (t < 1.0) return mix(bias.x, bias.y, t);
  if (t < 2.0) return mix(bias.y, bias.z, t - 1.0);
  return mix(bias.z, bias.w, t - 2.0);
}

vec3 rgbToHsl(vec3 c) {
  float maxC = max(c.r, max(c.g, c.b));
  float minC = min(c.r, min(c.g, c.b));
  float l = 0.5 * (maxC + minC);
  float d = maxC - minC;
  float s = 0.0;
  float h = 0.0;
  if (d > 0.0001) {
    s = l > 0.5 ? d / (2.0 - maxC - minC) : d / (maxC + minC);
    if (maxC == c.r) {
      h = (c.g - c.b) / d + (c.g < c.b ? 6.0 : 0.0);
    } else if (maxC == c.g) {
      h = (c.b - c.r) / d + 2.0;
    } else {
      h = (c.r - c.g) / d + 4.0;
    }
    h /= 6.0;
  }
  return vec3(h, s, l);
}

float hueToRgb(float p, float q, float t) {
  if (t < 0.0) t += 1.0;
  if (t > 1.0) t -= 1.0;
  if (t < 1.0 / 6.0) return p + (q - p) * 6.0 * t;
  if (t < 0.5) return q;
  if (t < 2.0 / 3.0) return p + (q - p) * (2.0 / 3.0 - t) * 6.0;
  return p;
}

vec3 hslToRgb(vec3 hsl) {
  float h = hsl.x;
  float s = hsl.y;
  float l = hsl.z;
  if (s <= 0.0001) return vec3(l);
  float q = l < 0.5 ? l * (1.0 + s) : l + s - l * s;
  float p = 2.0 * l - q;
  return vec3(
    hueToRgb(p, q, h + 1.0 / 3.0),
    hueToRgb(p, q, h),
    hueToRgb(p, q, h - 1.0 / 3.0)
  );
}

float hueWeight(float h, float center, float width) {
  float dist = abs(h - center);
  dist = min(dist, 1.0 - dist);
  return smoothstep(width, 0.0, dist);
}

vec3 applyHslBands(vec3 rgb) {
  vec3 hsl = rgbToHsl(clamp(rgb, 0.0, 1.0));
  if (hsl.y < 0.02) return rgb;

  float wRed     = hueWeight(hsl.x, 0.00, 0.085);
  float wOrange  = hueWeight(hsl.x, 0.08, 0.085);
  float wYellow  = hueWeight(hsl.x, 0.16, 0.085);
  float wGreen   = hueWeight(hsl.x, 0.33, 0.13);
  float wAqua    = hueWeight(hsl.x, 0.50, 0.10);
  float wBlue    = hueWeight(hsl.x, 0.62, 0.12);
  float wPurple  = hueWeight(hsl.x, 0.77, 0.10);
  float wMagenta = hueWeight(hsl.x, 0.89, 0.10);

  vec3 delta =
      u_hslRed.xyz * wRed +
      u_hslOrange.xyz * wOrange +
      u_hslYellow.xyz * wYellow +
      u_hslGreen.xyz * wGreen +
      u_hslAqua.xyz * wAqua +
      u_hslBlue.xyz * wBlue +
      u_hslPurple.xyz * wPurple +
      u_hslMagenta.xyz * wMagenta;

  hsl.x = fract(hsl.x + delta.x * 0.12);
  hsl.y = clamp(hsl.y * (1.0 + delta.y * 0.85), 0.0, 1.0);
  hsl.z = clamp(hsl.z + delta.z * 0.25 * hsl.y, 0.0, 1.0);
  return hslToRgb(hsl);
}

vec3 applyPresetLook(vec3 c, float idx) {
  if (idx < 0.5) return c;

  // 1: Filmic
  if (idx < 1.5) {
    vec3 warm = vec3(c.r * 1.06 + 0.015, c.g * 1.01, c.b * 0.91 + 0.025);
    warm = (warm - 0.5) * 1.12 + 0.5;
    float l = getLuma(warm);
    return mix(vec3(l), warm, 0.94);
  }

  // 2: Noir
  if (idx < 2.5) {
    float mono = dot(c, vec3(0.32, 0.56, 0.12));
    mono = clamp((mono - 0.48) * 1.38 + 0.48, 0.0, 1.0);
    return vec3(mono);
  }

  // 3: Nordic
  if (idx < 3.5) {
    vec3 cool = vec3(c.r * 0.94 + 0.02, c.g * 0.98 + 0.02, c.b * 1.06 + 0.03);
    float l = getLuma(cool);
    cool = mix(vec3(l), cool, 0.80);
    return clamp(cool * 0.96 + 0.03, 0.0, 1.0);
  }

  // 4: Cobalt
  vec3 cobalt = vec3(c.r * 0.96, c.g * 0.99, c.b * 1.10 + 0.015);
  cobalt = (cobalt - 0.5) * 1.16 + 0.5;
  return clamp(cobalt, 0.0, 1.0);
}

void main() {
  // Canvas is aspect-matched to u_imageSize so 100% of the photograph is visible
  vec2 uv = clamp(FlutterFragCoord().xy / max(u_size, vec2(1.0)), 0.0, 1.0);

  // Before/After original bypass
  if (u_lens.w > 0.5) {
    fragColor = texture(u_image, uv);
    return;
  }

  // Geometry: Horizon Rotation with auto-zoom to avoid black corners
  vec2 centered = uv - 0.5;
  float angle = u_lens.x;
  if (abs(angle) > 0.0005) {
    float cA = cos(angle);
    float sA = sin(angle);
    float zoom = abs(cA) + abs(sA);
    centered /= zoom;
    centered = vec2(
      centered.x * cA - centered.y * sA,
      centered.x * sA + centered.y * cA
    );
  }

  // Optics: Radial Barrel/Pincushion Lens Distortion correction (Brown-Conrady k1)
  float r2 = dot(centered, centered);
  if (abs(u_lens.y) > 0.001) {
    centered *= (1.0 + u_lens.y * r2);
  }

  vec2 finalUv = clamp(centered + 0.5, 0.0, 1.0);
  vec4 src = texture(u_image, finalUv);

  // Optics: Lateral Chromatic Aberration reduction
  vec3 color = src.rgb;
  if (u_lens.z > 0.0001) {
    vec2 caShift = centered * u_lens.z;
    float rFix = texture(u_image, clamp(finalUv - caShift, 0.0, 1.0)).r;
    float bFix = texture(u_image, clamp(finalUv + caShift, 0.0, 1.0)).b;
    color = vec3(rFix, color.g, bFix);
  }

  // Optics: Radial Lens Vignette Correction
  if (abs(u_optics.x) > 0.001) {
    float vigGain = clamp(1.0 + u_optics.x * r2 * 2.2, 0.25, 2.2);
    color *= vigGain;
  }

  // 1. Exposure EV
  color *= exp2(u_light.x);

  // 2. White Balance Temperature & Tint
  color.r *= (1.0 + u_color.x * 0.18);
  color.b *= (1.0 - u_color.x * 0.18);
  color.g *= (1.0 - u_color.y * 0.10);

  // 3. Shadows & Highlights recovery
  float lum = getLuma(clamp(color, 0.0, 1.0));
  float shadowW = pow(1.0 - lum, 2.0);
  float highlightW = pow(lum, 2.0);
  color += color * (u_light.w * 0.55 * shadowW);
  color += (1.0 - color) * (u_light.z * 0.40 * highlightW);

  // 4. Contrast
  color = (color - 0.5) * (1.0 + u_light.y * 0.65) + 0.5;
  color = clamp(color, 0.0, 1.0);

  // 5. Master + RGB Tone Curve
  color = vec3(
    clamp(sampleCurve16(color.r) + sampleChannelBias(color.r, u_curveR), 0.0, 1.0),
    clamp(sampleCurve16(color.g) + sampleChannelBias(color.g, u_curveG), 0.0, 1.0),
    clamp(sampleCurve16(color.b) + sampleChannelBias(color.b, u_curveB), 0.0, 1.0)
  );

  // 6. Selective HSL Color Grading
  color = applyHslBands(color);

  // 7. Saturation & Vibrance
  float l = getLuma(color);
  float maxC = max(color.r, max(color.g, color.b));
  float minC = min(color.r, min(color.g, color.b));
  float vibranceBoost = u_color.w * (1.0 - (maxC - minC));
  color = mix(vec3(l), color, max(0.0, 1.0 + u_color.z + vibranceBoost));
  color = clamp(color, 0.0, 1.0);

  // 8. Selective Masking Layers
  if (u_mask.y > 0.5) {
    float skyMask = smoothstep(0.55, 0.12, uv.y) * smoothstep(0.28, 0.72, getLuma(color));
    color *= exp2(u_mask.x * skyMask);
  }
  if (u_mask.w > 0.5) {
    float bottomMask = smoothstep(0.45, 0.95, uv.y);
    vec3 contrasted = clamp((color - 0.5) * (1.0 + u_mask.z * 0.65) + 0.5, 0.0, 1.0);
    color = mix(color, contrasted, bottomMask);
  }
  if (u_maskExtra.y > 0.5) {
    float radDist = length((uv - 0.5) * vec2(1.15, 1.0));
    float radialMask = 1.0 - smoothstep(0.18, 0.62, radDist);
    color *= exp2(u_maskExtra.x * radialMask);
  }

  // 9. Preset Look & Intensity
  vec3 presetColor = applyPresetLook(clamp(color, 0.0, 1.0), u_preset.x);
  color = mix(color, presetColor, clamp(u_preset.y, 0.0, 1.0));

  // 10. Real Subject Mask Background Removal
  float bgMode = u_preset.z;
  float alpha = src.a;
  if (bgMode > 0.5) {
    float subjectMask = 1.0;
    if (u_maskExtra.z > 0.5) {
      // Sample real computed foreground alpha matte + manual brush restore strokes
      float featherR = mix(0.001, 0.014, clamp(u_preset.w, 0.0, 1.0));
      float m0 = texture(u_subjectMask, finalUv).r;
      float m1 = texture(u_subjectMask, clamp(finalUv + vec2(featherR, 0.0), 0.0, 1.0)).r;
      float m2 = texture(u_subjectMask, clamp(finalUv - vec2(featherR, 0.0), 0.0, 1.0)).r;
      float m3 = texture(u_subjectMask, clamp(finalUv + vec2(0.0, featherR), 0.0, 1.0)).r;
      float m4 = texture(u_subjectMask, clamp(finalUv - vec2(0.0, featherR), 0.0, 1.0)).r;
      float blurredMask = (m0 * 2.0 + m1 + m2 + m3 + m4) / 6.0;
      float edgeTight = mix(0.12, 0.36, clamp(u_maskExtra.w, 0.0, 1.0));
      subjectMask = smoothstep(edgeTight, 1.0 - edgeTight * 0.5, blurredMask);
    } else {
      vec2 p = (uv - vec2(0.5, 0.52)) * vec2(1.45, 0.95);
      float dist = length(p);
      float feather = mix(0.04, 0.34, clamp(u_preset.w, 0.0, 1.0));
      subjectMask = 1.0 - smoothstep(0.42 - feather * 0.5, 0.46 + feather, dist);
    }

    if (bgMode < 1.5) {
      vec2 grid = floor(FlutterFragCoord().xy / 10.0);
      float checker = mod(grid.x + grid.y, 2.0);
      vec3 bgCheck = mix(vec3(0.08), vec3(0.16), checker);
      color = mix(bgCheck, color, subjectMask);
    } else if (bgMode < 2.5) {
      color = mix(vec3(0.02), color, subjectMask);
    } else if (bgMode < 3.5) {
      color = mix(vec3(0.98), color, subjectMask);
    } else {
      // 9-tap soft bokeh blur for background
      vec2 r = vec2(0.011);
      vec3 blurred = (
        texture(u_image, clamp(finalUv + vec2(r.x, 0.0), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv - vec2(r.x, 0.0), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv + vec2(0.0, r.y), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv - vec2(0.0, r.y), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv + vec2(r.x, r.y), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv - vec2(r.x, r.y), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv + vec2(r.x, -r.y), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv - vec2(r.x, -r.y), 0.0, 1.0)).rgb +
        color
      ) / 9.0;
      color = mix(blurred, color, subjectMask);
    }
  }

  fragColor = vec4(clamp(color, 0.0, 1.0), alpha);
}
