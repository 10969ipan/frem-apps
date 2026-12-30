<div align="center">

<img src="assets/icons/frem_app_icon_512.png" alt="Frem Logo" width="112" height="112" />

# Frem

**Aplikasi mobile editing foto minimalis-monokrom untuk Android & iOS**  
Dirancang dengan arsitektur **Flutter + GPU GLSL Shader + Native C++17** agar ringan, responsif 60 fps, hemat RAM pada perangkat entry-level (2–4 GB), dan bekerja 100% lokal di perangkat tanpa server eksternal.

<br />

[![Release v1.0.0](https://img.shields.io/badge/Release-v1.0.0-111111?style=for-the-badge&logo=github)](https://github.com/10969ipan/frem-apps/releases/tag/v1.0.0)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS-2563EB?style=for-the-badge)](#spesifikasi-teknis)
[![Flutter](https://img.shields.io/badge/Flutter-3.x%20%7C%20Dart-02569B?style=for-the-badge&logo=flutter&logoColor=white)](#arsitektur-sistem)
[![Processing](https://img.shields.io/badge/Processing-100%25%20On--Device-16A34A?style=for-the-badge)](#privasi--keamanan)

</div>

---

## Unduh APK (Android)

Versi pengujian terbaru tersedia langsung melalui GitHub Releases:

| Keterangan | Tautan |
| :--- | :--- |
| **Unduh Langsung (Universal APK)** | [frem-apps.apk — v1.0.0 (92,7 MB)](https://github.com/10969ipan/frem-apps/releases/download/v1.0.0/frem-apps.apk) |
| **Halaman Rilis & Catatan Versi** | [GitHub Releases v1.0.0](https://github.com/10969ipan/frem-apps/releases/tag/v1.0.0) |

**Panduan Instalasi:**
1. Unduh berkas `frem-apps.apk` lalu ketuk untuk memulai instalasi.
2. Apabila sistem meminta izin, aktifkan **Instal dari sumber tidak dikenal** pada browser atau file manager.
3. Jika muncul peringatan **Google Play Protect**, pilih **Detail lainnya → Tetap instal**.

---

## Gambaran Umum

**Frem** adalah studio penyuntingan foto non-destruktif yang memisahkan berkas asli (RAW/Galeri perangkat) dari data suntingan. Seluruh penyesuaian disimpan dalam bentuk parameter ringan (`EditConfig`) sehingga riwayat *Undo/Redo*, perbandingan *Before/After*, *Snapshot* versi, serta salin-tempel preset lintas foto dapat dijalankan tanpa menggandakan berkas berukuran besar di memori.

---

## Fitur Utama

### Studio Editor Non-Destruktif
- **Kanvas 60:40 presisi:** Proporsi pratinjau luas dengan panel slider satu kolom penuh, *Pinch-to-Zoom* (`1×–5×`), geser kiri/kanan antar foto langsung di dalam editor, serta *Live RGB Histogram*.
- **Perbandingan Split *Before/After*:** Tirai pembanding interaktif yang digerakkan langsung oleh `ValueNotifier` dan *GPU repaint* tanpa *rebuild* ulang widget.
- **Riwayat & Snapshot:** *Undo/Redo* multi-langkah dan penyimpanan beberapa versi (*Snapshot*) untuk satu foto tanpa duplikasi file.

### Penyesuaian Warna, Cahaya & Efek
- **Cahaya & Kurva:** *Exposure (EV)*, *Contrast*, *Highlights*, *Shadows*, *Auto Light*, serta *Master & RGB Tone Curve*.
- **Warna & Color Grading:** *Temperature*, *Tint*, *Saturation*, *Vibrance*, **HSL 8-kanal**, dan **3-Way Color Grading** (*Shadows*, *Midtones*, *Highlights*, dan *Balance*).
- **Efek & Detail:** *Texture*, *Clarity*, *Dehaze*, *Vignette*, *Film Grain*, *Glow / Sinar*, *Sharpen*, *Noise Reduction*, dan *Color Noise Reduction*.
- **Poles Wajah (Retouch):** Penghalusan kulit berbasis YCbCr *edge-preserving bilateral filter*, pencerah wajah, rona hangat, dan pelembut bayangan.

### Lensa, Bokeh, Crop & Geometri
- **Optika & Perspektif:** Rotasi horizon menjaga rasio aspek asli (tanpa distorsi/bidang miring), perspektif vertikal/horizontal, koreksi distorsi lensa, koreksi aberasi kromatik, dan vignette lensa.
- **Lens Blur / Bokeh:** Efek kedalaman bidang (`f/1.4–f/16`) berbasis segmentasi subjek dengan opsi balik fokus dan penguatan kilau bokeh.
- **Crop & Transformasi:** Crop bebas manual, putar 90°, balik horizontal/vertikal, serta **13 template rasio** (Bebas, Asli, IG Feed `4:5`, Square `1:1`, Story/TikTok `9:16`, YouTube `16:9`, FB Cover, X Banner, LinkedIn, Pasfoto `3:4`, Cetak 4R `2:3`, `4:3`, dan `3:2`).

### Masking Selektif & Hapus Latar Belakang HD
- **Masking Berlapis:** Mask *Sky*, *Linear Gradient*, dan *Radial Gradient* dengan kontrol pencahayaan dan kontras lokal.
- **Hapus Latar Belakang Bersih (*Anti-Halo*):**
  - Mendukung mode **Transparan**, **Ganti Warna** (putih, hitam, abu, biru/merah pasfoto, krem, sage, pastel, hingga pemilih warna HSV kustom), dan **Blur**.
  - Memakai **Google ML Kit Subject/Selfie Segmentation** (via Play Services, tanpa membebani ukuran APK) yang dipadukan **Color-Guided Filter beresolusi tinggi sesuai rasio asli** (`maxEdge 640px`), pemangkasan halo warna latar, dan *pre-grade despill* agar tepi rambut dan kerah tetap tajam dan *seamless*.
  - Dilengkapi kontrol *Perhalus Tepi*, *Kelembutan Tepi*, dan kuas interaktif *Pulihkan / Hapus Area*.

### Preset, Galeri, Kolase & Ekspor
- **18 Preset Bawaan + Kustom:** Terorganisir berdasarkan kategori (*Film*, *Potret*, *Sinema*, *Mono*, *Kustom*), menampilkan riwayat penggunaan terakhir, detail perubahan parameter, serta dukungan **Impor/Ekspor `.json` dan `.xmp` (kompatibel Adobe Lightroom)**.
- **Galeri & Operasi Massal:** Pemisahan jelas antara **Perangkat** (berkas asli/RAW) dan **Edit** (salinan studio), navigasi album, filter tipe file & waktu (*Hari / Minggu / Bulan*), opsi tampilan *Square Grid*, *Justified Grid*, dan *List*, serta menu *Hold-to-Select* mengambang untuk salin-tempel preset, bagikan, simpan, kolase, dan hapus aman.
- **Kolase 2–4 Foto:** Penggabungan beberapa foto dengan pemilih album terpadu dan simpan langsung ke galeri.
- **Ekspor & Watermark:** Berjalan di *background Isolate* dengan progres *real-time* (0–100%), format **PNG Transparan**, **JPEG**, **WebP**, dan **DNG/XMP**, pilihan resolusi (*Original / 4K / 2K / Web*), profil warna **Display P3 / sRGB**, metadata **EXIF**, serta watermark **teks atau gambar/logo kustom** (PNG/JPG/WebP/HEIC) dengan posisi X/Y, ukuran, dan opasitas bebas.
- **Personalisasi:** 5 bahasa (`ID`, `EN`, `JA`, `ZH`, `KO`), mode tampilan **Gelap / Terang / Sistem**, pengaturan tersegmentasi yang bersih, dan **Mode Hemat RAM (720p)** untuk HP berspesifikasi rendah.

---

## Arsitektur Sistem

Frem menerapkan arsitektur **Feature-First Layered Architecture** dengan pemisahan tegas antara antarmuka pengguna, manajemen state non-destruktif, mesin render GPU waktu nyata, mesin segmentasi *on-device*, dan pipeline ekspor berbasis *Isolate*.

```mermaid
flowchart TB
    subgraph UI["Lapisan Presentasi (Flutter + Material Symbols)"]
        Router["GoRouter Navigation Shell"]
        Screens["Home · Edit Hub · Gallery · Settings"]
        EditorUI["Editor Workspace (60:40 + Split Compare + Histogram)"]
        Tools["Collage · Preset Manager · Export Flow"]
    end

    subgraph State["Lapisan State & Domain (Riverpod)"]
        Prefs["AppPreferencesController<br/>(Theme · Locale · Watermark · Grid · RAM Mode)"]
        Lib["PhotoLibraryController<br/>(Edits · Snapshots · Presets · Clipboard)"]
        Hist["EditHistoryController<br/>(Non-destructive Undo / Redo)"]
        Models["EditConfig · PhotoAsset · ExportOptions"]
    end

    subgraph Engine["Mesin Pemrosesan On-Device"]
        Proxy["PhotoProxyLoader (LRU Bounded)<br/>1080p GPU · 96px Hist · 640px Mask"]
        Shader["GPU Fragment Shader<br/>assets/shaders/frem_editor.frag (GLSL)"]
        Seg["Subject Segmentation Pipeline<br/>ML Kit Subject/Selfie + O(N) Color-Guided Filter"]
        Cache["FremSubjectMatteCache &<br/>FremEditedThumbCache (LRU)"]
        Native["Native C++17 Engine (dart:ffi)<br/>DNG Parser · NEON Histogram · Lens Optics"]
    end

    subgraph Export["Pipeline Ekspor & Penyimpanan"]
        Iso["FremExportPipeline (Isolate.spawn)<br/>Streaming Progress · Pre-Grade Despill · Watermark"]
        Codec["IccExifWriter & LightroomXmpCodec<br/>Display P3 / sRGB ICC · EXIF · XMP"]
        Storage["SharedPreferences · LRU Disk Cache<br/>MediaStore / PhotoKit (gal & photo_manager)"]
    end

    Router --> Screens
    Router --> EditorUI
    Router --> Tools

    Screens --> Lib
    Screens --> Prefs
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
    Native -.->|"Optika / DNG / Histogram SIMD"| Engine

    Iso --> Codec
    Codec --> Storage
    Prefs --> Storage
    Lib --> Storage
```

### Prinsip Desain Utama
- **Tanpa Salinan Memori Berlebih:** Pratinjau GPU dibatasi (`1080px` atau `720px` pada mode hemat RAM), histogram dihitung dari proxy `96×96 px`, dan cache LRU dibatasi ketat agar aman pada RAM 2–4 GB.
- **Kesetiaan Preview = Ekspor (*WYSIWYG*):** `frem_editor.frag` (GPU) dan `FremExportPipeline` (CPU Isolate) menerapkan urutan matematika pemrosesan yang sama persis — termasuk *pre-grade despill* dan pemanfaatan `FremSubjectMatteCache` agar potongan latar belakang saat ekspor identik dengan pratinjau.
- **100% Lokal & Privat:** Tidak ada backend cloud wajib, tidak ada pengunggahan foto pengguna ke server pihak ketiga.

---

## Struktur Direktori

```text
frem-apps/
├── assets/
│   ├── fonts/                       # Tipografi brand (Wix Madefor Display, Instrument Sans, Red Hat Mono)
│   ├── icons/                       # Logo & ikon aplikasi Android/Play Store
│   ├── luts/                        # Referensi profil LUT
│   ├── profiles/                    # Profil warna ICC (Display P3 / sRGB)
│   ├── samples/                     # Sampel visual kartu Before/After di Beranda
│   └── shaders/
│       └── frem_editor.frag         # GLSL Fragment Shader real-time utama
├── docs/
│   └── ARCHITECTURE.md              # Dokumentasi arsitektur & alur teknis mendalam
├── lib/
│   ├── main.dart                    # Entry point & inisialisasi aplikasi
│   ├── app/
│   │   ├── app.dart                 # Root MaterialApp, tema Dinamis & locale
│   │   ├── router/                  # Konfigurasi deklaratif GoRouter
│   │   └── theme/                   # ColorScheme, tipografi, token spasi & radius
│   ├── core/
│   │   ├── cache/                   # Disk LRU preview cache manager
│   │   ├── database/                # Struktur data lokal
│   │   ├── engine/                  # GPU shader renderer, Export Isolate, Guided Filter,
│   │   │                            # DNG/EXIF reader, ICC writer, XMP codec, FFI bridge
│   │   ├── l10n/                    # File ARB & ekstensi lokalisasi 5 bahasa
│   │   ├── models/                  # EditConfig, PhotoAsset, ExportOptions, PresetChangeSummary
│   │   ├── services/                # Preferensi, galeri perangkat, cache thumbnail, IO preset, share
│   │   └── widgets/                 # Komponen UI bersama (FremLogo, Slider, Floating Dock, Banner)
│   └── features/
│       ├── onboarding/              # Splash & pemilihan bahasa awal
│       ├── home/                    # Beranda (1 hasil edit terakhir & 6 kartu Fitur Studio)
│       ├── gallery/                 # Galeri Perangkat & Edit, filter, album, aksi massal
│       ├── editor/                  # Workspace editor + panel modular:
│       │   ├── background_removal/  # Hapus latar, ganti warna kustom & kuas pulihkan
│       │   ├── color_hsl/           # Temperatur, HSL 8-kanal & 3-Way Color Grading
│       │   ├── crop/                # Crop manual & 13 template rasio
│       │   ├── detail/              # Sharpen, Noise & Color Noise Reduction
│       │   ├── effects/             # Texture, Clarity, Dehaze, Vignette, Grain & Glow
│       │   ├── lens_blur/           # Lens Blur / Bokeh berbasis mask subjek
│       │   ├── lens_raw/            # Horizon, Perspektif, Distorsi & Aberasi Kromatik
│       │   ├── light_curve/         # Cahaya dasar, Kurva RGB & Auto Light
│       │   ├── masking/             # Mask selektif (Sky, Linear, Radial)
│       │   ├── presets/             # Preset bawaan/kustom & simpan preset
│       │   └── retouch/             # Poles wajah bilateral
│       ├── export/                  # Opsi ekspor, progres real-time & hasil ekspor
│       ├── settings/                # Pengaturan tersegmentasi & watermark fleksibel
│       └── tools/                   # Kolase & Kelola Preset
├── native/                          # Kode native C++17 (CMake, DNG, SIMD Histogram, Lens Optics)
│   ├── CMakeLists.txt
│   ├── include/frem_engine.h
│   ├── shaders/glsl/
│   └── src/
└── test/                            # Unit test & widget test
```

---

## Spesifikasi Teknis

| Komponen | Teknologi / Paket |
| :--- | :--- |
| **Framework UI** | Flutter 3.x (Dart `^3.11.5`) · `material_symbols_icons` |
| **State & Routing** | `flutter_riverpod ^2.6.1` · `go_router ^14.8.1` |
| **GPU & Pemrosesan Citra** | GLSL `FragmentProgram` (`frem_editor.frag`) · `image ^4.3.0` · Native C++17 (`ffi ^2.1.3`) |
| **Segmentasi On-Device** | `google_mlkit_subject_segmentation` · `google_mlkit_selfie_segmentation` · `google_mlkit_face_detection` |
| **Galeri & Berkas** | `photo_manager ^3.6.4` · `image_picker ^1.1.2` · `file_picker ^11.0.3` · `gal ^2.3.0` |
| **Metadata & Penyimpanan** | `exif ^3.3.0` · `shared_preferences ^2.3.3` · `path_provider ^2.1.5` · `share_plus ^10.1.4` |
| **Lokalisasi** | `flutter_localizations` + `intl` (5 bahasa: `id`, `en`, `ja`, `zh`, `ko`) |
| **Minimum OS** | Android `minSdk 24` (Android 7.0+) · iOS |

---

## Panduan Pengembangan

### Prasyarat
- Flutter SDK `3.41+` / Dart `3.11+`
- Android SDK & NDK `28.2.13676358` (untuk kompilasi native C++17 Android)
- Xcode & CocoaPods (untuk build iOS di macOS)

### Perintah Utama

```bash
# Unduh dependensi & generate lokalisasi
flutter pub get
flutter gen-l10n

# Analisis statis & pengujian
dart analyze lib test
flutter test

# Jalankan di perangkat / emulator
flutter run

# Build APK rilis (universal)
flutter build apk --release

# Build APK per arsitektur (ukuran lebih kecil)
flutter build apk --release --split-per-abi

# Build Android App Bundle untuk Google Play Store
flutter build appbundle --release
```

---

## Privasi & Keamanan

Seluruh proses penyuntingan, analisis histogram, segmentasi subjek, serta ekspor foto berlangsung **100% di dalam perangkat pengguna**. Izin galeri (`READ_MEDIA_IMAGES`) hanya digunakan untuk membaca foto yang dipilih dan menyimpan hasil ekspor ke album tujuan. Berkas asli/RAW pada galeri perangkat tidak pernah diubah maupun dihapus.

---

Dokumentasi teknis arsitektur lebih rinci tersedia di [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
