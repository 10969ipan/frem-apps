# Arsitektur Aplikasi Mobile **Frem**

> **Frem** — *Precision edits, effortless flow.*  
> Studio edit foto mobile bergaya minimalis monokrom untuk **Android & iOS**, dirancang agar tetap ringan, responsif (60 fps), dan hemat RAM di **HP entry-level (RAM 2–4 GB)**.

---

## 1. Ringkasan Tech Stack

| Layer | Teknologi | Peran & Alasan Pemilihan |
|---|---|---|
| **UI & App Shell** | **Flutter (Dart)** + **Impeller** | 1 codebase untuk Android & iOS, presisi tinggi untuk design system monokrom Frem (`1px` outline, slider `<100ms`), `CustomPainter` untuk Kurva RGB & Live Histogram. |
| **State Management** | **Riverpod** | Modular, ringan, mudah mengelola `EditSession`, stack Undo/Redo non-destruktif, layer masking, dan antrean batch edit. |
| **Navigasi** | **GoRouter** | Routing deklaratif untuk alur Splash → Pilih Bahasa → Main Shell (Home/Edit/Galeri/Pengaturan) → Editor → Ekspor. |
| **Lokalisasi (i18n)** | **`flutter_localizations` + ARB** | Mendukung 5 bahasa desain: `id`, `en`, `ja`, `zh`, `ko` tanpa membundel font CJK berat (memakai system fallback). |
| **Penyimpanan Lokal** | **SQLite (`drift`)** + **Disk LRU Cache** | Menyimpan proyek non-destruktif (JSON), preset kustom, indeks galeri (`RAW`, `Diedit`, `Tanpa Latar`), serta cache pratinjau dengan batas ukuran ketat. |
| **Core Photo Engine** | **C++17** via **`dart:ffi`** | Pemrosesan gambar lintas-platform tanpa overhead GC Dart: decode/encode cepat, kalkulasi histogram NEON SIMD, *tiled export*. |
| **GPU Render Backend** | **GLSL → SPIRV-Cross → OpenGL ES 3.0 (Android) & Metal (iOS)** | Tulis shader 1 kali; hasil warna & preset 100% identik di Android & iOS. OpenGL ES 3.0 dipilih di Android demi stabilitas di GPU HP entry-level. |
| **Zero-Copy Display** | **`FlutterTexture`** (`SurfaceTexture` / `CVPixelBuffer`) | Menampilkan hasil render GPU langsung ke widget Flutter tanpa menyalin byte gambar ke Dart. |
| **RAW & Codec** | **LibRaw**, `libjpeg-turbo`, `libwebp`, `libpng`, `TinyDNG`, `Exiv2` | Decode DNG RAW (mode `half_size` untuk preview cepat), baca/tulis metadata EXIF & info lensa, ekspor multi-format + Display P3 ICC. |
| **On-Device AI** | **LiteRT (Android)** & **Core ML / Apple Vision (iOS)** | Model kuantisasi INT8 (*on-demand download*) untuk **Deteksi Langit** & **Hapus Latar**, dipadukan *Guided Filter* di C++/GPU untuk `Perhalus Tepi`. |

---

## 2. Struktur Direktori Proyek

