<div align="center">

  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/frem_logo_dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/frem_logo_light.png" />
    <img src="docs/assets/frem_logo_light.png" width="260" alt="Frem" />
  </picture>

  <br /><br />

  <p align="center">
    <a href="README.md">
      <img src="https://img.shields.io/badge/%F0%9F%87%AE%F0%9F%87%A9%20Indonesia-3F3F46?style=for-the-badge&labelColor=111115" alt="Bahasa Indonesia" />
    </a>
    <a href="README_EN.md">
      <img src="https://img.shields.io/badge/%F0%9F%87%BA%F0%9F%87%B8%20English-2563EB?style=for-the-badge&labelColor=111115" alt="English" />
    </a>
  </p>

  <p align="center">
    <a href="#-features"><b>Features</b></a> •
    <a href="#-system-architecture"><b>Architecture</b></a> •
    <a href="#-download-now"><b>Download</b></a> •
    <a href="#-development"><b>Development</b></a> •
    <a href="docs/ARCHITECTURE.md"><b>Technical Docs</b></a> •
    <a href="https://github.com/10969ipan/frem-apps/issues/new/choose"><b>Support</b></a>
  </p>

  <div align="center">
    <a href="https://github.com/10969ipan/frem-apps/releases/tag/v1.0.0">
      <img src="https://img.shields.io/badge/v1.0.0-Beta-F59E0B?style=for-the-badge&labelColor=111115&logo=github" alt="Frem v1.0.0 Beta" />
    </a>
    <a href="https://github.com/10969ipan/frem-apps/releases">
      <img src="https://img.shields.io/github/downloads/10969ipan/frem-apps/total?style=for-the-badge&color=2563EB&labelColor=111115&logo=github" alt="Downloads" />
    </a>
    <a href="https://github.com/10969ipan/frem-apps/stargazers">
      <img src="https://img.shields.io/github/stars/10969ipan/frem-apps?style=for-the-badge&color=3F3F46&labelColor=111115&logo=github" alt="GitHub Stars" />
    </a>
    <img src="https://img.shields.io/badge/Platform-Android%20%7C%20iOS-3F3F46?style=for-the-badge&labelColor=111115" alt="Platform" />
    <img src="https://img.shields.io/badge/Flutter-3.x%20%7C%20Dart-02569B?style=for-the-badge&labelColor=111115&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Processing-100%25%20On--Device-16A34A?style=for-the-badge&labelColor=111115" alt="On-Device" />
  </div>

</div>

<br />

