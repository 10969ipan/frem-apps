# Frem · PRD dan roadmap Basic & Studio

| Atribut | Nilai |
| --- | --- |
| Status | Tahap 6 berlangsung. Uji regresi dan kamera emulator lulus. Uji perangkat fisik dan pengguna masih terbuka. |
| Dasar | [Android v1.1.0-beta.1](https://github.com/10969ipan/frem-apps/releases/tag/v1.1.0-beta.1) |
| Rilis beta | v1.3.0-beta.1 · Creative Tools |
| Kandidat lokal | v1.4.0-beta.2 · Canvas & Layers Refinement |
| Terakhir diperbarui | 1 Januari 2027 |

## 1. Tujuan

Pengguna yang ingin memperbaiki satu foto dengan cepat perlu menemukan alat utama tanpa menelusuri seluruh panel editor. Pengguna yang mengatur warna dan fokus secara manual perlu mempertahankan kontrol serta hasil kerjanya. Frem menyediakan dua ruang kerja dalam satu aplikasi.

**Keputusan produk**

- Basic dan Studio sama-sama gratis. Pengguna dapat beralih kapan saja melalui Pengaturan.
- Kedua mode memakai foto dan data edit yang sama. Perbedaan utamanya adalah alat yang ditampilkan.
- Histogram editor hanya menampilkan grafik. Hilangkan persentase dan semua teks dari area grafik.

**Tahap 2** ? [Audit awal](WORKSPACE_AUDIT.md) menjadi dasar [prototipe interaktif](workspace.html). Buka file HTML lokal di Chrome. Pilihan dan edit berlaku selama halaman terbuka. Pengolahan foto contoh memakai Canvas di browser. Aplikasi Flutter menyimpan pilihan mode sejak tahap 3.

### Panduan uji prototipe

1. R01 ? Minta peserta memilih mode untuk edit cepat. Tanyakan apakah kedua mode gratis dan minta peserta beralih lewat Pengaturan tanpa petunjuk tambahan.
2. R02 ? Minta peserta memilih preset Film, memotong persegi, lalu menyimpan JPEG. Catat durasi, salah pilih dan bantuan. Ulangi di UI lama dengan urutan yang diacak.
3. Ubah suhu di Studio, pindah ke Basic, sesuaikan cahaya dan kembali ke Studio. Periksa nilai suhu, tampilan histogram, dan riwayat.

Uji otomatis Chrome pada prototipe memeriksa pergantian mode, kesamaan piksel setelah beralih, undo/redo, potongan persegi, unduhan JPEG, dan lebar halaman 320, 390, 460 serta 1280 piksel. Validasi pemahaman pengguna R01 dan waktu tugas R02 masih terbuka.

## 2. Ruang lingkup kandidat pertama

P0 wajib lolos sebelum beta. P1 perlu diuji melalui prototipe. Pembagian alat berikut merupakan usulan yang dapat berubah berdasarkan hasil riset.

| Area | Basic | Studio | Prioritas |
| --- | --- | --- | --- |
| Beranda | Pilih foto, kamera, lanjutkan edit | Akses lengkap alat studio dan pekerjaan terakhir | P1 |
| Kamera | Otomatis, fokus sentuh | Kontrol manual, RAW + JPEG, alat bantu fokus sesuai perangkat | P1 |
| Editor | Preset lengkap, cahaya, warna, crop, poles, teks dan simbol, hapus latar | Seluruh alat Basic, kurva RGB, HSL, masking, detail | P0 |
| Histogram editor | Tersembunyi secara default | Grafik transparan yang bisa disembunyikan | P0 |
| Galeri | Pilih dan buka foto | Pilihan jamak dan edit batch | P1 |
| Ekspor | Pilihan cepat termasuk resolusi asli | Kontrol format, kompresi, metadata, dan profil warna | P0 |
| Pengaturan | Pilihan pokok dan mode | Semua preferensi dan mode | P0 |

Kualitas maksimal ekspor dan performa adaptif berlaku di kedua mode. Kemampuan perangkat menentukan ketersediaan fitur kamera. RAM rendah tidak memaksa pengguna berpindah ke Basic.

## 3. Alur dan kriteria penerimaan

### W01 · Memilih ruang kerja

- [x] Instalasi baru menawarkan Basic dan Studio setelah pemilihan bahasa. Jelaskan bahwa keduanya gratis dan dapat diganti.
- [x] Migrasi pengguna lama langsung ke Studio agar alat yang biasa dipakai tetap terlihat. Bahasa dan status onboarding tetap tersimpan.
- [ ] Membuka kembali aplikasi, kembali dari latar belakang, dan memperbarui aplikasi tidak mengulang pilihan yang telah disimpan.

### W02 · Berpindah melalui Pengaturan

- [x] Pengaturan → Mode Ruang Kerja menampilkan pilihan aktif. Memilih mode lain langsung memperbarui UI tanpa restart.
- [x] Jika panel aktif tidak tersedia di mode tujuan, buka panel umum tanpa mereset edit. Jika penyimpanan preferensi gagal, pulihkan pilihan terakhir dan tampilkan pesan.
- [x] Uji Studio → Basic → Studio pada foto yang memiliki kurva dan mask. Tanpa edit tambahan, parameter, riwayat undo/redo, dan hasil ekspor dengan pengaturan identik tetap sama.
- [x] Jika pengguna mengubah eksposur di Basic, perubahan tersebut tetap ada saat kembali ke Studio. Kurva dan mask sebelumnya tetap berlaku.
- [x] Ekspor yang sedang berjalan memakai pengaturan saat pekerjaan dimulai.

### W03 · Histogram editor hanya berupa grafik

**Kondisi awal** — [Painter histogram](../lib/features/editor/widgets/live_histogram_overlay.dart) menggambar label 0 dan 255, persentase piksel, serta informasi kamera.

- [x] Tampilkan tiga kurva RGB di kiri atas foto, di bawah navigasi. Gunakan latar gelap semitransparan tanpa kisi atau kurva luminans.
- [x] Tidak ada angka sumbu, persentase, ISO, aperture, legenda teks, atau peringatan clipping pada overlay. Metadata foto tetap utuh.
- [ ] Grafik mengikuti perubahan edit dan tetap berada di dalam batas foto saat zoom, geser, crop, atau rotasi. Sentuhan diteruskan ke foto.
- [ ] Periksa foto terang, gelap, potret, dan lanskap pada tema terang dan gelap. Bandingkan keterbacaan pada batas preview 540, 720, dan 1080 px.
- [x] Pertahankan perhitungan histogram dan ekspor. Perubahan visual ini hanya mencakup editor, tidak mengubah histogram kamera.

## 4. Roadmap berbasis hasil

| Tahap | Hasil yang diharapkan | Syarat lanjut |
| --- | --- | --- |
| 1 · Audit | Inventaris alat yang tersedia, parsial, dan belum tersedia | Setiap usulan punya bukti atau pertanyaan riset |
| 2 · Prototipe | Dua tampilan editor dan pemilih mode | Pengguna memahami perbedaan serta cara beralih |
| 3 · Preferensi | Alur instalasi, migrasi, dan pergantian mode | W01 dan W02 lulus |
| 4 · Editor | Toolbar Basic, Studio, dan histogram grafik saja | W03 lulus dan hasil edit konsisten |
| 5 · Integrasi | Kamera, galeri, ekspor, dan pengaturan | Tugas utama selesai pada kedua mode |
| 6 · Validasi beta | Hasil pengujian perangkat, aksesibilitas, dan regresi | Semua P0 lulus dan tidak ada kehilangan edit |

### v1.3.0-beta.1 · Creative Tools

Di Basic dan Studio, buka **Teks** untuk menambahkan tulisan, badge, panah, atau bentuk ke foto. Atur font, ukuran, dan warna, lalu geser, putar, atau perbesar objek. Objek tersimpan bersama edit foto dan tidak ikut tersalin saat membagikan preset.

Ikon daftar Pengaturan mengikuti gaya Pembaruan Aplikasi tanpa kotak. Ikon putih pada tema gelap dan mengikuti warna teks pada tema terang.

Validasi perangkat masih diperlukan untuk gestur dua jari dan kesesuaian font antara pratinjau dan hasil ekspor.

### v1.4.0-beta.2 · Canvas & Layers Refinement

- Pilihan rasio mengikuti dimensi saat ini. Penghapusan proyek meminta konfirmasi dan hanya menghapus desain serta salinan foto di dalam folder proyek.
- Kontrol objek langsung dan sudut rotasi tersedia di editor foto serta Canvas. Roda warna dengan opsi HEX digunakan untuk teks, bentuk, gradasi, Hapus Latar, dan bingkai kolase.
- Canvas menyediakan 19 bentuk, 14 pilihan font, dan kontrol posisi, warna serta kelembutan bayangan 3D. Sembilan font tambahan disertakan bersama lisensi SIL OFL.
- Kabar versi terpasang ditampilkan sekali setelah pembaruan, terpisah dari rekomendasi unduhan untuk versi berikutnya.
- **Basic dan Studio** mendukung perataan objek dan garis bantu yang mengikuti pusat kanvas atau objek lain.
- **Studio Canvas** dibuka dari ikon di Beranda Studio. Mulai dari rasio 1:1, 4:5, 9:16, 16:9 atau ukuran sendiri (64–4096 piksel per sisi, maksimum 12 MP). Pilih latar transparan, solid atau gradasi dua warna.
- Kartu **Studio Canvas** berada di urutan pertama Fitur Studio. Pintasan di sebelah kamera tetap tersedia.
- Navigasi dua baris menampilkan alat sesuai kategori Tambah, Objek, Bentuk, Kanvas, dan Layers. Seret pegangan putar pada objek untuk mengatur sudut secara bebas.
- Tambah mendukung tanggal, stiker emoji, gambar bebas, dan kurva Bézier tiga titik. Objek teks dapat memakai tekstur garis, kurva, emboss, bayangan, kedalaman, dan perspektif. Foto mendukung pangkas dari tengah serta mask oval.
- Tambahkan foto, teks, dan simbol. Seret pegangan di panel Layers untuk mengurutkan objek. Centang beberapa layer untuk membuat grup, lalu geser, putar atau ubah ukurannya bersama. Layer terkunci atau tersembunyi tidak ikut bergerak.
- Proyek dan salinan foto tersimpan lokal. Buka kembali dari Studio Canvas. Ekspor PNG atau WebP untuk mempertahankan transparansi, atau JPEG untuk latar putih.
- Validasi perangkat mencakup pemulihan proyek setelah aplikasi ditutup, impor beberapa foto beresolusi tinggi, penggunaan memori, dan penyimpanan ke galeri Android.

### Kandidat berikutnya

Urutan dan versi berikut bersifat tentatif. Audit fitur yang sudah ada sebelum menetapkan pekerjaan baru.

| Kandidat | Fokus riset | Bukti yang diperlukan |
| --- | --- | --- |
| Riset warna | Color wheels, Point Color, impor LUT .cube | Bandingkan warna pratinjau dan ekspor pada foto acuan |
| Riset presisi | Mask bertingkat, gradien, riwayat, snapshot, salinan virtual | Uji pemulihan sesi, undo, dan konsumsi memori |
| v1.5 · Kamera | Bantuan fokus, bracketing, pemrosesan RAW | Pastikan jalur data sensor DNG dan dukungan perangkat fisik |
| v1.6 · Ekspor | Preset ekspor, ukuran target, privasi GPS | Periksa dimensi, ukuran, profil warna, dan metadata hasil |
| v2.0 · Stabilitas | Evaluasi kesiapan rilis stabil | Tinjau regresi, kompatibilitas, dan laporan pengguna beta |

## 5. Rencana riset

| ID | Pertanyaan | Metode dan tolok ukur usulan | Status |
| --- | --- | --- | --- |
| R01 | Apakah pilihan mode mudah dipahami? | Minta 5 pengguna kasual dan 5 pengguna berpengalaman memilih mode. Target 8 dari 10 memahami keduanya gratis dan dapat diganti. | Belum diuji |
| R02 | Apakah Basic mempercepat edit? | Bandingkan waktu dan kesalahan untuk crop, preset, dan ekspor pada UI lama dan prototipe. Tukar urutan percobaan. Target median waktu turun 20% tanpa kenaikan kesalahan. | Belum diuji |
| R03 | Apakah grafik tetap terbaca? | Minta pengguna Studio mengenali dominasi bayangan atau sorotan pada foto acuan tanpa label. Catat jawaban, waktu, dan bagian foto yang tertutup. | Belum diuji |
| R04 | Apakah perpindahan aman? | Jalankan 20 siklus pergantian per perangkat, termasuk kembali dari latar belakang dan membuka ulang aplikasi. Target nol kehilangan parameter dan nol pengulangan onboarding. | Uji otomatis 20 pergantian lulus. Uji per perangkat masih terbuka. |
| R05 | Apakah performa tetap terjaga? | Bandingkan memori puncak dan waktu frame persentil ke-95 dengan versi dasar pada perangkat RAM rendah dan menengah memakai foto yang sama. | Belum diuji |

Target di atas adalah hipotesis pengujian. Catat ukuran sampel, perangkat, versi, dan keterbatasan saat hasil tersedia.

**Pertanyaan terbuka** — Apakah Basic perlu tombol histogram opsional? Apakah pintasan mode di editor membantu selain menu Pengaturan? Di mana pengguna ingin membaca ISO dan aperture jika diperlukan?

## 6. Catatan riset dan keputusan

| Tanggal | Sumber | Temuan atau keputusan | Dampak |
| --- | --- | --- | --- |
| 2026-12-31 | Arahan pemilik produk | Basic dan Studio gratis, mode dinamis melalui Pengaturan | W01 dan W02 |
| 2026-12-31 | Arahan pemilik produk dan [implementasi awal](../lib/features/editor/widgets/live_histogram_overlay.dart) | Overlay masih memuat teks. Target baru hanya grafik. | W03 menggantikan usulan persentase clipping |
| 2026-12-31 | [Tes histogram](../test/histogram_overlay_test.dart) dan [tes memori](../test/startup_memory_test.dart) | Ada cakupan awal untuk posisi grafik dan onboarding. | Tambahkan skenario lintas mode dan regresi visual saat implementasi |

### Cara memelihara dokumen

Untuk setiap bukti baru, catat tanggal, sumber yang dapat diperiksa, temuan, dan dampaknya pada ID terkait. Perbarui status dan tanggal dokumen hanya bila ada perubahan substantif. Bedakan usulan, keputusan, implementasi, dan hasil uji. Jika bukti bertentangan dengan keputusan produk, catat sebagai pertanyaan terbuka. Pertahankan riwayat keputusan sebelumnya.

## Verifikasi pembaruan histogram

Pada 31 Desember 2026, lima tes pada histogram_overlay_test.dart dan widget_test.dart lulus. Tes mencakup posisi overlay saat zoom dan rotasi serta penerusan sentuhan. Hasil ini belum mencakup pemeriksaan visual seluruh matriks W03 atau implementasi pergantian mode.

## Verifikasi tahap 3

Pemilih ruang kerja tersedia setelah pilihan bahasa dan ketika pengguna melewati bahasa. Pengaturan memakai pemilih yang sama. Beranda menunjukkan mode aktif. Basic menyembunyikan histogram secara default. Saat beralih ke Basic dari panel lanjutan, editor membuka preset dan mempertahankan konfigurasi foto.

Seluruh 49 tes lulus dan analisis Flutter bersih. Tes mencakup migrasi, pembukaan ulang, penggantian mode, kurva, mask, eksposur, undo dan redo. Verifikasi kegagalan tulis preferensi, kesetaraan berkas ekspor, ekspor berjalan, pembaruan APK pada perangkat fisik, serta R01 dan R02 masih terbuka. Pembagian lengkap toolbar masuk tahap 4.

## Verifikasi tahap 4

Basic menampilkan Preset, Cahaya, Warna, Crop, Poles, Teks, dan Hapus Latar. Kedua mode berbagi panel Preset lengkap dengan kategori, detail dan penyimpanan preset kustom. Crop menampilkan rasio dalam kisi 2 × 2 yang dapat digeser ke samping. Studio mempertahankan kurva RGB, HSL, grading, dan toolbar lengkap. Pemilihan Basic menyembunyikan histogram secara default. Pengguna tetap dapat mengaktifkannya melalui menu editor.

Reset Cahaya dan Warna di Basic hanya mengatur ulang slider umum. Tes memastikan nilai kurva dan HSL tetap tersimpan. Saat berganti foto dari Hapus Latar di Basic, editor kembali ke Preset agar efek tidak diterapkan otomatis pada foto berikutnya.

Seluruh 50 tes lulus dan analisis Flutter bersih. Tes histogram mencakup geser, zoom, rotasi dan batas grafik dalam 24 kombinasi tiga resolusi, dua orientasi, dua latar polos dan dua tema. Penilaian keterbacaan pada foto nyata serta validasi ekspor dan perangkat fisik masih terbuka. Tahap 5 mencakup integrasi pintasan beranda, kamera, galeri, ekspor, dan pengaturan.

## Verifikasi tahap 5

- Beranda Basic menampilkan kolase, cahaya otomatis, warna, poles wajah, dan hapus latar. Studio juga menyediakan pengelola preset.
- Kamera Basic memakai pengaturan otomatis. Fokus sentuh tersedia bila perangkat mendukung area fokus dan AF otomatis. Kamera Studio tetap memiliki kontrol manual.
- Basic menonaktifkan pilihan jamak di Galeri dan Edit. Beralih ke Basic mengakhiri pilihan batch tanpa menghapus foto.
- Ekspor Basic mempertahankan format, resolusi asli, EXIF dan transparansi PNG. Kompresi dan profil warna mengikuti preferensi. Studio menampilkan kontrol tambahan.
- Pengaturan Basic menyembunyikan kategori otomatisasi dan cadangan preset. Mode ruang kerja tetap tersedia.

Seluruh 50 tes lulus. Setelah perbaikan kontras, teks, dan penanganan kegagalan fokus, 10 tes antarmuka dan startup lulus kembali. Analisis Flutter dan build debug berhasil. Emulator 480 x 800 mempertahankan bahasa saat migrasi dari v1.0.0, memilih Studio untuk instalasi lama dan memulihkan Basic setelah aplikasi dibuka ulang. Alur kamera Basic menuju editor dan layar ekspor berhasil pada percobaan ulang.

Tahap 6 perlu menguji tekanan memori saat dialog izin kamera, akurasi fokus pada sensor fisik, ekspor lintas mode dan tugas pengguna. Android menghentikan proses karena memori rendah pada percobaan izin pertama di emulator.

### Tahap 6 · Validasi beta dan kamera

Kamera Basic dan Studio menggunakan bilah atas ringkas, grid opsional, pilihan zoom di atas pratinjau dan tombol rana putih. Angka zoom menunjukkan rasio yang didukung perangkat. Studio menampilkan nilai ISO, kecepatan rana, EV, fokus dan white balance sesuai dukungan kamera. Ketuk parameter untuk membuka penggeser. Menu lainnya memuat panduan tambahan dan kunci AE/AF.

- Seluruh 51 tes lulus. Uji regresi memeriksa 20 pergantian mode, pemuatan ulang preferensi dan riwayat edit dengan kurva serta mask. JPEG tanpa EXIF identik per bita dengan acuan saat mode dan edit berubah selama ekspor, serta setelah undo di Basic.
- Build debug berhasil. Pada emulator 480 × 800 dengan RAM 4 GB, izin kamera berhasil diberikan. Grid, zoom 2×, penggeser ISO dan AUTO diuji di Studio. Kedua mode berhasil membuka hasil foto di editor.
- Studio tetap dapat memotret setelah sinyal `RUNNING_LOW` saat pratinjau aktif. Pengujian ini belum mereproduksi penghentian proses saat dialog izin terbuka.
- Sebelum menutup tahap 6, uji izin pada perangkat dengan memori terbatas, fokus dan RAW pada sensor fisik, aksesibilitas dengan TalkBack, serta tugas pengguna R01–R03.


#### Validasi W02

[Pengujian pemilih mode](../test/workspace_picker_test.dart) menyimulasikan penolakan penulisan preferensi. Basic tetap aktif dan tersimpan, lalu percobaan ulang berhasil mengaktifkan Studio. Pemilih melaporkan pilihan aktif dan pesan kegagalan ke pembaca layar. Ukuran sasaran sentuh memenuhi pedoman Android pada pengujian widget. TalkBack fisik masih perlu diuji.

### Audit awal kandidat Warna

Studio sudah memiliki roda warna untuk bayangan, nada tengah dan sorotan. Sebelumnya shader mengaktifkan efek saat jumlah saturasi melebihi 0,4%, sementara ekspor memerlukan setidaknya satu roda di atas 0,5%. Pratinjau kini mengikuti ambang ekspor dan keduanya memakai [perhitungan warna yang sama](../lib/core/engine/grading_tint.dart).

Seluruh 54 tes lulus, termasuk batas saturasi dan sudut pecahan. Perbandingan visual berikutnya perlu memakai foto acuan dengan bayangan, nada tengah dan sorotan pada perangkat yang sama. Point Color dan impor LUT `.cube` masih berupa kandidat.

### v1.2.1-beta.1 · Riwayat dan pembaruan

- Kolase tersimpan otomatis di perangkat. Beranda menampilkan proyek terbaru dan tab Edit menyediakan akses ke kolase tersimpan. Hapus proyek untuk membuang salinan lokal fotonya. Gambar yang diekspor sebelumnya tidak memiliki data susunan sehingga tidak bisa dipulihkan sebagai proyek.
- Tab Edit menampilkan satu preset terakhir. Ketuk nama untuk melihat rincian, salin preset atau pilih foto baru untuk menerapkannya. Riwayat internal dipertahankan.
- Pengaturan → Pembaruan Aplikasi menampilkan versi, kabar singkat dan pemeriksaan manual. Logo lengkap Frem digunakan di halaman ini dan di pengingat. Ikon launcher dipertahankan.
- Setelah pemeriksaan berhasil, hasil disimpan 24 jam. Kegagalan jaringan tidak menghalangi penggunaan aplikasi. Pengingat hanya muncul sekali per nomor build baru, saat Beranda aktif pada pembukaan aplikasi setelah onboarding. Tombol unduh membuka APK GitHub melalui browser. Pengguna menyetujui instalasi di Android.
- Pengguna versi sebelum 1.2.1-beta.1 perlu memasang versi dengan Pusat Pembaruan secara manual satu kali.

#### Menyiapkan kabar rilis

Perbarui [updates.json](updates.json) pada cabang `main`. Samakan `version` dan `build` dengan versi aplikasi di `pubspec.yaml` dan `frem_updates.dart`. Nomor build harus meningkat setiap rilis. Gunakan maksimal 200 karakter per bahasa. Perubahan isi berita untuk build yang sama tidak memicu pengingat baru.

Frem memeriksa keberadaan `frem-apps.apk` pada tag GitHub `v{version}` sebelum menawarkan versi yang lebih baru. Uji tautan unduhan, pembaruan di atas instalasi sebelumnya dan penutupan pengingat di perangkat fisik sebelum distribusi luas.
