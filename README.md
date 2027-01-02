<div align="center">

  <br />
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/frem_logo_dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/frem_logo_light.png" />
    <img src="docs/assets/frem_logo_light.png" width="220" alt="Frem" />
  </picture>
  <h1>Frem — Aplikasi Edit Foto untuk Android</h1>

  <p>
    <a href="README.md"><img src="https://img.shields.io/badge/ID-Indonesia-2563EB?style=for-the-badge&amp;labelColor=1E40AF" alt="Bahasa Indonesia" /></a>
    <a href="README_EN.md"><img src="https://img.shields.io/badge/EN-English-2563EB?style=for-the-badge&amp;labelColor=1E40AF" alt="English" /></a>
  </p>

  <p>Frem adalah editor foto gratis dan sumber terbuka untuk Android.<br />
  Gunakan preset dan hapus latar di mode <strong>Basic</strong>, atau pilih <strong>Studio</strong> untuk mengatur kurva RGB dan menyusun foto, teks, serta bentuk dalam satu kanvas berlapis.</p>

  <p><a href="#preview">Preview</a> &bull; <a href="#fitur-utama">Fitur utama</a> &bull; <a href="#unduh-frem">Unduh Frem</a> &bull; <a href="CHANGELOG.md">Pembaruan</a> &bull; <a href="#masukan">Masukan</a></p>

  <p>
    <a href="https://github.com/10969ipan/frem-apps/releases/tag/v1.4.0-beta.3"><img src="https://img.shields.io/github/v/release/10969ipan/frem-apps?include_prereleases&amp;style=for-the-badge&amp;logo=github&amp;labelColor=1E293B&amp;color=2563EB" alt="Rilis" /></a>
    <a href="https://github.com/10969ipan/frem-apps/releases"><img src="https://img.shields.io/github/downloads/10969ipan/frem-apps/total?style=for-the-badge&amp;logo=github&amp;labelColor=1E293B&amp;color=2563EB" alt="Total unduhan" /></a>
    <a href="https://github.com/10969ipan/frem-apps/stargazers"><img src="https://img.shields.io/github/stars/10969ipan/frem-apps?style=for-the-badge&amp;logo=github&amp;labelColor=1E293B&amp;color=2563EB" alt="GitHub Stars" /></a>
    <a href="https://www.virustotal.com/gui/file/d8236ce2497d0e4fb59e81b4f88855dc24855787ef8e11dfa44e4d71829d9781/detection" title="Frem v1.4.0-beta.3 · frem-apps.apk"><img src="https://img.shields.io/badge/VirusTotal-SAFE-2563EB?style=for-the-badge&amp;logo=virustotal&amp;logoColor=white&amp;labelColor=1E293B" alt="VirusTotal · SAFE · Frem v1.4.0-beta.3" /></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0-2563EB?style=for-the-badge&amp;labelColor=1E293B" alt="GPL-3.0-only" /></a>
  </p>

  <p><a href="https://github.com/10969ipan/frem-apps/releases/tag/v1.4.0-beta.3"><img src="https://img.shields.io/badge/Unduh_APK-v1.4.0--beta.3-2563EB?style=for-the-badge&amp;logo=android&amp;logoColor=white" alt="Unduh Frem v1.4.0-beta.3" /></a></p>

</div>

<a name="preview"></a>

## 📷 Preview

<p align="center">
  <a href="docs/assets/previews/welcome.jpg"><img src="docs/assets/previews/welcome.jpg" alt="Layar sambutan Frem" width="30%" /></a>
  <a href="docs/assets/previews/language.jpg"><img src="docs/assets/previews/language.jpg" alt="Pilihan bahasa" width="30%" /></a>
  <a href="docs/assets/previews/workspace.jpg"><img src="docs/assets/previews/workspace.jpg" alt="Pilihan ruang kerja Basic dan Studio" width="30%" /></a>
</p>

<p align="center">
  <a href="docs/assets/previews/home.jpg"><img src="docs/assets/previews/home.jpg" alt="Beranda Studio" width="30%" /></a>
  <a href="docs/assets/previews/edits.jpg"><img src="docs/assets/previews/edits.jpg" alt="Riwayat edit foto" width="30%" /></a>
  <a href="docs/assets/previews/editor.jpg"><img src="docs/assets/previews/editor.jpg" alt="Cahaya dan histogram RGB" width="30%" /></a>
