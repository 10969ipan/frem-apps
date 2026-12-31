<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/frem_logo_dark.png" />
  <source media="(prefers-color-scheme: light)" srcset="assets/frem_logo_light.png" />
  <img src="assets/frem_logo_light.png" width="220" alt="Frem" />
</picture>

# Dokumentasi Arsitektur

</div>

---

## 1. Gambaran Arsitektur & Prinsip Rekayasa

Frem dibangun menggunakan **Feature-First Layered Architecture** dengan model data **non-destruktif**. Setiap perubahan yang dilakukan pengguna hanya memodifikasi parameter pada objek `EditConfig` (bukan piksel berkas sumber), sehingga seluruh riwayat *Undo/Redo*, *Snapshot* versi, serta salin-tempel preset lintas foto berjalan instan dengan konsumsi memori minimal.

**Prinsip utama:**
1. **Hemat Memori (*Entry-Level Safe*):** Seluruh proxy pratinjau, matte segmentasi, dan cache thumbnail menggunakan batas resolusi serta mekanisme eviksi **LRU**.
2. **Paritas Visual (*WYSIWYG*):** Pipeline pratinjau GPU (`assets/shaders/frem_editor.frag`) dan pipeline ekspor penuh berbasis *Isolate* (`FremExportPipeline`) menggunakan urutan matematika pemrosesan yang sama persis.
3. **100% *On-Device*:** Tidak ada ketergantungan server cloud eksternal untuk penyuntingan, segmentasi subjek, maupun ekspor.
4. **Isolasi Pemrosesan Berat:** Operasi I/O berkas, dekode resolusi penuh, segmentasi HD, dan pengkodean PNG/JPEG dijalankan di *background Isolate* agar UI tetap 60 fps.

---

## 2. Diagram Arsitektur Lapisan

```mermaid
flowchart TB
    subgraph L1["1. Presentation Layer (lib/features & lib/core/widgets)"]
        Onb["Onboarding<br/>Splash · Pilih Bahasa"]
        Main["Main Shell (StatefulShellRoute)<br/>Home · Edit Hub · Gallery · Settings"]
        Ed["Editor Workspace (60:40)<br/>GPU Viewport · Split Compare · Histogram"]
        Panel["11 Panel Kontrol Modular<br/>Light · Color · Effects · Detail · Bokeh · Crop<br/>Retouch · Masking · BG Removal · Lens · Presets"]
        Tools["Tools & Export<br/>Collage · Preset Manager · Export Flow"]
    end

    subgraph L2["2. State & Domain Layer (Riverpod)"]
        Prefs["appPreferencesProvider<br/>Theme · Locale · Watermark · Grid · RAM Mode"]
        Lib["photoLibraryProvider<br/>Studio Copies · Snapshots · Presets · Clipboard"]
        Gal["deviceGalleryProvider<br/>Albums · Filters · Date Segmentation"]
        Hist["editHistoryProvider<br/>Undo / Redo Stack"]
        Domain["Domain Models<br/>EditConfig · PhotoAsset · ExportOptions · PresetChangeSummary"]
    end

    subgraph L3["3. Processing & Engine Layer (lib/core/engine)"]
        Proxy["PhotoProxyLoader<br/>540-1080 px · 96×96 Hist · 640px Matte Proxy"]
        Shader["FremGpuPhotoView & FremShaderCache<br/>GLSL FragmentProgram (frem_editor.frag)"]
        Seg["FremOnDeviceAiEngine + SubjectMaskEngine<br/>ML Kit Subject/Selfie → O(N) Color-Guided Filter"]
        Caches["Bounded LRU Caches<br/>FremSubjectMatteCache · FremEditedThumbCache"]
        HistAn["HistogramAnalyzer<br/>RGB Bins · Auto-Light · Auto-Horizon"]
        Raw["DngRawDecoder · FremExifReader<br/>IccExifWriter · LightroomXmpCodec"]
        FFI["Native C++17 Engine (dart:ffi)<br/>frem_engine.h · DNG · SIMD Histogram · Optics"]
    end

    subgraph L4["4. Export & Persistence Layer"]
        Iso["FremExportPipeline (Isolate.spawn)<br/>Streaming Progress · Pre-Grade Despill · Watermark"]
        OS["Platform Storage & Media<br/>SharedPreferences · Disk LRU Cache · gal · photo_manager"]
    end

    Main --> Lib
    Main --> Gal
    Main --> Prefs
    Ed --> Hist
    Ed --> Panel
    Ed --> Proxy
    Ed --> Shader
    Ed --> Seg
    Tools --> Iso

    Hist --> Domain
    Lib --> Domain
    Proxy --> HistAn
    Proxy --> Shader
    Seg --> Caches
    Caches --> Shader
    Caches --> Iso
    Raw --> Iso
    FFI -.->|"Native Acceleration Contract"| L3
    Iso --> Raw
    Raw --> OS
    Prefs --> OS
    Lib --> OS
```

