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
// Optics extra: x=vignetteGain (-1..1), y=perspV (-0.4..0.4), z=perspH (-0.4..0.4), w=splitCompareX (0=off, 0.02..0.98)
uniform vec4 u_optics;
// Crop rect in rotated+flipped normalized coords: x=left, y=top, z=right, w=bottom
uniform vec4 u_cropRect;
// Crop transform: x=quarterTurns (0..3), y=flipH (0/1), z=flipV (0/1), w=applyCrop (0/1)
uniform vec4 u_cropXform;
// Preset & BG: x=presetIdx (0..4), y=presetIntensity (0..1), z=bgMode (0=none,1=transp,2=color,4=blur), w=edgeSmooth (0..1)
uniform vec4 u_preset;
// Custom BG solid color: rgb in 0..1, a unused
uniform vec4 u_bgColor;
// Retouch (Poles Wajah): x=skinSmooth, y=faceBrighten, z=warmGlow, w=softenShadows
uniform vec4 u_retouch;
// Pro Effects: x=texture (-1..1), y=clarity (-1..1), z=dehaze (-1..1), w=vignette (-1..1)
uniform vec4 u_effects;
// Pro Effects Extra: x=grain (0..1), y=glow (0..1), z=lensBlurAmt (0..1), w=lensBlurBokehSigned (-1..1)
uniform vec4 u_effectsExtra;
// Pro Detail: x=sharpen (0..1), y=noiseReduction (0..1), z=colorNoiseReduction (0..1), w=gradeBalance (-1..1)
uniform vec4 u_detail;
// 3-Way Color Grading: rgb=wheel tint color (0..1), a=saturation (0..1)
uniform vec4 u_gradeShadow;
uniform vec4 u_gradeMid;
uniform vec4 u_gradeHigh;
// Selective Masks: x=skyEv (-2..2), y=skyEnabled (0/1), z=gradContrast (-1..1), w=gradEnabled (0/1)
uniform vec4 u_mask;
// Extra Masks: x=radialEv (-2..2), y=radialEnabled (0/1), z=hasSubjectMaskTex (0/1), w=refineStrength (0..1)
uniform vec4 u_maskExtra;

// 16-sample Master Tone Curve LUT packed into 4 vec4s (ES 3.0 safe — no dynamic array indexing)
uniform vec4 u_curve0;
uniform vec4 u_curve1;
uniform vec4 u_curve2;
uniform vec4 u_curve3;

// Per-channel curve bias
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
uniform vec4 u_hslMagenta; // w: any selective HSL adjustment enabled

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

// Smooth skin-tone likelihood detector in YCbCr space (preserves hair, eyes, background)
float skinMaskYCbCr(vec3 c) {
  float cb = -0.168736 * c.r - 0.331264 * c.g + 0.5 * c.b + 0.5;
  float cr =  0.5 * c.r - 0.418688 * c.g - 0.081312 * c.b + 0.5;
  float cbW = smoothstep(0.26, 0.36, cb) * (1.0 - smoothstep(0.47, 0.54, cb));
  float crW = smoothstep(0.51, 0.56, cr) * (1.0 - smoothstep(0.69, 0.76, cr));
  return clamp(cbW * crW, 0.0, 1.0);
}