> [!IMPORTANT]
> **Official Downloads Only:** **Frem** is currently distributed officially via [GitHub Releases](https://github.com/10969ipan/frem-apps/releases/latest) as an Android testing APK (`frem-apps.apk`). Always download from this repository.

**Frem** is a non-destructive mobile photo editing studio that keeps original RAW/gallery files completely separate from studio edits. Every adjustment is stored as lightweight parameters (`EditConfig`), enabling instant *Undo/Redo*, *Before/After* comparison, edit *Snapshots*, and batch preset copy/paste without duplicating heavy image files.

---

## Design previews

These mockups come from Frem Desain Draft. The current app may look different.

| Batch editing | HSL color controls | Export settings |
| :---: | :---: | :---: |
| <img src="docs/assets/previews/batch.png" alt="Batch editing" width="235" /> | <img src="docs/assets/previews/hsl.png" alt="HSL color controls" width="235" /> | <img src="docs/assets/previews/export.png" alt="Export settings" width="235" /> |

### Android development build

These changes are on `main` and may be absent from the published APK.

- **Camera2** saves a DNG alongside the JPEG on supported Android 10+ devices. The editor opens the JPEG.
- **Live histogram** overlays RGB and luminance on the top right of the photo, with shadow and highlight clipping percentages.
- **Adaptive performance** adjusts preview resolution and histogram sampling to device load. Export settings stay unchanged.

---

## ✨ Features

<div align="center" id="features">

<table>
  <tr>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Non-Destructive Studio Editor</h3>
        <ul>
          <li><strong>60:40</strong> canvas layout with full-width single-column sliders</li>
          <li><em>Pinch-to-Zoom</em> (1×–5×) and swipe left/right between photos</li>
          <li>Glitch-free GPU <strong>Split Before/After</strong> curtain</li>
          <li><em>Live RGB Histogram</em> &amp; composition grid guides</li>
          <li>Multi-step <em>Undo/Redo</em> stack without duplicating files</li>
          <li>Named edit versions (<em>Snapshots</em>) per photo</li>
        </ul>
      </div>
    </td>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Light, Color &amp; Effects</h3>
        <ul>
          <li><em>Exposure (EV)</em>, <em>Contrast</em>, <em>Highlights</em>, <em>Shadows</em> &amp; <em>Auto Light</em></li>
          <li><strong>Master &amp; RGB Tone Curves</strong></li>
          <li><em>Temperature</em>, <em>Tint</em>, <em>Saturation</em> &amp; <em>Vibrance</em></li>
          <li><strong>8-Channel HSL</strong> &amp; <strong>3-Way Color Grading</strong></li>
          <li><em>Texture</em>, <em>Clarity</em>, <em>Dehaze</em>, <em>Vignette</em>, <em>Film Grain</em> &amp; <em>Glow</em></li>
          <li><em>Sharpen</em>, <em>Noise</em> &amp; <em>Color Noise Reduction</em></li>
          <li><em>Face Retouch</em> (edge-preserving YCbCr bilateral filter)</li>
        </ul>
      </div>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Lens, Bokeh &amp; Crop</h3>
        <ul>
          <li><em>Lens Blur / Bokeh</em> (<code>f/1.4–f/16</code>) driven by subject matte</li>
          <li>Aspect-preserving horizon rotation with no black corners</li>
          <li>Vertical &amp; horizontal perspective correction</li>
          <li>Lens distortion, chromatic aberration &amp; vignette fixes</li>
          <li>Manual free-form crop, 90° rotate &amp; H/V flip</li>
          <li><strong>13 aspect templates</strong> (IG Feed, Square, Story/TikTok, YouTube, FB Cover, X Banner, LinkedIn, ID 3×4, 4R Print, 4:3, 3:2)</li>
        </ul>
      </div>
    </td>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Masking &amp; HD Background Removal</h3>
        <ul>
          <li>Selective <em>Sky</em>, <em>Linear Gradient</em> &amp; <em>Radial Gradient</em> masks</li>
          <li><strong>Transparent</strong>, <strong>Solid Color</strong> (HSV picker &amp; presets) &amp; <strong>Blur</strong> modes</li>
          <li><strong>ML Kit Subject &amp; Selfie Segmentation</strong> via Play Services (0 MB APK bloat)</li>
          <li><strong>O(N) Color-Guided Filter</strong> (<code>maxEdge 640px</code>, native aspect ratio)</li>
          <li>Halo pruning &amp; <em>pre-grade despill</em> for seamless hair/collar edges</li>
          <li><em>Edge Refine</em> &amp; interactive <em>Restore / Erase</em> brush</li>
        </ul>
      </div>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Presets, Gallery &amp; Collage</h3>
        <ul>
          <li><strong>18 built-in presets</strong> + custom presets &amp; recent usage strip</li>
          <li>Parameter change summary &amp; cross-photo copy/paste</li>
          <li>Preset backup/import in <strong><code>.json</code> &amp; Adobe Lightroom <code>.xmp</code></strong></li>
          <li>Separate <strong>Device</strong> (RAW/original) &amp; <strong>Edits</strong> views</li>
          <li>Album, media type &amp; date filtering (<em>Day / Week / Month</em>)</li>
          <li><em>Square Grid</em>, <em>Justified Grid</em>, <em>List</em> &amp; floating <em>Hold-to-Select</em> dock</li>
          <li><strong>2–4 photo Collage</strong> builder with unified album picker</li>
        </ul>
      </div>
    </td>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Export, Watermark &amp; System</h3>
        <ul>
          <li>Real-time (0–100%) streaming export in a background Isolate</li>
          <li><strong>Transparent PNG</strong>, <strong>JPEG</strong>, <strong>WebP</strong> &amp; <strong>DNG / XMP</strong></li>
          <li><em>Original / 4K / 2K / Web</em> resolution &amp; <strong>Display P3 / sRGB</strong> ICC</li>
          <li><strong>EXIF</strong> preservation &amp; batch gallery saving</li>
          <li>Custom <strong>text or image/logo watermark</strong> (free X/Y, scale, opacity)</li>
          <li><strong>Dark / Light / System</strong> themes &amp; <strong>Low-RAM Mode (720 px max)</strong></li>
          <li><strong>5 languages</strong> (<code>ID</code>, <code>EN</code>, <code>JA</code>, <code>ZH</code>, <code>KO</code>)</li>
        </ul>
      </div>
    </td>
  </tr>
</table>

</div>

---

## 🏗️ System Architecture

Frem uses a **Feature-First Layered Architecture** separating UI, non-destructive Riverpod state, real-time GLSL GPU shader rendering, on-device segmentation, and an Isolate-based export pipeline with strict preview-to-export parity (*WYSIWYG*).

```mermaid
flowchart TB
    subgraph UI["Presentation Layer (Flutter + Material Symbols)"]
        Router["GoRouter Shell (Home · Edit · Gallery · Settings)"]
        EditorUI["Editor Workspace (60:40 · Split Compare · Histogram)"]
        Tools["Collage · Preset Manager · Export Flow"]
    end

    subgraph State["State & Domain Layer (Riverpod)"]
        Prefs["AppPreferencesController<br/>(Theme · Locale · Watermark · Grid · RAM Mode)"]
        Lib["PhotoLibraryController<br/>(Edits · Snapshots · Presets · Clipboard)"]
        Hist["EditHistoryController<br/>(Non-destructive Undo / Redo)"]
        Models["EditConfig · PhotoAsset · ExportOptions"]
    end

    subgraph Engine["On-Device Processing Engine"]
        Proxy["PhotoProxyLoader (LRU Bounded)<br/>540-1080 px · 96px Hist · 640px Mask"]
        Shader["GLSL Fragment Shader<br/>assets/shaders/frem_editor.frag"]
        Seg["ML Kit Subject/Selfie Segmentation +<br/>O(N) 3-Channel Color-Guided Filter"]
        Cache["FremSubjectMatteCache &<br/>FremEditedThumbCache (LRU)"]
        Native["Native C++17 Engine (dart:ffi)<br/>DNG Parser · SIMD Histogram · Color Export"]
    end

    subgraph Export["Export & Storage Layer"]
        Iso["FremExportPipeline (Isolate.spawn)<br/>Streaming Progress · Pre-Grade Despill · Watermark"]
        Codec["IccExifWriter & LightroomXmpCodec<br/>Display P3 / sRGB · EXIF · XMP"]
        Storage["SharedPreferences · LRU Disk Cache<br/>MediaStore / PhotoKit (gal & photo_manager)"]
    end

    Router --> EditorUI
    Router --> Tools
    Router --> Lib
    Router --> Prefs
    EditorUI --> Hist
    EditorUI --> Proxy
    EditorUI --> Shader
    EditorUI --> Seg
    Tools --> Iso

    Hist --> Models
    Lib --> Models
    Proxy --> Shader
    Seg --> Cache
    Cache --> Shader
    Cache --> Iso
    Native -.->|"dart:ffi ABI contract"| Engine

    Iso --> Codec
    Codec --> Storage
    Prefs --> Storage
    Lib --> Storage
```

<div align="center">
  <a href="docs/ARCHITECTURE.md">
    <img src="https://img.shields.io/badge/Read%20Full%20Architecture%20Docs%20(ID)-2563EB?style=for-the-badge&labelColor=111115" alt="Architecture Docs" />
  </a>
</div>

---

## 📥 Download Now

<div align="center" id="download-now">

<h2>Testing Release (Android)</h2>

<table>
  <thead>
    <tr>
      <th align="center">Direct APK Download</th>
      <th align="center">GitHub Releases Page</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center">
        <a href="https://github.com/10969ipan/frem-apps/releases/download/v1.0.0/frem-apps.apk">
          <img src="https://img.shields.io/badge/Download%20frem--apps.apk-v1.0.0%20Beta%20(92.7%20MB)-2563EB?style=for-the-badge&logo=android&logoColor=white&labelColor=111115" alt="Download frem-apps.apk" />
        </a>
      </td>
      <td align="center">
        <a href="https://github.com/10969ipan/frem-apps/releases/tag/v1.0.0">
          <img src="https://img.shields.io/badge/GitHub%20Releases-v1.0.0%20Beta-3F3F46?style=for-the-badge&logo=github&logoColor=white&labelColor=111115" alt="GitHub Releases" />
        </a>
      </td>
    </tr>
  </tbody>
</table>

</div>

**Installation Steps:**
1. Download **`frem-apps.apk`** and tap to install.
2. Enable **Install unknown apps** if prompted by your browser or file manager.
3. If Google Play Protect displays a warning, tap **More details → Install anyway**.

---

## 🛠️ Development

```bash
flutter pub get
flutter gen-l10n
dart analyze lib test
flutter test
flutter run
flutter build apk --release
```

---

## 🔒 Privacy & Security

All editing, histogram analysis, subject segmentation, and image export happen **100% locally on your device**. No photos or personal data are uploaded to external servers. Gallery permissions are used strictly to open selected photos and save exported files without modifying or deleting originals.

---

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/frem_logo_dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/frem_logo_light.png" />
    <img src="docs/assets/frem_logo_light.png" width="110" alt="Frem" />
  </picture>
  <p><sub>If you find this project useful, please consider giving it a ⭐</sub></p>
</div>