---

## 3. Tech Stack & Peran Setiap Komponen

| Layer | Teknologi / Paket | Peran Teknis |
| :--- | :--- | :--- |
| **UI & Rendering** | Flutter 3.x (Dart `^3.11.5`) + `material_symbols_icons` | Satu basis kode Android & iOS; presisi tinggi untuk antarmuka monokrom, *CustomPainter* kurva RGB & histogram, serta ikon Google Material Symbols. |
| **State Management** | `flutter_riverpod ^2.6.1` | Pengelolaan modular `EditConfig`, tumpukan *Undo/Redo*, salinan edit studio, preset, *clipboard*, preferensi, dan antrean galeri. |
| **Navigasi** | `go_router ^14.8.1` | Routing deklaratif dengan `StatefulShellRoute.indexedStack` untuk mempertahankan state antar tab (`Home`, `Edit`, `Galeri`, `Pengaturan`). |
| **Lokalisasi (i18n)** | `flutter_localizations` + `intl` (ARB) | Mendukung 5 bahasa (`id`, `en`, `ja`, `zh`, `ko`) dengan fallback font sistem untuk karakter CJK agar ukuran APK tetap ringkas. |
| **GPU Shader Real-Time** | GLSL `FragmentProgram` (`assets/shaders/frem_editor.frag`) | Seluruh operasi warna, kurva, HSL 8-kanal, *3-Way Grading*, efek, detail, bokeh, perspektif, rotasi, dan komposit latar belakang dalam satu pass GPU. |
| **Segmentasi On-Device** | `google_mlkit_subject_segmentation`, `google_mlkit_selfie_segmentation`, `google_mlkit_face_detection` | Deteksi subjek manusia & objek tanpa membebani ukuran APK (model diunduh oleh Google Play Services bila dibutuhkan). |
| **Matting & Perhalusan Tepi** | `SubjectMaskEngine` (Pure Dart *O(N)* Color-Guided Filter) | Penghalusan matte sesuai rasio aspek asli hingga `640px` untuk menghilangkan tepian berpixel/kotak sekaligus menjaga ketajaman helai rambut. |
| **Ekspor & Pengkodean** | `Isolate.spawn` + `image ^4.3.0` + `exif ^3.3.0` | Render resolusi penuh asinkron dengan pembaruan progres *real-time* (0–100%), injeksi profil warna ICC (`Display P3` / `sRGB`), EXIF, dan XMP sidecar. |
| **Native C++17 Bridge** | `native/` + `CMakeLists.txt` + `dart:ffi` | Kontrak ABI lintas platform (`frem_engine.h`) untuk parser TIFF/DNG, kalkulasi histogram NEON SIMD, estimasi horizon, dan koreksi optika lensa. |
| **Galeri & Penyimpanan** | `photo_manager`, `gal`, `image_picker`, `file_picker`, `shared_preferences`, `path_provider`, `share_plus` | Akses album perangkat, filter media/tanggal, simpan hasil ekspor multi-foto, impor/ekspor preset `.json`/`.xmp`, dan berbagi sistem. |