```text
Frem/
├── android/                         # Konfigurasi & bridge native Android (OpenGL ES 3.0, LiteRT, MediaStore)
├── ios/                             # Konfigurasi & bridge native iOS (Metal, Core ML / Vision, PhotoKit)
├── assets/
│   ├── fonts/                       # Wix Madefor Display, Instrument Sans, Red Hat Mono (Latin/angka saja)
│   ├── icons/                       # Ikon & aset brand Frem
│   ├── luts/                        # 3D LUT preset bawaan (.cube ukuran ringkas: Filmic, Noir, Nordic, Cobalt)
│   └── profiles/                    # Profil ICC warna (Display P3, sRGB)
├── docs/
│   └── ARCHITECTURE.md              # Dokumen arsitektur & panduan engineering ini
├── Frem Desain Draft/               # Referensi desain UI & design system asli
├── lib/
│   ├── main.dart                    # Entry point aplikasi
│   ├── app/                         # Root MaterialApp, router, theme provider, locale provider
│   │   ├── app.dart
│   │   ├── router/
│   │   │   └── app_router.dart
│   │   └── theme/
│   │       ├── frem_colors.dart     # Palet warna Light & Dark dari frem_design_system.md
│   │       ├── frem_typography.dart # Tipografi Wix Madefor Display / Instrument Sans / Red Hat Mono
│   │       ├── frem_tokens.dart     # Spacing, radius, durasi motion
│   │       └── frem_theme.dart      # ThemeData Light & Dark lengkap
│   ├── core/                        # Modul lintas-fitur yang reusable
│   │   ├── cache/                   # Disk LRU cache manager (Cache Pratinjau & Bersihkan)
│   │   ├── database/                # Skema SQLite (proyek edit, preset kustom, indeks foto)
│   │   ├── engine/                  # Bridge Dart <-> Native C++ (FFI bindings, GPU texture handle)
│   │   ├── l10n/                    # File ARB 5 bahasa (app_id.arb, app_en.arb, app_ja.arb, app_zh.arb, app_ko.arb)
│   │   ├── models/                  # Model domain non-destruktif (EditConfig, ToneCurve, HslChannel, MaskLayer, ExportOptions)
│   │   ├── services/                # Akses galeri, share, izin storage, unduh model AI on-demand
│   │   └── widgets/                 # Komponen UI standar Frem (FremSlider, FremChip, FremTopBar, FremBottomNav)
│   └── features/                    # Feature-first modules (sesuai setiap alur layar di desain)
│       ├── onboarding/              # Splash Screen & Pilih Bahasa
│       ├── home/                    # Beranda (Hasil Edit Terakhir & Foto Terbaru di Galeri)
│       ├── gallery/                 # Galeri Tersimpan & Mode Batch Edit (Tempel Semua, Hapus Latar, Ekspor)
│       ├── editor/                  # Studio Editor Utama (Canvas GPU, Live Histogram, Before/After, Undo/Redo)
│       │   ├── light_curve/         # Tab Cahaya (Eksposur, Kontras, Highlight, Bayangan, Kurva RGB, Auto)
│       │   ├── color_hsl/           # Tab Warna (Color Grading & HSL, Temperatur, Saturasi/Vibrance)
│       │   ├── masking/             # Tab Masking Selektif (Langit AI, Gradien Linear, Kuas)
│       │   ├── background_removal/  # Hapus Latar Otomatis AI (Transparan/Hitam/Putih/Blur, Perhalus Tepi, Pulihkan Area)
│       │   ├── lens_raw/            # Tab Lensa & Geometri (Rotasi Horizon, Auto Center, Distorsi, Aberasi Kromatik)
│       │   └── presets/             # Tab Preset (Semua/Film/Mono/Kustom, +Simpan, Intensitas Filter)
│       ├── export/                  # Ekspor Foto, Proses Ekspor (progress + batalkan), Ekspor Selesai
│       └── settings/                # Pengaturan (Ekspor & Warna, AI & Otomatisasi, Tema, Bahasa, Cache)
├── native/                          # Native C++17 Core Engine & GPU Shaders (shared Android + iOS)
│   ├── CMakeLists.txt               # Build configuration lintas-platform (Android NDK & iOS XCFramework)
│   ├── include/
│   │   └── frem_engine.h            # Kontrak C ABI untuk dart:ffi
│   ├── src/
│   │   ├── engine/                  # Lifecycle sesi edit, state parameter, pipeline orchestrator
│   │   ├── raw/                     # LibRaw DNG decoder, half-size preview, EXIF reader/writer
│   │   ├── gpu/                     # Abstraksi GPU (OpenGL ES 3.0 backend & Metal backend)
│   │   ├── optics/                  # Koreksi distorsi lensa, aberasi kromatik, auto-level horizon
│   │   ├── histogram/               # Kalkulasi Live RGB Histogram & Auto-Light (NEON SIMD)
│   │   ├── masking/                 # Komposit layer mask, kuas stroke, Guided Filter / Alpha Matting
│   │   ├── ai/                      # Wrapper LiteRT / Core ML untuk Sky & Subject segmentation
│   │   └── export/                  # Tiled renderer & encoder (PNG, JPEG, WebP, DNG, ICC Display P3)
│   └── shaders/
│       └── glsl/                    # Single-source GLSL fragment shaders (dikompilasi ke GLES3 & MSL via SPIRV-Cross)
└── test/
    ├── core/                        # Unit test model EditConfig, Undo/Redo, Curve math
    └── features/                    # Widget test layar utama & kontrol editor
```

---

## 3. Alur Pemrosesan Gambar (Entry-Level Safe Pipeline)