vec3 applyPresetLook(vec3 c, float idx) {
  if (idx < 0.5) return c;

  // 1: Filmic (Warm Analog)
  if (idx < 1.5) {
    vec3 warm = vec3(c.r * 1.06 + 0.015, c.g * 1.01, c.b * 0.91 + 0.025);
    warm = (warm - 0.5) * 1.12 + 0.5;
    float l = getLuma(warm);
    return clamp(mix(vec3(l), warm, 0.94), 0.0, 1.0);
  }
  // 2: Noir (High Contrast B&W)
  if (idx < 2.5) {
    float mono = dot(c, vec3(0.32, 0.56, 0.12));
    mono = clamp((mono - 0.48) * 1.38 + 0.48, 0.0, 1.0);
    return vec3(mono);
  }
  // 3: Nordic (Cool Minimal)
  if (idx < 3.5) {
    vec3 cool = vec3(c.r * 0.94 + 0.02, c.g * 0.98 + 0.02, c.b * 1.06 + 0.03);
    float l = getLuma(cool);
    cool = mix(vec3(l), cool, 0.80);
    return clamp(cool * 0.96 + 0.03, 0.0, 1.0);
  }
  // 4: Cobalt (Deep Cinematic Blue)
  if (idx < 4.5) {
    vec3 cobalt = vec3(c.r * 0.96, c.g * 0.99, c.b * 1.10 + 0.015);
    cobalt = (cobalt - 0.5) * 1.16 + 0.5;
    return clamp(cobalt, 0.0, 1.0);
  }
  // 5: Kodak Gold (Rich 35mm Warm Amber)
  if (idx < 5.5) {
    vec3 g = vec3(c.r * 1.10 + 0.025, c.g * 1.04 + 0.01, c.b * 0.84 + 0.01);
    g = (g - 0.48) * 1.10 + 0.50;
    return clamp(g, 0.0, 1.0);
  }
  // 6: Fuji Velvet (Rich Emerald & Soft Pastel)
  if (idx < 6.5) {
    vec3 f = vec3(c.r * 0.97 + 0.01, c.g * 1.06 + 0.015, c.b * 1.03 + 0.02);
    float l = getLuma(f);
    f = mix(vec3(l), f, 1.12);
    return clamp((f - 0.5) * 1.06 + 0.5, 0.0, 1.0);
  }
  // 7: Matte Fade (Lifted Indie Blacks)
  if (idx < 7.5) {
    vec3 m = c * 0.84 + vec3(0.085, 0.080, 0.095);
    float l = getLuma(m);
    return clamp(mix(vec3(l), m, 0.86), 0.0, 1.0);
  }
  // 8: Golden Hour (Warm Sunset Glow)
  if (idx < 8.5) {
    vec3 s = vec3(c.r * 1.14 + 0.03, c.g * 1.02 + 0.01, c.b * 0.82);
    float l = getLuma(s);
    s = mix(vec3(l), s, 1.08);
    return clamp(s, 0.0, 1.0);
  }
  // 9: Soft Peach (Luminous Portrait Skin)
  if (idx < 9.5) {
    vec3 p = vec3(c.r * 1.06 + 0.035, c.g * 1.01 + 0.02, c.b * 0.96 + 0.025);
    p = (p - 0.5) * 0.94 + 0.52;
    return clamp(p, 0.0, 1.0);
  }
  // 10: Creamy Studio (Clean Warm Editorial)
  if (idx < 10.5) {
    vec3 cr = vec3(c.r * 1.03 + 0.03, c.g * 1.02 + 0.028, c.b * 0.97 + 0.02);
    float l = getLuma(cr);
    cr = mix(vec3(l), cr, 0.88);
    return clamp((cr - 0.5) * 0.95 + 0.52, 0.0, 1.0);
  }
  // 11: Teal & Orange (Blockbuster Split Tone)
  if (idx < 11.5) {
    float l = getLuma(c);
    vec3 shadowTint = vec3(0.0, 0.08, 0.11) * (1.0 - l);
    vec3 highTint = vec3(0.12, 0.05, -0.06) * l;
    vec3 to = (c + shadowTint + highTint - 0.5) * 1.18 + 0.5;
    return clamp(to, 0.0, 1.0);
  }
  // 12: Cyber Neon (Night Magenta-Blue Pop)
  if (idx < 12.5) {
    vec3 cn = vec3(c.r * 1.08 + 0.02, c.g * 0.90, c.b * 1.16 + 0.04);
    cn = (cn - 0.48) * 1.24 + 0.48;
    return clamp(cn, 0.0, 1.0);
  }
  // 13: Moody Forest (Deep Cinematic Green)
  if (idx < 13.5) {
    vec3 mf = vec3(c.r * 0.88, c.g * 0.98 + 0.01, c.b * 0.86 + 0.015);
    float l = getLuma(mf);
    mf = mix(vec3(l), mf, 0.82);
    return clamp((mf - 0.5) * 1.18 + 0.46, 0.0, 1.0);
  }
  // 14: Sepia 1978 (Warm Nostalgic Vintage)
  if (idx < 14.5) {
    float l = getLuma(c);
    vec3 sep = vec3(l * 1.08 + 0.05, l * 0.94 + 0.025, l * 0.74);
    return clamp(mix(c, sep, 0.82), 0.0, 1.0);
  }
  // 15: Silver B&W (Smooth Midtone Monochrome)
  if (idx < 15.5) {
    float m = dot(c, vec3(0.25, 0.62, 0.13));
    m = clamp((m - 0.5) * 1.12 + 0.52, 0.0, 1.0);
    return vec3(m * 0.98, m * 0.99, m * 1.02);
  }
  // 16: High-Key Mono (Bright Minimal Editorial B&W)
  if (idx < 16.5) {
    float m = dot(c, vec3(0.30, 0.58, 0.12));
    m = clamp((m - 0.42) * 1.20 + 0.56, 0.0, 1.0);
    return vec3(m);
  }
  // 17: Vivid Pop (Crisp Social Punch)
  float lv = getLuma(c);
  vec3 v = mix(vec3(lv), c, 1.32);
  v = (v - 0.5) * 1.12 + 0.51;
  return clamp(v, 0.0, 1.0);
}

vec2 mapToSourceUv(vec2 outUv) {
  vec2 p = outUv;
  if (u_cropXform.w > 0.5) {
    p = mix(u_cropRect.xy, u_cropRect.zw, p);
  }
  if (u_cropXform.y > 0.5) {
    p.x = 1.0 - p.x;
  }
  if (u_cropXform.z > 0.5) {
    p.y = 1.0 - p.y;
  }
  float q = u_cropXform.x;
  if (q > 0.5 && q < 1.5) {
    p = vec2(p.y, 1.0 - p.x);
  } else if (q >= 1.5 && q < 2.5) {
    p = vec2(1.0 - p.x, 1.0 - p.y);
  } else if (q >= 2.5) {
    p = vec2(1.0 - p.y, p.x);
  }
  return clamp(p, 0.0, 1.0);
}