---

## 4. Pipeline Pemrosesan Citra

### Integrasi Android

- Flutter membuka kamera melalui Kotlin Camera2. Pada perangkat yang mendukung RAW, `RawShot` mencocokkan waktu pengambilan citra sensor dan metadata sebelum `DngCreator` menyimpan DNG ke `Pictures/Frem`. JPEG diteruskan ke editor.
- `LiveHistogramOverlay` menampilkan estimasi dari sampel CPU selama pengeditan, lalu menghitung ulang 256 bin per kanal dari hasil shader setelah interaksi berhenti.
- `NativeColorExport` memproses warna RGB atau RGBA 8-bit melalui `frem_export_color_v1` dalam blok maksimal 524.288 piksel. Pipeline memakai jalur Dart jika fungsi native tidak tersedia atau format gambar tidak cocok.


### A. Live Preview (GPU Real-Time, Target 60 fps)

1. **`PhotoProxyLoader`:** Memuat berkas foto sekali saja menjadi 3 representasi ringan:
   - **GPU Preview Image:** Maks. sisi panjang `1080px` (`720px` saat *Mode Hemat RAM* aktif).
   - **Histogram Proxy:** `96×96` RGBA (~36 KB) untuk *Live RGB Histogram* dan *Auto Light*.
   - **Mask Proxy:** Rasio aspek asli dengan sisi panjang maks. `640px` untuk segmentasi tanpa distorsi.
2. **Rendering Satu Pass (`frem_editor.frag`):** Setiap perubahan slider hanya mengirim ulang *float uniforms* ringan ke shader GLSL tanpa menyalin ulang tekstur gambar.
3. **Split *Before/After* Bebas Glitch:** Garis pemisah digerakkan melalui `ValueNotifier<double>` yang dihubungkan ke `CustomPainter(repaint:)` sehingga drag 60/120 Hz tidak memicu `setState` layar penuh maupun me-reset `InteractiveViewer`.

### B. Pipeline Hapus Latar Belakang HD (Anti-Pixel & Anti-Halo)

```mermaid
flowchart LR
    Src["Foto Asli<br/>(EXIF baked)"] --> ML["ML Kit Subject Segmentation<br/>(Android, proxy <= 1024px)"]
    ML -->|Fallback iOS / non-objek| Selfie["ML Kit Selfie Segmentation"]
    Selfie -->|Fallback Desktop / Offline| Pure["Flood-Fill Color Cluster<br/>(Border-seeded BFS)"]
    ML --> Defringe["Conservative Halo Pruning<br/>(Hapus spill merah/biru/hijau)"]
    Selfie --> Defringe
    Pure --> Defringe
    Defringe --> GF["O(N) 3-Channel<br/>Color-Guided Filter<br/>(maxEdge 640px, rasio asli)"]
    GF --> Tighten["Haze Removal &<br/>Hermite Anti-Aliasing"]
    Tighten --> Cache["FremSubjectMatteCache<br/>(LRU maks. 2 matte)"]
    Cache --> PreDespill["Pre-Grade Inward Despill<br/>(Sebelum Exposure / HSL / Preset)"]
    PreDespill --> Out["Composite Akhir<br/>Transparan · Warna · Blur<br/>(Identik Preview = Ekspor)"]
```

**Alasan desain ini menghasilkan tepi yang bersih & *seamless*:**
- **Rasio aspek asli (`maxEdge 640px`):** Menghindari distorsi persegi `320×320` yang sebelumnya menimbulkan tepian bergerigi.
- **Exact *O(N)* 3-Channel Color-Guided Filter:** Menggunakan *box filter* terpisah dan inversi kovarians warna RGB `3×3` analitik sehingga batas alpha mengikuti tepi warna asli (rambut, telinga, kerah baju) tanpa mengaburkan batas (*blurry mush*).
- **Pre-Grade Despill:** Dekontaminasi warna tepi subjek dijalankan **sebelum** tahapan Exposure, Contrast, Curve, HSL, dan Preset sehingga piksel tepi menerima kurva warna yang sama persis dengan bagian dalam subjek.
- **Konsistensi Preview & Ekspor:** `FremExportPipeline` mengambil matte yang sama persis dari `FremSubjectMatteCache` dengan sampling *Hermite-bilinear* halus.