### A. Live Preview (Target 60 fps, RAM < 120 MB)
1. Foto dibuka → untuk DNG RAW baca *embedded JPEG* dulu (thumbnail instan), lalu decode proxy `half_size` maksimal sisi panjang **`1280px`** (atau `1600px` di HP RAM ≥ 6 GB).
2. Proxy diunggah 1 kali ke tekstur GPU (`RGBA16F`, fallback otomatis ke `RGBA8` di GPU entry-level lama).
3. Saat user menggeser slider, Flutter hanya mengirim struct parameter ringan via `dart:ffi` → GPU menjalankan shader pass → `FlutterTexture` langsung menampilkan frame baru tanpa salin memori.
4. Tekstur output kecil (`160×160 px`) dibaca untuk menghitung **Live RGB Histogram** di C++ (`< 1 ms`).

### B. Full-Resolution Export & Batch (Anti-OOM, RAM Peak < 250 MB)
1. Berjalan di **antrean serial (1 foto per waktu)** pada background thread dan mendukung pembatalan (`Batalkan`).
2. Foto resolusi penuh (mis. `4000 × 5333 px`) diproses menggunakan **Tiled Rendering** (petak `1024 × 1024 px` dengan *overlap* untuk blur/distorsi) sehingga tidak pernah mengalokasikan beberapa buffer 48 MP sekaligus di RAM.
3. Profil ICC **Display P3** (atau sRGB) dan metadata **EXIF** disematkan saat proses encode ke `PNG Transparan`, `JPEG`, `WebP`, atau `DNG RAW`.

### C. Strategi Ukuran APK / IPA Tetap Ringan
- **Font:** Hanya bundel font Latin/angka (`Wix Madefor Display`, `Instrument Sans`, `Red Hat Mono`); karakter `日本語`, `简体中文`, `한국어` memakai *system font fallback* OS (hemat 20–40 MB).
- **Model AI:** Tidak dibundel di install awal; diunduh *on-demand* saat user pertama kali mengaktifkan *Deteksi Langit* atau *Hapus Latar Otomatis* (~4–6 MB per model INT8).
- **Profil Lensa:** Prioritaskan `OpcodeList` bawaan file DNG; profil Lensfun tambahan diunduh sesuai kebutuhan.

---

## 4. Pemetaan Layar Desain → Modul Kode

| Folder Desain (`Frem Desain Draft/`) | Modul di `lib/features/` |
|---|---|
| `splash_frem` | `onboarding/presentation/splash_screen.dart` |
| `pilih_bahasa_frem` | `onboarding/presentation/language_selection_screen.dart` |
| `home_frem`, `home_mode_terang` | `home/presentation/home_screen.dart` |
| `edit_frem` | `editor/presentation/edit_hub_screen.dart` |
| `galeri_frem` | `gallery/presentation/gallery_screen.dart` |
| `galeri_batch_edit`, `galeri_batch_edit_mode_terang` | `gallery/presentation/batch_edit_screen.dart` |
| `workspace_editor_utama`, `workspace_editor_mode_terang` | `editor/presentation/editor_workspace_screen.dart` |
| `editor_cahaya_kurva` | `editor/light_curve/presentation/light_curve_panel.dart` |
| `editor_warna_hsl` | `editor/color_hsl/presentation/color_hsl_panel.dart` |
| `editor_masking_selektif` | `editor/masking/presentation/masking_panel.dart` |
| `editor_hapus_latar` | `editor/background_removal/presentation/background_removal_panel.dart` |
| `editor_lensa_raw` | `editor/lens_raw/presentation/lens_raw_panel.dart` |
| `ekspor_foto` | `export/presentation/export_options_screen.dart` |
| `proses_ekspor_frem` | `export/presentation/export_progress_screen.dart` |
| `ekspor_selesai_frem` | `export/presentation/export_done_screen.dart` |
| `pengaturan_frem`, `pengaturan_mode_terang` | `settings/presentation/settings_screen.dart` |

---

## 5. Roadmap Implementasi Bertahap

1. **Fase 1 — Core Studio MVP:** Design System (Dark/Light), 5 bahasa, navigasi semua layar, galeri lokal, GPU shader dasar (Cahaya, Kurva RGB, Warna/HSL, Preset 3D LUT, Live Histogram), ekspor JPEG/PNG/WebP + EXIF.
2. **Fase 2 — RAW, Optics & Batch:** Integrasi LibRaw (DNG), Koreksi Lensa & Aberasi Kromatik, Auto Horizon, profil warna Display P3, Batch Copy-Paste & Batch Export.
3. **Fase 3 — Selective Masking & On-Device AI:** Multi-layer masking (Gradien Linear & Kuas), AI Deteksi Langit, AI Hapus Latar Otomatis (`Perhalus Tepi` & `Pulihkan Area`), serta Batch Hapus Latar.
