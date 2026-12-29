---
name: "Frem"
description: "Ultra-minimalist, monochrome black-and-white mobile photo editing design system with a restrained precision blue accent for Frem."
---

## Overview

Frem is an ultra-minimalist, professional-grade mobile photo editing application built around a pure black-and-white studio aesthetic with a restrained blue accent. Designed for mobile photographers and retouchers, the interface disappears into deep neutral blacks and crisp white typography so the photograph commands 100% of the visual attention.

The aesthetic combines **Stark Minimalism** with **Technical Precision**: true neutral charcoal-black surfaces prevent glare and color cast, white controls provide effortless contrast, and a single precision blue accent marks active adjustments—Curves, HSL Color Grading, Selective Masking, RAW Lens Correction, and Presets.

## Colors

The palette is strictly monochrome—deep neutral blacks (`#0A0A0A` to `#292929`) paired with crisp white (`#FFFFFF` / `#F4F4F5`) in dark mode, and clean white (`#FFFFFF`) with deep black (`#0A0A0A`) in light mode. A restrained precision blue (`#2563EB` / `#60A5FA`) appears sparingly for active slider thumbs, active tool states, and the primary export action.

- **Primary:** Restrained precision blue used sparingly for active states, slider thumbs, and primary export actions.
- **Secondary:** Pure neutral gray-white for subtle badges and inactive controls.
- **Tertiary:** Cool slate-blue for curve highlights and subtle telemetry.
- **Neutral Surfaces:** Pure achromatic charcoal-black tiers (`#0A0A0A`, `#121212`, `#18181B`, `#202024`, `#2A2A2E`) with zero color tint so photographs are judged accurately.

```yaml
colors:
  light:
    primary: "#1D4ED8"
    on-primary: "#FFFFFF"
    primary-container: "#2563EB"
    on-primary-container: "#FFFFFF"
    secondary: "#52525B"
    on-secondary: "#FFFFFF"
    secondary-container: "#E4E4E7"
    on-secondary-container: "#18181B"
    tertiary: "#2563EB"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#DBEAFE"
    on-tertiary-container: "#1E3A8A"
    error: "#DC2626"
    on-error: "#FFFFFF"
    error-container: "#FEE2E2"
    on-error-container: "#7F1D1D"
    background: "#FFFFFF"
    on-background: "#0A0A0A"
    surface: "#FFFFFF"
    surface-dim: "#F4F4F5"
    surface-bright: "#FFFFFF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#FAFAFA"
    surface-container: "#F4F4F5"
    surface-container-high: "#E4E4E7"
    surface-container-highest: "#D4D4D8"
    on-surface: "#0A0A0A"
    surface-variant: "#E4E4E7"
    on-surface-variant: "#52525B"
    outline: "#71717A"
    outline-variant: "#E4E4E7"
    inverse-surface: "#18181B"
    inverse-on-surface: "#FAFAFA"
    inverse-primary: "#60A5FA"
    shadow: "#000000"
    scrim: "#000000"
  dark:
    primary: "#60A5FA"
    on-primary: "#09090B"
    primary-container: "#2563EB"
    on-primary-container: "#FFFFFF"
    secondary: "#E4E4E7"
    on-secondary: "#09090B"
    secondary-container: "#27272A"
    on-secondary-container: "#E4E4E7"
    tertiary: "#93C5FD"
    on-tertiary: "#09090B"
    tertiary-container: "#1E3A8A"
    on-tertiary-container: "#DBEAFE"
    error: "#F87171"
    on-error: "#09090B"
    error-container: "#7F1D1D"
    on-error-container: "#FEE2E2"
    background: "#0A0A0A"
    on-background: "#FAFAFA"
    surface: "#0A0A0A"
    surface-dim: "#0A0A0A"
    surface-bright: "#27272A"
    surface-container-lowest: "#08080A"
    surface-container-low: "#121214"
    surface-container: "#18181B"
    surface-container-high: "#222226"
    surface-container-highest: "#2C2C32"
    on-surface: "#FAFAFA"
    surface-variant: "#27272A"
    on-surface-variant: "#A1A1AA"
    outline: "#71717A"
    outline-variant: "#27272A"
    inverse-surface: "#FAFAFA"
    inverse-on-surface: "#18181B"
    inverse-primary: "#2563EB"
    shadow: "#000000"
    scrim: "#000000"
```