</p>

<p align="center">
  <a href="docs/assets/previews/presets.jpg"><img src="docs/assets/previews/presets.jpg" alt="Preset dan intensitas filter" width="22%" /></a>
  <a href="docs/assets/previews/retouch.jpg"><img src="docs/assets/previews/retouch.jpg" alt="Poles wajah" width="22%" /></a>
  <a href="docs/assets/previews/background.jpg"><img src="docs/assets/previews/background.jpg" alt="Hapus latar menjadi transparan" width="22%" /></a>
  <a href="docs/assets/previews/creative.jpg"><img src="docs/assets/previews/creative.jpg" alt="Teks pada foto" width="22%" /></a>
</p>

<p align="center">
  <a href="docs/assets/previews/canvas-style.jpg"><img src="docs/assets/previews/canvas-style.jpg" alt="Studio Canvas dengan kontrol gaya teks" width="30%" /></a>
  <a href="docs/assets/previews/canvas-position.jpg"><img src="docs/assets/previews/canvas-position.jpg" alt="Studio Canvas dengan kontrol posisi dan urutan objek" width="30%" /></a>
  <a href="docs/assets/previews/settings.jpg"><img src="docs/assets/previews/settings.jpg" alt="Pengaturan Frem" width="30%" /></a>
</p>

<a name="fitur-utama"></a>

## ✨ Fitur utama

**Basic** dan **Studio** sama-sama gratis. Saat pertama kali membuka Frem, geser lima foto sambutan, pilih bahasa, lalu pilih ruang kerja. Untuk beralih tanpa kehilangan hasil edit, buka **Pengaturan → Mode Ruang Kerja**.

| Ruang kerja | Alat yang tersedia |
| --- | --- |
| **Basic** | Kamera otomatis, kolase, Auto, preset, cahaya, warna, potong foto, teks, simbol, poles wajah, dan hapus latar. |
| **Studio** | Semua alat Basic ditambah kamera manual, histogram RGB, kurva, HSL, efek, detail, bokeh, masking, koreksi lensa, edit beberapa foto sekaligus, dan Studio Canvas. |

### 📷 Kamera

- **Ambil foto** dengan kamera depan atau belakang, pilih tingkat zoom, aktifkan kisi, lalu ketuk subjek untuk memfokuskan kamera.
- **Kontrol Studio** mencakup ISO, kecepatan rana, kompensasi eksposur (EV), fokus, dan keseimbangan putih. Kunci eksposur atau fokus agar tidak berubah saat menyusun ulang komposisi.
- **Panduan pemotretan** mencakup indikator kemiringan, histogram RGB, pola zebra untuk area terlalu terang, dan penanda tepi yang fokus. Pilih JPEG atau RAW + JPEG. Ketersediaan kontrol, panduan, dan RAW bergantung pada perangkat.

### 🗂️ Home, Edit, dan Galeri

- **Home** menampilkan hasil edit terakhir. Buka alat cepat untuk memakai foto terakhir atau memilih foto baru. Contoh pada kartu fitur memperlihatkan foto asli dan hasil edit.
- **Edit** menampilkan riwayat, preset terakhir, dan foto terbaru dari perangkat. Buka kembali foto atau kolase untuk melanjutkan pekerjaan. Menghapus entri dari riwayat edit tetap mempertahankan foto asli.
- **Galeri** memisahkan foto perangkat dan hasil edit. Pilih album, lihat informasi foto, saring berdasarkan rentang tanggal, RAW/DNG, atau orientasi potret dan lanskap. Pilih kisi persegi, kisi rata kiri-kanan, atau daftar, lalu kelompokkan menurut hari, minggu, atau bulan.
- **Edit batch di Studio** memungkinkanmu menekan lama foto untuk memilih beberapa gambar, menempelkan pengaturan yang disalin, lalu menyimpan atau membagikan hasilnya.

### 🎛️ Editor foto