float sampleCrispSubjectMask(vec2 uvCoord, vec2 imgPx, float sm, float refineAmt) {
  // Exact aspect-aware tiny anti-alias radius (zero blurry 20px smear!)
  vec2 aa = imgPx * mix(0.45, 2.6, clamp(sm, 0.0, 1.0));
  float mC = texture(u_subjectMask, uvCoord).r;
  float mL = texture(u_subjectMask, clamp(uvCoord + vec2(-aa.x, 0.0), 0.0, 1.0)).r;
  float mR = texture(u_subjectMask, clamp(uvCoord + vec2( aa.x, 0.0), 0.0, 1.0)).r;
  float mT = texture(u_subjectMask, clamp(uvCoord + vec2(0.0, -aa.y), 0.0, 1.0)).r;
  float mB = texture(u_subjectMask, clamp(uvCoord + vec2(0.0,  aa.y), 0.0, 1.0)).r;
  // Tight 5-tap cross kernel preserves sharp hair strands while removing stairsteps
  float smoothM = (mC * 4.0 + mL + mR + mT + mB) * 0.125;

  // Subtle inward halo contraction only when Refine Edge is enabled
  float minN = min(min(mL, mR), min(mT, mB));
  float contracted = mix(smoothM, min(smoothM, mix(smoothM, minN, 0.28)), clamp(refineAmt, 0.0, 1.0));

  // Razor-clean tight smoothstep transition (no foggy translucent halo!)
  float halfWidth = mix(0.055, 0.165, clamp(sm, 0.0, 1.0));
  float center = mix(0.49, 0.54, clamp(refineAmt, 0.0, 1.0));
  return smoothstep(center - halfWidth, center + halfWidth, contracted);
}