### C. Urutan Tahapan Shader & Ekspor (`WYSIWYG`)

1. Transformasi Geometri: *Crop*, *Rotate 90°*, *Flip H/V*, *Aspect-Preserving Horizon Rotation* (dengan *inscribed auto-zoom* tanpa sudut hitam), *Perspective V/H*, *Radial Distortion*, *Chromatic Aberration Fix*, dan *Lens Vignette*.
2. **Pre-Grade Subject Mask & Inward Foreground Despill** (saat mode Hapus Latar aktif).
3. *Poles Wajah* (YCbCr *edge-preserving bilateral skin smooth*, *brighten*, *soften shadows*, *warm glow*).
4. *Pro Detail & Micro-Contrast* (*Color Noise Reduction*, *Luminance Noise Reduction*, *Fine Texture*, *Unsharp Mask Sharpening*).
5. *Wide-Radius Clarity* & *Highlight Glow Bloom*.
6. *Exposure EV*, *White Balance Temperature/Tint*, *Shadows/Highlights*, *Contrast*, dan *Dehaze*.
7. *Master + RGB Tone Curves* (16-sample LUT).
8. *HSL 8-Kanal* & *Saturation / Vibrance*.
9. *3-Way Color Grading* (*Shadows*, *Midtones*, *Highlights*, *Balance*).
10. *Selective Masking Layers* (*Sky*, *Linear Gradient*, *Radial Gradient*).
11. *Preset Look* (18 preset bawaan + kustom) & *Intensitas*.
12. *Lens Blur / Bokeh* (berbasis mask subjek).
13. *Creative Vignette* & *Organic Film Grain*.
14. *Background Composite* (*Checkerboard / Alpha*, *Solid Custom Color*, atau *Bokeh Blur*).
15. *(Khusus Ekspor)* Komposit *Watermark* teks atau gambar/logo kustom (X/Y, ukuran, opasitas) → Pengkodean PNG/JPEG/WebP → Injeksi profil ICC (`Display P3` / `sRGB`), EXIF, dan XMP sidecar → Simpan ke galeri via `gal`.

---

## 5. Struktur Kode & Tanggung Jawab Modul

