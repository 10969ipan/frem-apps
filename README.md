# Frem

> **Precision edits, effortless flow.**

Aplikasi mobile editing foto minimalis-monokrom untuk **Android & iOS**, dirancang dengan arsitektur **Flutter UI + Native C++/GPU Core Engine** agar tetap ringan, responsif (60 fps), dan hemat RAM pada perangkat **HP entry-level (RAM 2–4 GB)**.

## Arsitektur Singkat

- **UI & Navigasi (`lib/`):** Flutter (Dart) + Riverpod + GoRouter + lokalisasi 5 bahasa (`ID`, `EN`, `JA`, `ZH`, `KO`) + tema `Gelap / Terang / Sistem`.
- **Core Photo Engine (`native/`):** C++17 via `dart:ffi` untuk decode RAW (DNG), EXIF, histogram NEON SIMD, dan *tiled rendering* anti-OOM saat ekspor resolusi penuh.
- **GPU Shaders (`native/shaders/glsl/`):** Single-source GLSL dikompilasi ke **OpenGL ES 3.0** (Android) & **Metal** (iOS) dan ditampilkan lewat zero-copy `FlutterTexture`.
- **On-Device AI:** Model INT8 ringan (*on-demand download*) untuk *Deteksi Langit* dan *Hapus Latar Otomatis*.

Dokumentasi lengkap tersedia di [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) dan referensi design system di [Frem Desain Draft/frem_design_system.md](Frem%20Desain%20Draft/frem_design_system.md).

## Memulai Pengembangan

```bash
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter run
```