void main() {
  vec2 uv = clamp(FlutterFragCoord().xy / max(u_size, vec2(1.0)), 0.0, 1.0);

  // Before/After original bypass OR Split-Screen Interactive Before/After Curtain (left = original)
  if (u_lens.w > 0.5 || (u_optics.w > 0.005 && uv.x < u_optics.w)) {
    fragColor = texture(u_image, mapToSourceUv(uv));
    return;
  }

  // Geometry: Aspect-Preserving Rigid Horizon Rotation with exact inscribed auto-zoom
  // (never stretches, shears, or distorts non-square portrait/landscape photos!)
  float dispAspect = u_size.x / max(u_size.y, 1.0);
  vec2 centered = uv - 0.5;
  float angle = u_lens.x;
  if (abs(angle) > 0.0005) {
    float cA = cos(angle);
    float sA = sin(angle);
    float zoom = max(
      abs(cA) + abs(sA) / max(dispAspect, 0.2),
      abs(cA) + abs(sA) * dispAspect
    );
    vec2 p = vec2(centered.x * dispAspect, centered.y) / zoom;
    vec2 r = vec2(p.x * cA - p.y * sA, p.x * sA + p.y * cA);
    centered = vec2(r.x / max(dispAspect, 0.2), r.y);
  }

  // Geometry: Projective Perspective Transform (Vertical / Horizontal Keystone)
  if (abs(u_optics.y) > 0.001 || abs(u_optics.z) > 0.001) {
    float zoomP = 1.0 + (abs(u_optics.y) + abs(u_optics.z)) * 0.54;
    centered /= zoomP;
    float pDenom = max(0.35, 1.0 + u_optics.y * centered.y + u_optics.z * centered.x);
    centered = centered / pDenom;
  }

  // Optics: Circular Radial Barrel/Pincushion Distortion (aspect-aware)
  vec2 aspectCentered = vec2(centered.x * dispAspect, centered.y);
  float r2 = dot(aspectCentered, aspectCentered) / max(1.0, dispAspect);
  if (abs(u_lens.y) > 0.001) {
    centered *= (1.0 + u_lens.y * r2);
  }

  vec2 displayUv = clamp(centered + 0.5, 0.0, 1.0);
  vec2 finalUv = mapToSourceUv(displayUv);
  vec4 src = texture(u_image, finalUv);
  vec3 color = src.rgb;

  // Compute crisp aspect-aware subject mask & decontaminate rim color
  // BEFORE exposure, contrast, curves, HSL, and preset grading so edge pixels
  // receive 100% identical tone math as the interior (zero color/brightness seam!)
  vec2 px = vec2(1.0) / max(u_imageSize, vec2(64.0));
  float bgModePre = u_preset.z;
  float subjectMaskPre = 1.0;
  if (bgModePre > 0.5) {
    if (u_maskExtra.z > 0.5) {
      subjectMaskPre = sampleCrispSubjectMask(
        finalUv,
        px,
        u_preset.w,
        u_maskExtra.w
      );
      if (subjectMaskPre > 0.005 && subjectMaskPre < 0.992) {
        // Multi-ring inward solid-foreground color decontamination (despill)
        // grabs closest pure foreground color (m > 0.88) to wipe out colored
        // studio halos around hair, ears, and white collars cleanly.
        vec2 ds1 = px * 2.5;
        vec2 ds2 = px * 5.5;
        vec3 fgAccum = vec3(0.0);
        float fwSum = 0.0;

        vec2 o1 = clamp(finalUv + vec2( ds1.x, 0.0), 0.0, 1.0);
        vec2 o2 = clamp(finalUv + vec2(-ds1.x, 0.0), 0.0, 1.0);
        vec2 o3 = clamp(finalUv + vec2(0.0,  ds1.y), 0.0, 1.0);
        vec2 o4 = clamp(finalUv + vec2(0.0, -ds1.y), 0.0, 1.0);
        vec2 o5 = clamp(finalUv + vec2( ds2.x,  ds2.y * 0.7), 0.0, 1.0);
        vec2 o6 = clamp(finalUv + vec2(-ds2.x, -ds2.y * 0.7), 0.0, 1.0);
        vec2 o7 = clamp(finalUv + vec2( ds2.x * 0.7, -ds2.y), 0.0, 1.0);
        vec2 o8 = clamp(finalUv + vec2(-ds2.x * 0.7,  ds2.y), 0.0, 1.0);

        float fw1 = pow(smoothstep(0.76, 0.97, texture(u_subjectMask, o1).r), 2.0) * 1.6;
        float fw2 = pow(smoothstep(0.76, 0.97, texture(u_subjectMask, o2).r), 2.0) * 1.6;
        float fw3 = pow(smoothstep(0.76, 0.97, texture(u_subjectMask, o3).r), 2.0) * 1.6;
        float fw4 = pow(smoothstep(0.76, 0.97, texture(u_subjectMask, o4).r), 2.0) * 1.6;
        float fw5 = pow(smoothstep(0.80, 0.98, texture(u_subjectMask, o5).r), 2.0);
        float fw6 = pow(smoothstep(0.80, 0.98, texture(u_subjectMask, o6).r), 2.0);
        float fw7 = pow(smoothstep(0.80, 0.98, texture(u_subjectMask, o7).r), 2.0);
        float fw8 = pow(smoothstep(0.80, 0.98, texture(u_subjectMask, o8).r), 2.0);
        fwSum = fw1 + fw2 + fw3 + fw4 + fw5 + fw6 + fw7 + fw8;
        if (fwSum > 0.04) {
          fgAccum = (
            texture(u_image, o1).rgb * fw1 +
            texture(u_image, o2).rgb * fw2 +
            texture(u_image, o3).rgb * fw3 +
            texture(u_image, o4).rgb * fw4 +
            texture(u_image, o5).rgb * fw5 +
            texture(u_image, o6).rgb * fw6 +
            texture(u_image, o7).rgb * fw7 +
            texture(u_image, o8).rgb * fw8
          ) / fwSum;
          float despillMix = clamp((1.0 - subjectMaskPre) * 0.92 + 0.08 * clamp(u_maskExtra.w, 0.0, 1.0), 0.0, 0.95);
          color = mix(color, fgAccum, despillMix);
        }
      }
    } else {
      vec2 p = (uv - vec2(0.5, 0.52)) * vec2(1.42, 0.96);
      float dist = length(p);
      float feather = mix(0.03, 0.18, clamp(u_preset.w, 0.0, 1.0));
      subjectMaskPre = 1.0 - smoothstep(0.40 - feather * 0.5, 0.44 + feather, dist);
    }
  }

  // Optics: Lateral Chromatic Aberration reduction
  if (u_lens.z > 0.0001) {
    vec2 caShift = centered * u_lens.z;
    float rFix = texture(u_image, mapToSourceUv(clamp(displayUv - caShift, 0.0, 1.0))).r;
    float bFix = texture(u_image, mapToSourceUv(clamp(displayUv + caShift, 0.0, 1.0))).b;
    color = vec3(rFix, color.g, bFix);
  }

  // Optics: Radial Lens Vignette
  if (abs(u_optics.x) > 0.001) {
    float vigGain = clamp(1.0 + u_optics.x * r2 * 2.2, 0.25, 2.2);
    color *= vigGain;
  }

  // Poles Wajah (Edge-preserving skin smoothing + brighten + warm glow + soft under-eye shadows)
  if (u_retouch.x + u_retouch.y + u_retouch.z + u_retouch.w > 0.005) {
    float skinW = skinMaskYCbCr(color);
    if (skinW > 0.01) {
      if (u_retouch.x > 0.005) {
        vec2 stepUv = vec2(0.0045) * (0.6 + u_retouch.x * 0.9);
        vec3 acc = color * 2.0;
        float wSum = 2.0;
        vec3 s1 = texture(u_image, clamp(finalUv + vec2(stepUv.x, 0.0), 0.0, 1.0)).rgb;
        vec3 s2 = texture(u_image, clamp(finalUv - vec2(stepUv.x, 0.0), 0.0, 1.0)).rgb;
        vec3 s3 = texture(u_image, clamp(finalUv + vec2(0.0, stepUv.y), 0.0, 1.0)).rgb;
        vec3 s4 = texture(u_image, clamp(finalUv - vec2(0.0, stepUv.y), 0.0, 1.0)).rgb;
        vec3 s5 = texture(u_image, clamp(finalUv + stepUv, 0.0, 1.0)).rgb;
        vec3 s6 = texture(u_image, clamp(finalUv - stepUv, 0.0, 1.0)).rgb;
        vec3 s7 = texture(u_image, clamp(finalUv + vec2(stepUv.x, -stepUv.y), 0.0, 1.0)).rgb;
        vec3 s8 = texture(u_image, clamp(finalUv + vec2(-stepUv.x, stepUv.y), 0.0, 1.0)).rgb;

        // Edge-preserving bilateral weights so eyes/lips/hair stay crisp
        float w1 = exp(-dot(s1 - color, s1 - color) * 28.0);
        float w2 = exp(-dot(s2 - color, s2 - color) * 28.0);
        float w3 = exp(-dot(s3 - color, s3 - color) * 28.0);
        float w4 = exp(-dot(s4 - color, s4 - color) * 28.0);
        float w5 = exp(-dot(s5 - color, s5 - color) * 32.0) * 0.7;
        float w6 = exp(-dot(s6 - color, s6 - color) * 32.0) * 0.7;
        float w7 = exp(-dot(s7 - color, s7 - color) * 32.0) * 0.7;
        float w8 = exp(-dot(s8 - color, s8 - color) * 32.0) * 0.7;
        acc += s1*w1 + s2*w2 + s3*w3 + s4*w4 + s5*w5 + s6*w6 + s7*w7 + s8*w8;
        wSum += w1 + w2 + w3 + w4 + w5 + w6 + w7 + w8;
        vec3 smoothSkin = acc / wSum;
        color = mix(color, smoothSkin, skinW * u_retouch.x * 0.85);
      }

      // Face brighten
      color += color * (u_retouch.y * 0.22 * skinW);

      // Soften dark shadows on skin (under-eye / nasolabial lift)
      float sLum = getLuma(color);
      float darkSkin = pow(1.0 - clamp(sLum, 0.0, 1.0), 1.8) * skinW;
      color += vec3(0.16) * u_retouch.w * darkSkin;

      // Subtle warm healthy skin glow
      color.r += 0.06 * u_retouch.z * skinW;
      color.g += 0.02 * u_retouch.z * skinW;
      color = clamp(color, 0.0, 1.0);
    }
  }

  // Pro Detail & Fine Texture (4-tap shared neighborhood, zero cost when all are 0)
  if (abs(u_effects.x) > 0.004 ||
      u_detail.x > 0.004 ||
      u_detail.y > 0.004 ||
      u_detail.z > 0.004) {
    vec2 dStep = px * 1.4;
    vec3 n1 = texture(u_image, clamp(finalUv + vec2( dStep.x, 0.0), 0.0, 1.0)).rgb;
    vec3 n2 = texture(u_image, clamp(finalUv + vec2(-dStep.x, 0.0), 0.0, 1.0)).rgb;
    vec3 n3 = texture(u_image, clamp(finalUv + vec2(0.0,  dStep.y), 0.0, 1.0)).rgb;
    vec3 n4 = texture(u_image, clamp(finalUv + vec2(0.0, -dStep.y), 0.0, 1.0)).rgb;
    vec3 avg4 = 0.25 * (n1 + n2 + n3 + n4);

    // Color Noise Reduction (chroma-only smoothing preserves luminance sharpness)
    if (u_detail.z > 0.004) {
      float yC = getLuma(color);
      float yA = getLuma(avg4);
      vec3 chromaSmooth = mix(color - vec3(yC), avg4 - vec3(yA), u_detail.z * 0.92);
      color = clamp(vec3(yC) + chromaSmooth, 0.0, 1.0);
    }

    // Luminance Noise Reduction (edge-preserving bilateral weighting)
    if (u_detail.y > 0.004) {
      float sigma = mix(0.05, 0.22, u_detail.y);
      float inv2s = 1.0 / (2.0 * sigma * sigma + 0.0005);
      float w1 = exp(-dot(n1 - color, n1 - color) * inv2s);
      float w2 = exp(-dot(n2 - color, n2 - color) * inv2s);
      float w3 = exp(-dot(n3 - color, n3 - color) * inv2s);
      float w4 = exp(-dot(n4 - color, n4 - color) * inv2s);
      vec3 nr = (color * 1.15 + n1*w1 + n2*w2 + n3*w3 + n4*w4) /
                (1.15 + w1 + w2 + w3 + w4);
      color = mix(color, nr, u_detail.y * 0.88);
    }

    // Fine Texture (high-frequency micro-contrast)
    if (abs(u_effects.x) > 0.004) {
      float tLum = getLuma(color);
      float midProt = 0.35 + 0.65 * (4.0 * tLum * (1.0 - tLum));
      color = clamp(color + (color - avg4) * (u_effects.x * 1.15 * midProt), 0.0, 1.0);
    }

    // Unsharp Mask Sharpening (with noise-floor threshold)
    if (u_detail.x > 0.004) {
      vec3 edge = color - avg4;
      float edgeMask = smoothstep(0.012, 0.055, length(edge));
      color = clamp(color + edge * (u_detail.x * 1.90 * edgeMask), 0.0, 1.0);
    }
  }

  // Wide-radius Clarity (Kejernihan) & Highlight Bloom Glow (Sinar)
  vec3 glowBloomAccum = vec3(0.0);
  if (abs(u_effects.y) > 0.004 || u_effectsExtra.y > 0.004) {
    vec2 wStep = max(px * 6.0, vec2(0.0075));
    vec3 s1 = texture(u_image, clamp(finalUv + vec2( wStep.x, 0.0), 0.0, 1.0)).rgb;
    vec3 s2 = texture(u_image, clamp(finalUv + vec2(-wStep.x, 0.0), 0.0, 1.0)).rgb;
    vec3 s3 = texture(u_image, clamp(finalUv + vec2(0.0,  wStep.y), 0.0, 1.0)).rgb;
    vec3 s4 = texture(u_image, clamp(finalUv + vec2(0.0, -wStep.y), 0.0, 1.0)).rgb;
    vec3 s5 = texture(u_image, clamp(finalUv + vec2( wStep.x,  wStep.y), 0.0, 1.0)).rgb;
    vec3 s6 = texture(u_image, clamp(finalUv + vec2(-wStep.x, -wStep.y), 0.0, 1.0)).rgb;
    vec3 s7 = texture(u_image, clamp(finalUv + vec2( wStep.x, -wStep.y), 0.0, 1.0)).rgb;
    vec3 s8 = texture(u_image, clamp(finalUv + vec2(-wStep.x,  wStep.y), 0.0, 1.0)).rgb;

    if (abs(u_effects.y) > 0.004) {
      vec3 wideAvg = (s1 + s2 + s3 + s4 + s5 + s6 + s7 + s8) * 0.125;
      float cL = getLuma(color);
      float midBell = 4.0 * cL * (1.0 - cL);
      color = clamp(color + (color - wideAvg) * (u_effects.y * 0.90 * midBell), 0.0, 1.0);
    }

    if (u_effectsExtra.y > 0.004) {
      vec3 hSum =
        max(s1 - vec3(0.52), vec3(0.0)) +
        max(s2 - vec3(0.52), vec3(0.0)) +
        max(s3 - vec3(0.52), vec3(0.0)) +
        max(s4 - vec3(0.52), vec3(0.0)) +
        max(s5 - vec3(0.52), vec3(0.0)) +
        max(s6 - vec3(0.52), vec3(0.0)) +
        max(s7 - vec3(0.52), vec3(0.0)) +
        max(s8 - vec3(0.52), vec3(0.0));
      glowBloomAccum = (hSum * 0.125) * 2.15 * vec3(1.04, 1.01, 0.96);
    }
  }

  // 1. Exposure EV
  color *= exp2(u_light.x);

  // 2. White Balance Temperature & Tint
  color.r *= (1.0 + u_color.x * 0.18);
  color.b *= (1.0 - u_color.x * 0.18);
  color.g *= (1.0 - u_color.y * 0.10);

  // 3. Shadows & Highlights
  float lum = getLuma(clamp(color, 0.0, 1.0));
  float shadowW = pow(1.0 - lum, 2.0);
  float highlightW = pow(lum, 2.0);
  color += color * (u_light.w * 0.55 * shadowW);
  color += (1.0 - color) * (u_light.z * 0.40 * highlightW);

  // 4. Contrast
  color = (color - 0.5) * (1.0 + u_light.y * 0.65) + 0.5;
  color = clamp(color, 0.0, 1.0);

  // 4b. Dehaze / Efek Kabut
  if (abs(u_effects.z) > 0.004) {
    if (u_effects.z > 0.0) {
      float amt = u_effects.z * 0.55;
      float minCh = min(color.r, min(color.g, color.b));
      color = clamp((color - vec3(amt * 0.24 * minCh)) / max(0.45, 1.0 - amt * 0.34), 0.0, 1.0);
      float lD = getLuma(color);
      color = clamp(mix(vec3(lD), color, 1.0 + u_effects.z * 0.25), 0.0, 1.0);
    } else {
      float fog = -u_effects.z * 0.48;
      float fL = getLuma(color);
      color = mix(color, vec3(0.84, 0.87, 0.91), fog * (0.45 + 0.55 * (1.0 - fL)));
    }
  }

  // 5. Master + RGB Tone Curve
  color = vec3(
    clamp(sampleCurve16(color.r) + sampleChannelBias(color.r, u_curveR), 0.0, 1.0),
    clamp(sampleCurve16(color.g) + sampleChannelBias(color.g, u_curveG), 0.0, 1.0),
    clamp(sampleCurve16(color.b) + sampleChannelBias(color.b, u_curveB), 0.0, 1.0)
  );

  // 6. Selective HSL
  if (u_hslMagenta.w > 0.5) {
    color = applyHslBands(color);
  }

  // 7. Saturation & Vibrance
  float l = getLuma(color);
  float maxC = max(color.r, max(color.g, color.b));
  float minC = min(color.r, min(color.g, color.b));
  float vibranceBoost = u_color.w * (1.0 - (maxC - minC));
  color = mix(vec3(l), color, max(0.0, 1.0 + u_color.z + vibranceBoost));
  color = clamp(color, 0.0, 1.0);

  // 7b. 3-Way Color Grading (Shadows / Midtones / Highlights + Balance)
  if (u_gradeShadow.a + u_gradeMid.a + u_gradeHigh.a > 0.004) {
    float gL = clamp(getLuma(color) + u_detail.w * 0.22, 0.0, 1.0);
    float wSh = pow(1.0 - gL, 2.0);
    float wHi = pow(gL, 2.0);
    float wMid = clamp(4.0 * gL * (1.0 - gL), 0.0, 1.0);
    vec3 shShift = (u_gradeShadow.rgb - vec3(0.5)) * (u_gradeShadow.a * 0.55 * wSh);
    vec3 midShift = (u_gradeMid.rgb - vec3(0.5)) * (u_gradeMid.a * 0.42 * wMid);
    vec3 hiShift = (u_gradeHigh.rgb - vec3(0.5)) * (u_gradeHigh.a * 0.50 * wHi);
    color = clamp(color + shShift + midShift + hiShift, 0.0, 1.0);
  }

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

  // 9a. AI Portrait Lens Blur / Bokeh (uses ML Kit Subject Mask when available)
  if (u_effectsExtra.z > 0.005) {
    float blurAmt = clamp(u_effectsExtra.z, 0.0, 1.0);
    bool invertFocus = u_effectsExtra.w < 0.0;
    float bokehBoost = abs(u_effectsExtra.w);

    float focusMask = 1.0;
    if (u_maskExtra.z > 0.5) {
      float fm = texture(u_subjectMask, finalUv).r;
      focusMask = smoothstep(0.32, 0.68, fm);
    } else {
      float distC = length((uv - vec2(0.5, 0.48)) * vec2(1.35, 0.95));
      focusMask = 1.0 - smoothstep(0.28, 0.62, distC);
    }
    float blurWeight = invertFocus ? focusMask : (1.0 - focusMask);
    if (blurWeight > 0.01) {
      float rad = mix(0.004, 0.022, blurAmt) * blurWeight;
      vec3 bAcc = vec3(0.0);
      float bW = 0.0;
      vec2 o1 = vec2( 1.0,  0.0) * rad;
      vec2 o2 = vec2(-1.0,  0.0) * rad;
      vec2 o3 = vec2( 0.0,  1.0) * rad;
      vec2 o4 = vec2( 0.0, -1.0) * rad;
      vec2 o5 = vec2( 0.707,  0.707) * rad;
      vec2 o6 = vec2(-0.707, -0.707) * rad;
      vec2 o7 = vec2( 0.707, -0.707) * rad;
      vec2 o8 = vec2(-0.707,  0.707) * rad;
      vec2 o9 = vec2( 0.5,  0.25) * rad;
      vec2 o10 = vec2(-0.5, -0.25) * rad;
      vec2 o11 = vec2(-0.25,  0.5) * rad;
      vec2 o12 = vec2( 0.25, -0.5) * rad;

      vec3 t1 = texture(u_image, clamp(finalUv + o1, 0.0, 1.0)).rgb;
      vec3 t2 = texture(u_image, clamp(finalUv + o2, 0.0, 1.0)).rgb;
      vec3 t3 = texture(u_image, clamp(finalUv + o3, 0.0, 1.0)).rgb;
      vec3 t4 = texture(u_image, clamp(finalUv + o4, 0.0, 1.0)).rgb;
      vec3 t5 = texture(u_image, clamp(finalUv + o5, 0.0, 1.0)).rgb;
      vec3 t6 = texture(u_image, clamp(finalUv + o6, 0.0, 1.0)).rgb;
      vec3 t7 = texture(u_image, clamp(finalUv + o7, 0.0, 1.0)).rgb;
      vec3 t8 = texture(u_image, clamp(finalUv + o8, 0.0, 1.0)).rgb;
      vec3 t9 = texture(u_image, clamp(finalUv + o9, 0.0, 1.0)).rgb;
      vec3 t10 = texture(u_image, clamp(finalUv + o10, 0.0, 1.0)).rgb;
      vec3 t11 = texture(u_image, clamp(finalUv + o11, 0.0, 1.0)).rgb;
      vec3 t12 = texture(u_image, clamp(finalUv + o12, 0.0, 1.0)).rgb;

      float w1 = 1.0 + pow(getLuma(t1), 3.0) * bokehBoost * 3.0;
      float w2 = 1.0 + pow(getLuma(t2), 3.0) * bokehBoost * 3.0;
      float w3 = 1.0 + pow(getLuma(t3), 3.0) * bokehBoost * 3.0;
      float w4 = 1.0 + pow(getLuma(t4), 3.0) * bokehBoost * 3.0;
      float w5 = 1.0 + pow(getLuma(t5), 3.0) * bokehBoost * 3.0;
      float w6 = 1.0 + pow(getLuma(t6), 3.0) * bokehBoost * 3.0;
      float w7 = 1.0 + pow(getLuma(t7), 3.0) * bokehBoost * 3.0;
      float w8 = 1.0 + pow(getLuma(t8), 3.0) * bokehBoost * 3.0;
      float w9 = 1.0 + pow(getLuma(t9), 3.0) * bokehBoost * 2.5;
      float w10 = 1.0 + pow(getLuma(t10), 3.0) * bokehBoost * 2.5;
      float w11 = 1.0 + pow(getLuma(t11), 3.0) * bokehBoost * 2.5;
      float w12 = 1.0 + pow(getLuma(t12), 3.0) * bokehBoost * 2.5;

      bAcc = t1*w1 + t2*w2 + t3*w3 + t4*w4 + t5*w5 + t6*w6 +
             t7*w7 + t8*w8 + t9*w9 + t10*w10 + t11*w11 + t12*w12;
      bW = w1+w2+w3+w4+w5+w6+w7+w8+w9+w10+w11+w12;
      vec3 bokehColor = applyPresetLook(clamp((bAcc / bW) * exp2(u_light.x), 0.0, 1.0), u_preset.x);
      bokehColor = mix(clamp((bAcc / bW) * exp2(u_light.x), 0.0, 1.0), bokehColor, clamp(u_preset.y, 0.0, 1.0));
      color = mix(color, bokehColor, blurWeight * clamp(blurAmt * 1.15, 0.0, 1.0));
    }
  }

  // 9b. Highlight Glow (Sinar), Creative Vignette & Organic Film Grain
  if (u_effectsExtra.y > 0.004) {
    vec3 bloom = clamp(glowBloomAccum * (u_effectsExtra.y * 0.92), 0.0, 0.85);
    color = clamp(1.0 - (1.0 - color) * (1.0 - bloom), 0.0, 1.0);
  }
  if (abs(u_effects.w) > 0.004) {
    float vr = smoothstep(0.20, 0.82, length((uv - 0.5) * vec2(1.15, 1.0)));
    if (u_effects.w < 0.0) {
      color *= mix(1.0, max(0.08, 1.0 + u_effects.w * 0.92), vr);
    } else {
      color = mix(color, vec3(1.0), vr * u_effects.w * 0.70);
    }
  }
  if (u_effectsExtra.x > 0.004) {
    vec2 gCoord = floor(FlutterFragCoord().xy * 0.75);
    float h1 = fract(sin(dot(gCoord, vec2(12.9898, 78.233))) * 43758.5453);
    float h2 = fract(sin(dot(gCoord + vec2(19.31, 7.17), vec2(39.346, 11.135))) * 24634.6345);
    float grainNoise = (h1 + h2) - 1.0;
    float gLum = getLuma(color);
    float midW = 0.25 + 0.75 * (1.0 - abs(gLum * 2.0 - 1.0));
    color = clamp(color + vec3(grainNoise * u_effectsExtra.x * 0.16 * midW), 0.0, 1.0);
  }

  // 10. Seamless Anti-Aliased Background Composite (mask & despill already computed pre-grade!)
  float bgMode = bgModePre;
  float alpha = src.a;
  if (bgMode > 0.5) {
    float subjectMask = subjectMaskPre;

    if (bgMode < 1.5) {
      // Clean dark studio checkerboard for transparent cutout preview
      vec2 grid = floor(FlutterFragCoord().xy / 9.0);
      float checker = mod(grid.x + grid.y, 2.0);
      vec3 bgCheck = mix(vec3(0.10), vec3(0.16), checker);
      color = mix(bgCheck, color, subjectMask);
    } else if (bgMode < 3.5) {
      // Solid custom background color (Putih, Hitam, Biru Pasfoto, Merah, Kustom, dll.)
      color = mix(u_bgColor.rgb, color, subjectMask);
    } else {
      // 9-tap soft bokeh blur background
      vec2 r = vec2(0.012);
      vec3 blurred = (
        texture(u_image, clamp(finalUv + vec2(r.x, 0.0), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv - vec2(r.x, 0.0), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv + vec2(0.0, r.y), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv - vec2(0.0, r.y), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv + vec2(r.x, r.y), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv - vec2(r.x, r.y), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv + vec2(r.x, -r.y), 0.0, 1.0)).rgb +
        texture(u_image, clamp(finalUv - vec2(r.x, -r.y), 0.0, 1.0)).rgb +
        src.rgb
      ) / 9.0;
      color = mix(blurred, color, subjectMask);
    }
  }

  fragColor = vec4(clamp(color, 0.0, 1.0), alpha);
}