```text
Frem/
├── assets/
│   ├── fonts/                       # Wix Madefor Display, Instrument Sans, Red Hat Mono
│   ├── icons/                       # Logo & ikon aplikasi (frem_logo.png, frem_app_icon_512/1024.png)
│   ├── luts/                        # Referensi profil LUT
│   ├── profiles/                    # Profil warna ICC
│   ├── samples/                     # Foto sampel kartu Before/After di Beranda
│   └── shaders/frem_editor.frag     # GLSL Fragment Shader utama yang dipakai runtime Flutter
├── docs/
│   └── ARCHITECTURE.md              # Dokumen spesifikasi arsitektur ini
├── lib/
│   ├── main.dart                    # Entry point aplikasi
│   ├── app/
│   │   ├── app.dart                 # Root widget, ThemeMode (Gelap/Terang/Sistem) & Locale
│   │   ├── router/app_router.dart   # Definisi route GoRouter
│   │   └── theme/                   # frem_colors, frem_typography, frem_tokens, frem_theme
│   ├── core/
│   │   ├── cache/                   # PreviewCacheService (Disk LRU cache)
│   │   ├── database/                # Skema penyimpanan lokal
│   │   ├── engine/
│   │   │   ├── curve_lut.dart               # Interpolasi kurva nada RGB 256-sample & 16-sample
│   │   │   ├── dng_raw_decoder.dart         # Deteksi header TIFF/DNG & XMP sidecar
│   │   │   ├── edit_history_controller.dart # State non-destruktif Undo/Redo
│   │   │   ├── exif_reader.dart             # Ekstraksi metadata EXIF sumber
│   │   │   ├── export_pipeline.dart         # Isolate streaming export & watermark compositing
│   │   │   ├── frem_engine_bridge.dart      # Abstraksi penghubung engine
│   │   │   ├── gpu_shader_renderer.dart     # FremShaderCache & FremGpuPhotoView
│   │   │   ├── histogram_analyzer.dart      # Live RGB histogram, Auto-Light, Auto-Horizon
│   │   │   ├── icc_exif_writer.dart         # Builder profil ICC Display P3/sRGB & injeksi EXIF
│   │   │   ├── lightroom_xmp_codec.dart     # Ekspor/impor preset kompatibel Adobe Lightroom (.xmp)
│   │   │   ├── native_ffi_engine.dart       # Binding dart:ffi ke pustaka C++17 native
│   │   │   ├── on_device_ai_engine.dart     # ML Kit Subject/Selfie Segmentation & Face Detection
│   │   │   ├── photo_proxy_loader.dart      # Loader proxy berbatas memori (LRU)
│   │   │   └── subject_mask_engine.dart     # O(N) Color-Guided Filter, defringe & FremSubjectMatteCache
│   │   ├── l10n/                    # File ARB 5 bahasa & ekstensi frem_l10n_ext.dart
│   │   ├── models/                  # EditConfig, PhotoAsset, ExportOptions, PresetChangeSummary
│   │   ├── services/                # Preferensi, galeri perangkat, cache thumbnail edit, IO preset, share
│   │   └── widgets/                 # Komponen UI bersama (FremLogo, FremSlider, FloatingDock, Banner)
│   └── features/                    # Modul berbasis fitur (onboarding, home, edit, gallery, export, settings, tools)
├── native/                          # Pustaka C++17 lintas-platform (Android NDK & iOS)
│   ├── CMakeLists.txt
│   ├── include/frem_engine.h        # Kontrak C ABI untuk dart:ffi
│   ├── shaders/glsl/frem_pipeline.frag
│   └── src/                         # engine, raw, histogram, optics, masking, gpu, export, ai
└── test/
    ├── core/                        # Unit test engine, kurva, ICC/EXIF, XMP, watermark, Guided Filter
    └── widget_test.dart             # Widget test alur navigasi, tema, bahasa, editor & preset manager
```

---

## 6. Pemetaan Layar & Rute Navigasi

| Rute GoRouter | Layar / Modul | Fungsi Utama |
| :--- | :--- | :--- |
| `/splash` | `onboarding/presentation/splash_screen.dart` | Layar pembuka dengan logo Frem |
| `/language` | `onboarding/presentation/language_selection_screen.dart` | Pemilihan bahasa awal (`id`, `en`, `ja`, `zh`, `ko`) |
| `/home` | `home/presentation/home_screen.dart` | Kartu 1 edit terakhir & 6 fitur studio (`Kolase`, `Cahaya Otomatis`, `Setel Warna`, `Poles Wajah`, `Kelola Preset`, `Hapus Latar`) |
| `/edit` | `editor/presentation/edit_hub_screen.dart` | Daftar hasil edit terakhir (hold-to-select), preset terakhir digunakan & impor foto |
| `/gallery` | `gallery/presentation/gallery_screen.dart` | Pemisahan tab `Perangkat` (RAW/asli) & `Edit`, filter album/tipe/waktu, layout grid/list & aksi batch |
| `/settings` | `settings/presentation/settings_screen.dart` | Pengaturan tersegmentasi (Ekspor & Warna, Watermark & Grid, Otomatisasi & Performa, Preset & Backup, Tampilan & Bahasa, Penyimpanan, Tentang) |
| `/editor/:photoId` | `editor/presentation/editor_workspace_screen.dart` | Kanvas studio 60:40, swipe antar foto, split Before/After, snapshot, dan 10 tab alat + panel Hapus Latar |
| `/tools/collage` | `tools/presentation/collage_screen.dart` | Pembuat kolase 2–4 foto dengan pemilih album terpadu |
| `/tools/presets` | `tools/presentation/preset_manager_screen.dart` | Manajemen preset bawaan & kustom, pratinjau langsung, salin cepat & hapus |
| `/export/:photoId` | `export/presentation/export_options_screen.dart` | Konfigurasi format, resolusi, kualitas, profil warna & EXIF |
| `/export/:photoId/progress` | `export/presentation/export_progress_screen.dart` | Eksekusi `FremExportPipeline` di Isolate dengan progres *real-time* |
| `/export/:photoId/done` | `export/presentation/export_done_screen.dart` | Pratinjau hasil ekspor akhir, info ukuran berkas, simpan & bagikan |