| Alat | Kegunaan |
| --- | --- |
| Auto dan Cahaya | Ketuk **Auto** di bilah alat untuk koreksi cepat. Sesuaikan eksposur, kontras, sorotan, dan bayangan. Di Studio, gunakan kurva RGB dan pantau sebaran warna lewat histogram. |
| Warna | Atur suhu, tint, saturasi, dan vibrance. Studio menyediakan HSL untuk delapan kelompok warna serta pewarnaan terpisah untuk bayangan, nada tengah, dan sorotan. |
| Crop | Potong bebas atau pilih rasio, putar 90°, dan balik foto secara horizontal atau vertikal. Gunakan kisi sepertiga, rasio emas, atau diagonal untuk menyusun komposisi. |
| Poles | Haluskan kulit, cerahkan wajah, beri rona hangat, dan lembutkan bayangan. |
| Hapus Latar | Pilih latar transparan, warna baru, atau buram. Perhalus tepi subjek atau pulihkan bagian yang ikut terhapus dengan kuas. |
| Efek dan Detail · Studio | Atur tekstur, kejernihan, kabut, vignette, grain, dan sinar. Pertajam detail serta kurangi noise terang-gelap dan noise warna. |
| Bokeh · Studio | Atur intensitas buram, perkuat bokeh, atau balik area fokus. |
| Masking · Studio | Pilih langit secara otomatis atau gunakan gradasi linear dan radial untuk menyesuaikan area tertentu. Aktifkan, nonaktifkan, atau hapus tiap mask. |
| Lensa · Studio | Luruskan horizon, perbaiki perspektif horizontal dan vertikal, serta koreksi distorsi dan pinggiran warna pada tepi objek. |

**Periksa hasil edit.** Ketuk foto untuk masuk atau keluar dari pratinjau layar penuh. Cubit untuk memperbesar, geser untuk berpindah foto, atau tahan tombol perbandingan untuk melihat foto asli. Pilih tampilan terbagi dan geser pembatas untuk membandingkan bagian yang sama. Gunakan urungkan, ulangi, reset, atau **Versi & Snapshot** untuk menyimpan, memulihkan, dan menghapus versi edit.

### 🎞️ Preset dan cadangan

Coba kategori Film, Potret, Sinema, Mono, dan Kustom pada foto yang sama. Buka detail preset, atur intensitasnya, lalu simpan kombinasi pengaturan sebagai preset sendiri. Salin dan tempel pengaturan ke foto lain. Di pengelola preset, kamu bisa mengganti nama atau menghapus preset kustom. Impor dan ekspor preset melalui **Pengaturan → Preset & Cadangan** dalam format JSON Frem atau XMP.

### ✍️ Teks dan simbol

Tambahkan tulisan, panah, garis, atau bentuk langsung di foto. Pilih font, ukuran, warna, perataan, jarak huruf dan baris, garis tepi, bayangan, dan latar teks. Gunakan roda warna atau masukkan kode HEX untuk memilih warna yang tepat.

Ketuk objek untuk mengedit, menyalin, memutar, atau menghapusnya. Geser objek untuk memindahkan, tarik sisi bingkai untuk mengubah lebar atau tinggi secara terpisah, atau cubit untuk mengubah ukuran keseluruhan. Pegangan putar menampilkan sudut dalam derajat. Ketuk berulang di area yang sama untuk memilih objek yang bertumpuk.

### 🎨 Studio Canvas

1. **Buat proyek** dari Home di mode Studio. Pilih rasio 1:1, 4:5, 9:16, 16:9 atau masukkan ukuran piksel sendiri. Gunakan latar transparan, warna solid, atau gradasi.
2. **Tambah objek** berupa foto dari galeri, teks, tanggal, stiker, panah, atau bentuk. Buat gambar bebas atau garis lengkung Bézier.
3. **Atur lapisan** melalui **Layers**. Ubah urutan, sembunyikan, kunci, kelompokkan, atau pisahkan objek. Coba mode campuran seperti Multiply, Screen, dan Overlay.
4. **Sesuaikan tampilan** dengan posisi, ukuran, jarak dalam, opasitas, kemiringan, lengkungan teks, perspektif, kedalaman 3D, dan arah bayangan. Kontrol yang tersedia mengikuti jenis objek.
5. **Ekspor desain** sebagai PNG, JPEG, atau WebP. Buka kembali proyek dari daftar terakhir atau hapus proyek yang sudah selesai.

### 🧩 Kolase

Gabungkan dua hingga empat foto. Pilih susunan vertikal, horizontal, tiga foto, atau kisi 2×2. Atur rasio, jarak, sudut membulat, dan warna bingkai. Simpan atau bagikan hasilnya, lalu buka kembali dari riwayat edit bila diperlukan.

