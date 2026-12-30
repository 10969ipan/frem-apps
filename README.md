# Frem

> **Precision edits, effortless flow.**

Aplikasi mobile editing foto minimalis-monokrom untuk **Android & iOS**, dirancang dengan arsitektur **Flutter UI + Native C++/GPU Core Engine** agar tetap ringan, responsif (60 fps), dan hemat RAM pada perangkat **HP entry-level (RAM 2–4 GB)**.

## Download APK (Android)

Unduh versi testing terbaru langsung dari GitHub Releases:

- **Direct Download:** [frem-apps.apk (v1.0.0)](https://github.com/10969ipan/frem-apps/releases/download/v1.0.0/frem-apps.apk)
- **Halaman Rilis:** [GitHub Releases v1.0.0](https://github.com/10969ipan/frem-apps/releases/tag/v1.0.0)

**Cara Install:**
1. Unduh `frem-apps.apk` lalu buka file untuk memasang.
2. Aktifkan izin **Install dari sumber tidak dikenal** jika diminta.
3. Jika muncul peringatan Google Play Protect, pilih **Detail lainnya → Tetap instal**.

## Arsitektur Singkat

- **UI & Navigasi (`lib/`):** Flutter (Dart) + Riverpod + GoRouter + lokalisasi 5 bahasa (`ID`, `EN`, `JA`, `ZH`, `KO`) + tema `Gelap / Terang / Sistem`.
- **Core Photo Engine (`native/`):** C++17 via `dart:ffi` untuk decode RAW (DNG), EXIF, histogram NEON SIMD, dan *tiled rendering* anti-OOM saat ekspor resolusi penuh.
- **GPU Shaders (`assets/shaders/` & `native/shaders/glsl/`):** GLSL real-time untuk editing cahaya, kurva RGB, HSL 8-kanal, efek, detail, bokeh, dan *Hapus Latar Belakang* anti-halo.
- **Hapus Latar Belakang On-Device:** Google ML Kit Subject/Selfie Segmentation (via Play Services, 0 MB beban APK) + *Color-Guided Filter* beresolusi tinggi sesuai rasio asli foto.

Dokumentasi lengkap tersedia di [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) dan referensi design system di [Frem Desain Draft/frem_design_system.md](Frem%20Desain%20Draft/frem_design_system.md).

## Memulai Pengembangan

```bash
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter run
```