## Typography

Typography balances clean geometric headers with ultra-legible UI labels and monospaced numeric telemetry. **Wix Madefor Display** anchors screen titles and modal headers. **Instrument Sans** handles all tool labels, tabs, and descriptions with crisp legibility at compact mobile sizes. **Red Hat Mono** renders numeric slider values (`+0.45`, `-12`, `5600K`), EXIF metadata (`ISO 100 · f/2.8 · 1/500s`), and histogram readouts with `tabular-nums` so values never jitter while scrubbing.

```yaml
typography:
  display-lg:
    fontFamily: "Wix Madefor Display"
    fontSize: 40px
    fontWeight: 600
    lineHeight: 44px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Wix Madefor Display"
    fontSize: 28px
    fontWeight: 600
    lineHeight: 34px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Wix Madefor Display"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 30px
    letterSpacing: -0.2px
  headline-md:
    fontFamily: "Wix Madefor Display"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 26px
    letterSpacing: -0.15px
  title-md:
    fontFamily: "Instrument Sans"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  title-sm:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  body-md:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Instrument Sans"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0.2px
  label-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 12px
    letterSpacing: 0.3px
  mono-md:
    fontFamily: "Red Hat Mono"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0px
  mono-sm:
    fontFamily: "Red Hat Mono"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0.2px
```

## Layout & Spacing

The mobile editor uses a **Focused Edge-to-Edge Studio Layout** (`390px` viewport) built on a strict `4px` base step. The central photograph occupies maximum vertical real estate inside a `surface-container-lowest` matte stage, framed by a compact top utility bar (`48px` min-height) and a bottom-docked precision control deck (`surface-container-low`). Interactive sliders, preset thumbnails, and tool tabs maintain at least `40px` touch targets with `8px`–`12px` gaps so thumb adjustments never collide.

```yaml
spacing:
  gutter-2xs: 4px
  gutter-xs: 8px
  gutter-sm: 12px
  gutter-md: 16px
  gutter-lg: 24px
  gutter-xl: 32px
  page-margin: 16px
```

## Elevation & Depth

Hierarchy relies on **Tonal Layering** and **Subtle 1px Ghost Outlines** rather than drop shadows. On dark surfaces, stepping from `surface-container-lowest` (`#0C0E16` behind the photo) to `surface-container-low` (`#191B23` for the control deck) and `surface-container-high` (`#282A32` for active pills and floating badges) establishes clear separation without visual noise. Floating overlays such as the live RGB histogram or before/after pill use `outline-variant` (`1px`) hairlines to stay crisp over bright or dark areas of a photograph.

## Shapes

Controls use tight, disciplined corner radii that feel engineered rather than bubbly. Buttons, segmented pills, and preset thumbnails use `8px` (`DEFAULT`) or `12px` (`md`), while bottom sheets and control decks use `16px` (`lg`) top corners. Circular `full` (`9999px`) radii are reserved for slider thumbs, color wheel nodes, and compact floating icon pills.

```yaml
rounded:
  sm: 4px
  DEFAULT: 8px
  md: 12px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Interactions feel immediate and tactile, like physical camera dials. Slider scrubbing and tool tab switches respond within `100ms`, while tool drawers and modal sheets enter smoothly over `220ms` with a decelerating curve. Nothing loops or animates purely for decoration, and all transitions respect `prefers-reduced-motion`.

```yaml
motion:
  state-change:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

Copy is concise, technical, and action-oriented in Indonesian with standard international photography terms (`RAW`, `EV`, `HSL`, `RGB`, `LUT`, `Preset`, `Masking`) kept intact so pro users recognize tools immediately. Labels use sentence case (`Ekspor Foto`, `Kurva Nada`, `Koreksi Lensa`) and avoid filler words. Numeric parameters always display explicit signs and units (`+0.35 EV`, `-14`, `5400K`).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Slider** → `@components/slider.html` — `slider-continuous`, `slider-discrete`, `slider-range`
- **Tabs** → `@components/tabs.html` — `tabs-horizontal`, `tabs-with-icon`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