### 📤 Ekspor dan berbagi

- **File dan ukuran** — Pilih JPEG, PNG transparan, atau WebP. Gunakan resolusi asli, 4K, 2K, atau Web. Periksa perkiraan ukuran file dan sesuaikan kualitas kompresi jika tersedia.
- **Warna dan privasi** — Tentukan album tujuan, pilih sRGB atau Display P3, dan atur apakah metadata EXIF ikut disimpan. Beberapa kontrol ekspor lanjutan tersedia di Studio.
- **Watermark** — Tambahkan teks, foto, atau logo secara otomatis. Geser tanda air pada pratinjau untuk mengatur posisi, lalu sesuaikan ukuran dan opasitas.
- **RAW dan XMP** — Kamera yang mendukung RAW dapat merekam DNG. Saat memilih **DNG RAW** di editor, Frem menyimpan hasil edit sebagai PNG dan menulis pengaturan ke file XMP terpisah. Ekspor ini tidak membuat data RAW sensor baru.
- **Penyimpanan** — Pantau atau batalkan proses ekspor. Setelah selesai, bagikan hasil atau buka aplikasi galeri perangkat.

### ⚙️ Pengaturan dan pembaruan

- Pilih tema terang, gelap, atau sistem. Frem mendukung bahasa Indonesia, Inggris, Jepang, Mandarin sederhana, dan Korea.
- Atur kisi bawaan, penyimpanan riwayat otomatis, deteksi subjek, dan mode hemat RAM. Periksa atau bersihkan cache pratinjau dan aktifkan penghapusan otomatis riwayat yang lebih dari 30 hari.
- Buka **Pembaruan Aplikasi** untuk memeriksa versi secara manual dan membaca kabar singkat tim Frem. Pemberitahuan versi baru yang sudah ditutup tetap bisa ditinjau di sini.
- Di **Tentang & Utilitas**, lihat versi aplikasi, bagikan Frem, atau kembalikan pengaturan ke nilai awal.

<a name="unduh-frem"></a>

## 📥 Unduh Frem

<p align="center">
  <strong>Frem untuk Android · v1.4.0-beta.3</strong>
</p>
<p align="center">
  <a href="https://github.com/10969ipan/frem-apps/releases/download/v1.4.0-beta.3/frem-apps.apk"><img src="https://img.shields.io/badge/Unduh_APK-61.01_MB-2563EB?style=for-the-badge&amp;logo=android&amp;logoColor=white&amp;labelColor=1E293B" alt="Unduh APK · 61,01 MB" /></a>
</p>
<p align="center">
  <a href="https://github.com/10969ipan/frem-apps/releases/tag/v1.4.0-beta.3">Catatan rilis</a> &nbsp;·&nbsp;
  <a href="https://github.com/10969ipan/frem-apps/releases">Semua rilis</a>
</p>

Buka `frem-apps.apk` di perangkat Android dan ikuti petunjuk pemasangan. Jika Frem sudah terpasang, periksa versi terbaru melalui **Pengaturan → Pembaruan Aplikasi**.

<a name="masukan"></a>

## 💬 Masukan

Periksa [laporan yang sudah ada](https://github.com/10969ipan/frem-apps/issues) terlebih dahulu. Jika masalah yang sama sudah dilaporkan, tambahkan temuanmu di sana.

| Jenis masukan | Informasi yang perlu disertakan |
| --- | --- |
| [Laporkan masalah](https://github.com/10969ipan/frem-apps/issues/new?title=%5BBug%5D%20) | Model perangkat, versi Android dan Frem, langkah untuk mengulangi masalah, serta hasil yang diharapkan dan yang terjadi. |
| [Usulkan fitur](https://github.com/10969ipan/frem-apps/issues/new?title=%5BFitur%5D%20) | Tujuan yang ingin dicapai, kendala saat ini, dan contoh penggunaan fitur yang diusulkan. |

## ⚖️ Lisensi

Kode sumber asli Frem dilisensikan di bawah [GNU General Public License v3.0](LICENSE).

Ketentuan terpisah berlaku untuk [nama dan logo Frem](TRADEMARK.md) serta [aset dan komponen pihak ketiga](THIRD_PARTY_NOTICES.md).

---

<p align="center">© 2026–2027 <a href="https://github.com/10969ipan">10969ipan</a></p>