---

## 7. Strategi Optimasi Perangkat Entry-Level

### Performa adaptif editor

Frem mengukur waktu build dan raster Flutter. Jika sedikitnya 8 dari 30 frame membutuhkan lebih dari 20 ms pada salah satu tahap, beban turun satu tingkat. Kualitas naik satu tingkat setelah empat kelompok berturut-turut dengan maksimal satu frame lambat per kelompok.

| Tingkat | Sisi terpanjang preview | Sampel histogram GPU | Jeda setelah edit |
| --- | --- | --- | --- |
| Penuh | 1080 px | 192 px | 120 ms |
| Seimbang | 720 px | 144 px | 200 ms |
| Ringan | 540 px | 96 px | 320 ms |

Di Android, editor memeriksa kondisi perangkat setiap 10 detik saat aktif. Hemat baterai atau suhu moderat membatasi preview hingga 720 px. Memori rendah atau suhu serius membatasi preview hingga 540 px. Status termal tersedia mulai Android 10. Mode Hemat RAM menetapkan batas atas 720 px. Peringatan memori Flutter langsung mengaktifkan tingkat ringan.

Histogram menyesuaikan beban saat mengedit. Batas resolusi baru berlaku pada pemuatan berikutnya agar foto aktif tetap tampil. Pengaturan ekspor tidak berubah.

### Pengelolaan sumber daya

- **Manajemen Cache Terbatas:** `PhotoProxyLoader` (maks. 1 proxy aktif), `FremSubjectMatteCache` (maks. 2 matte), dan `FremEditedThumbCache` mencegah lonjakan RAM saat berpindah foto.
- **Ekspor Berbasis Antrean Serial:** Ekspor massal memproses 1 foto pada satu waktu di *background Isolate* guna mencegah *Out-Of-Memory* (OOM) pada perangkat RAM 2–4 GB.
- **Ukuran Aplikasi Ringkas:** Model segmentasi ML Kit disediakan melalui Google Play Services (`com.google.mlkit.vision.DEPENDENCIES = subject_segment`) sehingga tidak membengkakkan ukuran APK awal, dan bahasa CJK memakai fallback font OS.

---

## 8. Verifikasi & Pengujian

Suite pengujian otomatis mencakup validasi unit dan widget:
- **Unit test (`test/core/`):** Dekoder DNG/RAW & sidecar XMP, profil ICC Display P3/sRGB & EXIF, kurva nada RGB, histogram & Auto-Light, *Undo/Redo* non-destruktif, *CropTemplate*, kompatibilitas Lightroom XMP, ekspor watermark gambar/teks, rotasi horizon *aspect-preserving*, **Color-Guided Filter**, halo defringe, dan `FremSubjectMatteCache`.
- **Widget test (`test/widget_test.dart`):** Peluncuran logo, 6 fitur Beranda, pergantian tema *Dark/Light/System* tanpa restart, alih bahasa, gesture *swipe* & *slider* editor, menu *Hold-to-Select* mengambang, serta pratinjau & salin preset di `PresetManagerScreen`.
