# Full-resolution color export

The export isolate passes packed RGB8 or RGBA8 pixels to
`frem_export_color_v1` in blocks of at most 524,288 pixels. The bridge reuses
up to 2 MiB of native pixel storage per export. The decoded image and encoder
still require additional memory.

C++ applies exposure, white balance, shadows, highlights, contrast, curves,
saturation, vibrance and the optional Filmic look. Independent channels use
lookup tables with an ARM64 NEON implementation. Large blocks with coupled
channels use two threads on multicore devices. Alpha passes through unchanged.

Dart handles geometry, watermarks, encoding and metadata. It also renders the
full color pass when an effect such as HSL, masking, retouching, detail or a
different preset requires it, or when the native symbol is absent.

For the host parity test, build the C++17 source as a shared library with
`native/include` on the include path and floating-point contraction disabled.
Set `FREM_EXPORT_TEST_LIBRARY` to its absolute path, then run
`flutter test test/native_export_test.dart`. Without this variable only the
WebP test runs in that file.
