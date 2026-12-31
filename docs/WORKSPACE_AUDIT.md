# Audit awal Basic dan Studio

Tanggal pemeriksaan 31 Desember 2026. Dasar kode v1.1.0-beta.1 beserta perubahan histogram lokal. Status tersedia berarti ditemukan implementasi, bukan jaminan kompatibilitas seluruh perangkat.

| Area PRD | Temuan dan bukti | Kesenjangan atau pertanyaan |
| --- | --- | --- |
| Beranda | [Home](../lib/features/home/presentation/home_screen.dart) memiliki layar awal bersama | Belum ada tampilan berdasarkan mode. Uji urutan akses cepat melalui R01 dan R02. |
| Preferensi | [Preferensi](../lib/core/services/app_preferences_provider.dart) memakai Riverpod dan penyimpanan lokal | Belum ada pilihan Basic/Studio. Tambahkan preferensi, migrasi, dan penanganan gagal simpan saat tahap 3. |
| Editor | [EditConfig](../lib/core/models/edit_config.dart) memuat parameter kurva, warna, detail, mask dan crop | UI mode perlu menyembunyikan kontrol tanpa menghapus parameter yang sudah diterapkan. |
| Riwayat | [History](../lib/core/engine/edit_history_controller.dart) menyimpan perubahan konfigurasi | Uji kesinambungan undo/redo lintas mode. |
| Snapshot | [Photo library](../lib/core/services/photo_library_provider.dart) memiliki snapshot per foto dan pemulihan data tersimpan | Audit pengalaman penamaan, perbandingan, dan salinan virtual sebelum menambah model data baru. |
| Masking | EditConfig memiliki tipe skyAi, subjectAi, linearGradient, radialGradient, brush | Dukungan model belum membuktikan seluruh jalur UI dan ekspor. Petakan add/subtract, invert, beberapa mask, dan hasil render sebelum menetapkan fitur baru. |
| Kamera | [CameraSettings](../android/app/src/main/kotlin/com/frem/frem/CameraSettings.kt) memiliki WB dan rentang zoom berbasis kemampuan perangkat | Pisahkan tampilan otomatis dan manual. Uji matriks kamera fisik untuk W01–W02. |
| RAW | [DngRawDecoder](../lib/core/engine/dng_raw_decoder.dart) membaca header dan mengambil JPEG tertanam | Belum membuktikan pengembangan citra sensor. Demosaicing dan highlight recovery tetap kandidat riset lanjutan. |
| Histogram | [Overlay](../lib/features/editor/widgets/live_histogram_overlay.dart) memakai sampel hasil edit dan transformasi preview | Pembaruan lokal menghapus label dan ruang label. Keterbacaan lintas foto dan perangkat masih perlu diperiksa. |
| Galeri | [Galeri](../lib/features/gallery/presentation/gallery_screen.dart) menyediakan layar bersama | Audit pilihan jamak dan kesinambungan pilihan saat mode berganti. |
| Ekspor | [ExportOptions](../lib/core/models/export_options.dart) menyediakan format, resolusi, kompresi dan warna | Basic harus tetap dapat ekspor resolusi asli. Uji pekerjaan berjalan saat mengganti mode. |
| Performa | [AdaptivePerformance](../lib/core/services/adaptive_performance.dart) menyesuaikan beban preview | Pertahankan preferensi RAM terpisah dari mode ruang kerja. |
| Pengaturan | [Settings](../lib/features/settings/presentation/settings_screen.dart) memakai kategori preferensi | Tambahkan pemilih mode yang selalu dapat ditemukan pada kedua tampilan. |

## Hasil tahap 1

Inventaris awal selesai. Tahap 2 dapat menyusun prototipe dari implementasi yang tersedia. Prioritas terdekat adalah menemukan alat utama di Basic dan memastikan pengguna paham perpindahan ke Studio.

Color wheels, Point Color, impor LUT, mask berbasis warna/luminans, target ukuran ekspor, dan TIFF 16-bit tetap masuk riset lanjutan. Audit ini belum memverifikasi fitur-fitur tersebut secara menyeluruh. Jangan menganggap semuanya belum tersedia atau menjanjikannya dalam Workspace Update.

## Pengujian berikutnya

- Jalankan R01 dan R02 pada prototipe dua mode.
- Gunakan foto dengan kurva serta mask untuk skenario W02.
- Periksa W03 dengan foto terang/gelap, orientasi berbeda, kedua tema, dan tiga batas resolusi preview.
- Uji R04 dan R05 di perangkat fisik setelah integrasi mode tersedia.
