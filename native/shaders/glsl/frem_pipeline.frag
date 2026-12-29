#version 300 es
// Single-source Frem GPU Fragment Shader (compiled via SPIRV-Cross to GLES 3.0 & Metal MSL)
precision highp float;

in vec2 v_texCoord;
out vec4 fragColor;

uniform sampler2D u_image;
uniform sampler2D u_toneCurveLut; // 256x1 1D-LUT for RGB Tone Curve

// Light
uniform float u_exposureEv;   // -5.0 .. +5.0
uniform float u_contrast;     // -1.0 .. +1.0
uniform float u_highlights;   // -1.0 .. +1.0
uniform float u_shadows;      // -1.0 .. +1.0

// Color
uniform float u_temperature;  // normalized -1.0 .. +1.0 around 5400K
uniform float u_saturation;   // -1.0 .. +1.0
uniform float u_vibrance;     // -1.0 .. +1.0

// Before / After toggle
uniform int u_showOriginal;

float luminance(vec3 c) {
  return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void main() {
  vec4 src = texture(u_image, v_texCoord);
  if (u_showOriginal == 1) {
    fragColor = src;
    return;
  }

  vec3 color = src.rgb;

  // 1. Exposure (EV stop scaling in linear-approximated space)
  color *= exp2(u_exposureEv);

  // 2. White Balance Temperature shift
  color.r *= (1.0 + u_temperature * 0.18);
  color.b *= (1.0 - u_temperature * 0.18);

  // 3. Shadows & Highlights recovery
  float lum = luminance(clamp(color, 0.0, 1.0));
  float shadowMask = pow(1.0 - lum, 2.0);
  float highlightMask = pow(lum, 2.0);
  color += color * (u_shadows * 0.5 * shadowMask);
  color += (1.0 - color) * (u_highlights * 0.35 * highlightMask);

  // 4. Contrast around mid-gray pivot
  float contrastFactor = 1.0 + u_contrast * 0.6;
  color = (color - 0.5) * contrastFactor + 0.5;

  // 5. Saturation & Vibrance
  float l = luminance(color);
  float maxC = max(color.r, max(color.g, color.b));
  float minC = min(color.r, min(color.g, color.b));
  float sat = maxC - minC;
  float vibranceBoost = u_vibrance * (1.0 - sat);
  color = mix(vec3(l), color, max(0.0, 1.0 + u_saturation + vibranceBoost));

  // TODO(Phase 1): Sample u_toneCurveLut, HSL selective channels, 3D LUT preset, and mask layers.

  fragColor = vec4(clamp(color, 0.0, 1.0), src.a);
}
