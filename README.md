<div align="center">

  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/frem_logo_dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/frem_logo_light.png" />
    <img src="docs/assets/frem_logo_light.png" width="260" alt="Frem" />
  </picture>

  <br /><br />

  <p align="center">
    <a href="README.md">
      <img src="https://img.shields.io/badge/%F0%9F%87%AE%F0%9F%87%A9%20Indonesia-2563EB?style=for-the-badge&labelColor=111115" alt="Bahasa Indonesia" />
    </a>
    <a href="README_EN.md">
      <img src="https://img.shields.io/badge/%F0%9F%87%BA%F0%9F%87%B8%20English-3F3F46?style=for-the-badge&labelColor=111115" alt="English" />
    </a>
  </p>

  <p align="center">
    <a href="#-fitur-utama"><b>Fitur</b></a> •
    <a href="#-arsitektur-sistem"><b>Arsitektur</b></a> •
    <a href="#-unduh-sekarang"><b>Unduh</b></a> •
    <a href="#-pengembangan"><b>Pengembangan</b></a> •
    <a href="docs/ARCHITECTURE.md"><b>Dokumentasi Teknis</b></a> •
    <a href="https://github.com/10969ipan/frem-apps/issues/new/choose"><b>Dukungan</b></a>
  </p>

  <div align="center">
    <a href="https://github.com/10969ipan/frem-apps/releases/tag/v1.0.0">
      <img src="https://img.shields.io/badge/v1.0.0-Beta-F59E0B?style=for-the-badge&labelColor=111115&logo=github" alt="Frem v1.0.0 Beta" />
    </a>
    <a href="https://github.com/10969ipan/frem-apps/releases">
      <img src="https://img.shields.io/github/downloads/10969ipan/frem-apps/total?style=for-the-badge&color=2563EB&labelColor=111115&logo=github" alt="Total Unduhan" />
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
> **Sumber Unduhan Resmi:** Saat ini **Frem** didistribusikan secara resmi melalui [GitHub Releases](https://github.com/10969ipan/frem-apps/releases/latest) dalam format APK pengujian Android (`frem-apps.apk`). Pastikan hanya mengunduh dari tautan resmi repository ini.

**Frem** adalah studio penyuntingan foto non-destruktif yang memisahkan berkas asli (RAW / galeri perangkat) dari data suntingan. Seluruh penyesuaian disimpan sebagai parameter ringan (`EditConfig`) sehingga *Undo/Redo*, perbandingan *Before/After*, *Snapshot* versi, serta salin-tempel preset lintas foto berjalan cepat tanpa membebani memori.

---

## Pratinjau desain

Tiga contoh ini berasal dari Frem Desain Draft. Tampilan aplikasi saat ini bisa berbeda.

| Edit batch | Warna HSL | Pengaturan ekspor |
| :---: | :---: | :---: |
| <img src="docs/assets/previews/batch.png" alt="Edit batch" width="235" /> | <img src="docs/assets/previews/hsl.png" alt="Warna HSL" width="235" /> | <img src="docs/assets/previews/export.png" alt="Pengaturan ekspor" width="235" /> |

### Versi pengembangan Android

Perubahan di cabang `main` ini belum tentu tersedia di APK yang sudah diterbitkan.

- **Camera2** menyimpan DNG bersama JPEG pada perangkat Android 10 ke atas yang mendukung RAW. Editor membuka JPEG.
- **Histogram langsung** menampilkan RGB, luminans, dan persentase piksel hitam serta putih di pojok kanan atas foto.
- **Performa adaptif** menyesuaikan resolusi pratinjau dan sampel histogram dengan beban perangkat. Pengaturan ekspor tetap sama.

---

## ✨ Fitur Utama

<div align="center" id="features">

<table>
  <tr>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Studio Editor Non-Destruktif</h3>
        <ul>
          <li>Kanvas <strong>60:40</strong> presisi dengan slider satu kolom penuh</li>
          <li><em>Pinch-to-Zoom</em> (1×–5×) dan geser kiri/kanan antar foto</li>
          <li>Perbandingan <strong>Split Before/After</strong> berbasis GPU tanpa glitch</li>
          <li><em>Live RGB Histogram</em> dan panduan grid komposisi</li>
          <li>Riwayat <em>Undo/Redo</em> multi-langkah tanpa duplikasi file</li>
          <li>Penyimpanan banyak versi (<em>Snapshot</em>) dalam satu foto</li>
        </ul>
      </div>
    </td>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Cahaya, Warna &amp; Efek</h3>
        <ul>
          <li><em>Exposure (EV)</em>, <em>Contrast</em>, <em>Highlights</em>, <em>Shadows</em> &amp; <em>Auto Light</em></li>
          <li><strong>Master &amp; RGB Tone Curve</strong> presisi tinggi</li>
          <li><em>Temperature</em>, <em>Tint</em>, <em>Saturation</em> &amp; <em>Vibrance</em></li>
          <li><strong>HSL 8-kanal</strong> dan <strong>3-Way Color Grading</strong></li>
          <li><em>Texture</em>, <em>Clarity</em>, <em>Dehaze</em>, <em>Vignette</em>, <em>Film Grain</em> &amp; <em>Glow</em></li>
          <li><em>Sharpen</em>, <em>Noise</em> &amp; <em>Color Noise Reduction</em></li>
          <li><em>Poles Wajah</em> (YCbCr bilateral filter yang menjaga detail)</li>
        </ul>
      </div>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Lensa, Bokeh &amp; Crop</h3>
        <ul>
          <li><em>Lens Blur / Bokeh</em> (<code>f/1.4–f/16</code>) berbasis segmentasi subjek</li>
          <li>Rotasi horizon menjaga rasio aspek asli tanpa sudut hitam</li>
          <li>Koreksi perspektif vertikal &amp; horizontal</li>
          <li>Koreksi distorsi lensa, aberasi kromatik &amp; vignette</li>
          <li>Crop bebas manual, putar 90° &amp; balik horizontal/vertikal</li>
          <li><strong>13 template rasio</strong> (IG Feed, Square, Story/TikTok, YouTube, FB Cover, X Banner, LinkedIn, Pasfoto 3×4, Cetak 4R, 4:3, 3:2)</li>
        </ul>
      </div>
    </td>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Masking &amp; Hapus Latar HD</h3>
        <ul>
          <li>Mask selektif <em>Sky</em>, <em>Linear Gradient</em> &amp; <em>Radial Gradient</em></li>
          <li>Mode <strong>Transparan</strong>, <strong>Ganti Warna</strong> (pasfoto &amp; pemilih HSV), serta <strong>Blur</strong></li>
          <li><strong>ML Kit Subject &amp; Selfie Segmentation</strong> via Play Services (0 MB beban APK)</li>
          <li><strong>O(N) Color-Guided Filter</strong> beresolusi tinggi (<code>maxEdge 640px</code>, rasio asli)</li>
          <li>Pemangkasan halo warna &amp; <em>pre-grade despill</em> untuk tepi rambut bersih</li>
          <li>Kontrol <em>Perhalus Tepi</em> &amp; kuas interaktif <em>Pulihkan / Hapus Area</em></li>
        </ul>
      </div>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Preset, Galeri &amp; Kolase</h3>
        <ul>
          <li><strong>18 preset bawaan</strong> + preset kustom &amp; riwayat terakhir digunakan</li>
          <li>Detail perubahan parameter &amp; salin-tempel preset lintas foto</li>
          <li>Impor / Ekspor preset <strong><code>.json</code> &amp; <code>.xmp</code> (Adobe Lightroom)</strong></li>
          <li>Pemisahan berkas <strong>Perangkat</strong> (RAW/asli) &amp; salinan <strong>Edit</strong></li>
          <li>Filter album, tipe file, serta waktu (<em>Hari / Minggu / Bulan</em>)</li>
          <li>Tampilan <em>Square Grid</em>, <em>Justified Grid</em>, <em>List</em> &amp; menu <em>Hold-to-Select</em></li>
          <li><strong>Kolase 2–4 foto</strong> dengan pemilih album terpadu</li>
        </ul>
      </div>
    </td>
    <td width="50%" valign="top">
      <div align="left">
        <h3>Ekspor, Watermark &amp; Sistem</h3>
        <ul>
          <li>Ekspor <em>real-time</em> (0–100%) di <em>background Isolate</em></li>
          <li>Format <strong>PNG Transparan</strong>, <strong>JPEG</strong>, <strong>WebP</strong> &amp; <strong>DNG / XMP</strong></li>
          <li>Resolusi <em>Original / 4K / 2K / Web</em> &amp; profil <strong>Display P3 / sRGB</strong></li>
          <li>Pertahankan metadata <strong>EXIF</strong> &amp; simpan massal ke album tujuan</li>
          <li>Watermark <strong>teks atau gambar/logo kustom</strong> (posisi X/Y, ukuran, opasitas)</li>
          <li>Mode tampilan <strong>Gelap / Terang / Sistem</strong> &amp; <strong>Mode Hemat RAM (maks. 720 px)</strong></li>
          <li>Mendukung <strong>5 bahasa</strong> (<code>ID</code>, <code>EN</code>, <code>JA</code>, <code>ZH</code>, <code>KO</code>)</li>
        </ul>
      </div>
    </td>
  </tr>
</table>

</div>

---

## 🏗️ Arsitektur Sistem

Frem menerapkan **Feature-First Layered Architecture** yang memisahkan lapisan UI, manajemen state non-destruktif, mesin render GPU GLSL waktu nyata, segmentasi subjek *on-device*, dan pipeline ekspor berbasis *Isolate* agar tetap ringan dan identik antara pratinjau dengan hasil ekspor (*WYSIWYG*).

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
    Native -.->|"Kontrak ABI dart:ffi"| Engine

    Iso --> Codec
    Codec --> Storage
    Prefs --> Storage
    Lib --> Storage
```

<div align="center">
  <a href="docs/ARCHITECTURE.md">
    <img src="https://img.shields.io/badge/Baca%20Dokumentasi%20Arsitektur%20Lengkap-2563EB?style=for-the-badge&labelColor=111115" alt="Dokumentasi Arsitektur" />
  </a>
</div>

<br />

### Ringkasan Struktur Direktori

```text
frem-apps/
├── assets/          # Logo & ikon aplikasi, font, sampel studio, profil ICC & frem_editor.frag
├── docs/            # Dokumentasi arsitektur mendalam (ARCHITECTURE.md)
├── lib/
│   ├── app/         # Root MaterialApp, tema (Gelap/Terang/Sistem) & GoRouter
│   ├── core/        # Engine GPU/Isolate/Guided Filter, model domain, l10n 5 bahasa & layanan
│   └── features/    # Modul feature-first (onboarding, home, gallery, editor, export, settings, tools)
├── native/          # Kode native C++17 (CMakeLists.txt, frem_engine.h, RAW, SIMD histogram, optics)
└── test/            # Unit test engine & widget test alur aplikasi
```

---

## 📥 Unduh Sekarang

<div align="center" id="download-now">

<h2>Rilis Pengujian (Android)</h2>

<table>
  <thead>
    <tr>
      <th align="center">Unduh Langsung APK</th>
      <th align="center">Halaman Rilis GitHub</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center">
        <a href="https://github.com/10969ipan/frem-apps/releases/download/v1.0.0/frem-apps.apk">
          <img src="https://img.shields.io/badge/Download%20frem--apps.apk-v1.0.0%20Beta%20(92.7%20MB)-2563EB?style=for-the-badge&logo=android&logoColor=white&labelColor=111115" alt="Unduh frem-apps.apk" />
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

**Panduan Instalasi:**
1. Unduh **`frem-apps.apk`** dari tombol di atas lalu ketuk untuk memasang.
2. Apabila diminta, aktifkan izin **Instal dari sumber tidak dikenal** pada browser atau file manager.
3. Jika muncul peringatan **Google Play Protect**, pilih **Detail lainnya → Tetap instal**.

> [!WARNING]
> **Unduhan resmi saja:** Saat ini Frem hanya didistribusikan melalui halaman [GitHub Releases](https://github.com/10969ipan/frem-apps/releases) resmi ini. Berkas dari sumber pihak ketiga tidak diverifikasi maupun didukung.

---

## 🌍 Dukungan Bahasa

Antarmuka Frem tersedia dalam **5 bahasa** yang dapat diganti langsung dari **Pengaturan → Tampilan & Bahasa**:

`🇮🇩 Indonesia` • `🇺🇸 English` • `🇯🇵 日本語` • `🇨🇳 中文` • `🇰🇷 한국어`

---

## 🛠️ Pengembangan

### Spesifikasi Teknis

| Komponen | Teknologi / Paket |
| :--- | :--- |
| **Framework UI** | Flutter 3.x (Dart `^3.11.5`) · `material_symbols_icons` |
| **State & Routing** | `flutter_riverpod ^2.6.1` · `go_router ^14.8.1` |
| **GPU & Pemrosesan Citra** | GLSL `FragmentProgram` (`frem_editor.frag`) · `image ^4.3.0` · Native C++17 (`ffi ^2.1.3`) |
| **Segmentasi On-Device** | `google_mlkit_subject_segmentation` · `google_mlkit_selfie_segmentation` · `google_mlkit_face_detection` |
| **Galeri & Berkas** | `photo_manager ^3.6.4` · `image_picker ^1.1.2` · `file_picker ^11.0.3` · `gal ^2.3.0` |
| **Metadata & Penyimpanan** | `exif ^3.3.0` · `shared_preferences ^2.3.3` · `path_provider ^2.1.5` · `share_plus ^10.1.4` |
| **Minimum OS** | Android `minSdk 24` (Android 7.0+) · iOS |

### Menjalankan & Build Proyek

```bash
# Unduh dependensi & generate file lokalisasi
flutter pub get
flutter gen-l10n

# Analisis statis & unit/widget test
dart analyze lib test
flutter test

# Jalankan di perangkat / emulator
flutter run

# Build APK rilis (universal)
flutter build apk --release

# Build APK per arsitektur (ukuran lebih ringan)
flutter build apk --release --split-per-abi

# Build Android App Bundle (.aab) untuk Google Play Store
flutter build appbundle --release
```

---

## ❓ Dukungan & Laporan Bug

Menemukan bug atau ingin mengusulkan fitur baru? Silakan buka laporan melalui halaman Issues repository ini:

[![GitHub Issues](https://img.shields.io/badge/Laporkan%20Bug%20%2F%20Saran-GitHub%20Issues-2563EB?style=for-the-badge&logo=github&logoColor=white&labelColor=111115)](https://github.com/10969ipan/frem-apps/issues/new/choose)

---

## 🔒 Privasi & Keamanan

- Seluruh proses penyuntingan, analisis histogram, segmentasi subjek, serta ekspor foto berlangsung **100% di dalam perangkat pengguna**.
- Tidak ada pengunggahan foto maupun pengumpulan data pribadi ke server eksternal.
- Izin galeri (`READ_MEDIA_IMAGES`) hanya digunakan untuk membaca foto yang dipilih pengguna dan menyimpan hasil ekspor ke album tujuan.
- Berkas asli/RAW pada galeri perangkat tidak pernah diubah maupun dihapus.

---

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/frem_logo_dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/frem_logo_light.png" />
    <img src="docs/assets/frem_logo_light.png" width="110" alt="Frem" />
  </picture>
  <p><sub>Jika proyek ini bermanfaat, pertimbangkan untuk memberikan ⭐ pada repository ini.</sub></p>
</div>
