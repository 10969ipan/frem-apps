# Frem v1.2.0-beta.1 · Workspace Update

## 🌓 Dua ruang kerja, satu riwayat edit

Pilih **Basic** untuk mengedit dengan cepat atau **Studio** untuk mengatur detail foto. Keduanya gratis. Beralih lewat **Pengaturan → Mode Ruang Kerja** tanpa memulai ulang aplikasi. Kurva dan mask yang dibuat di Studio tetap diterapkan saat kamu melanjutkan edit di Basic.

## ✨ Yang baru

- **Basic** menyediakan Preset, Cahaya, Warna, Crop, Poles dan Hapus Latar. Kedua mode punya kategori preset, rincian perubahan dan pilihan menyimpan preset sendiri.
- **Studio** menyediakan kurva RGB, HSL, pengaturan tiga rentang warna, masking dan edit batch. Histogram transparan di sudut foto kini hanya menampilkan grafik.
- **Kamera** menempatkan grid dan zoom di dekat pratinjau. Studio menampilkan ISO, kecepatan rana, EV, fokus dan white balance sesuai dukungan perangkat.
- **Crop** menampilkan empat rasio sekaligus dalam kisi 2 × 2. Geser ke samping untuk melihat pilihan lain.
- **Beranda** menampilkan contoh sebelum dan sesudah yang baru. Pratinjau dan ekspor kini memakai ambang saturasi yang sama untuk pengaturan tiga rentang warna.

## 📥 Memperbarui Frem

Unduh **frem-apps.apk** di bagian **Assets** dan pasang sebagai pembaruan. Instalasi lama menggunakan Studio secara default. Pada instalasi baru, pilih ruang kerja setelah memilih bahasa.

Versi ini masih dalam pengujian. Jika menemukan masalah, [kirim laporan](https://github.com/10969ipan/frem-apps/issues/new) beserta model perangkat, versi Android dan langkah untuk mengulanginya.

[Galeri aplikasi](https://github.com/10969ipan/frem-apps/blob/v1.2.0-beta.1/README.md#galeri-aplikasi) · [Perubahan lengkap](https://github.com/10969ipan/frem-apps/compare/v1.1.0-beta.1...v1.2.0-beta.1)

---

# Frem v1.1.0-beta.1

Pembaruan Frem berfokus pada tiga hal yang terasa saat memotret dan mengedit di Android. Kamu bisa **menyimpan RAW sambil langsung mengedit JPEG**, memantau cahaya lewat **histogram di atas foto**, dan tetap mengedit saat perangkat mulai panas dengan bantuan **pratinjau adaptif**.

---

## ✨ Sorotan utama

### 📷 Kamera dengan kontrol manual

- Atur ISO, kecepatan rana, fokus, dan keseimbangan putih sebelum memotret.
- Kunci pencahayaan atau fokus saat mengubah komposisi.
- Gunakan *focus peaking* untuk melihat area tajam dan pola zebra untuk mengenali bagian yang terlalu terang.
- Aktifkan **RAW + JPEG** untuk menyimpan DNG di `Pictures/Frem`. JPEG langsung terbuka di editor.

RAW memerlukan Android 10 atau lebih baru dan kamera yang mendukungnya. Pilihan zoom dan kontrol manual mengikuti kemampuan perangkat.

### 📊 Histogram langsung di editor

Histogram transparan kini berada di pojok kanan atas foto. Grafik merah, hijau, biru, dan luminans mengikuti perubahan edit tanpa mengambil ruang tambahan di luar foto.

- Pantau persentase piksel di kedua ujung rentang cahaya untuk melihat potensi hilangnya detail pada bayangan dan sorotan.
- Lihat ISO dan bukaan lensa saat informasinya tersedia.
- Perbesar atau geser foto tanpa terhalang histogram.

### ⚡ Performa adaptif

Saat perangkat memanas, memori menipis, atau tampilan mulai tersendat, Frem mengurangi beban histogram dan menyesuaikan ukuran pratinjau berikutnya. Kualitas pratinjau naik kembali secara bertahap setelah kondisi stabil.

**Resolusi dan kualitas ekspor tetap mengikuti pilihanmu.**

---

## 🖼️ Tampilan aplikasi

| Beranda | Editor | Ekspor | Pengaturan |
| :---: | :---: | :---: | :---: |
| ![Beranda](https://raw.githubusercontent.com/10969ipan/frem-apps/0cc4854eb524d6280d94f8c18db3fdef163f31de/docs/assets/previews/home.jpg) | ![Editor dan histogram](https://raw.githubusercontent.com/10969ipan/frem-apps/0cc4854eb524d6280d94f8c18db3fdef163f31de/docs/assets/previews/editor.jpg) | ![Ekspor foto](https://raw.githubusercontent.com/10969ipan/frem-apps/0cc4854eb524d6280d94f8c18db3fdef163f31de/docs/assets/previews/export.jpg) | ![Pengaturan](https://raw.githubusercontent.com/10969ipan/frem-apps/0cc4854eb524d6280d94f8c18db3fdef163f31de/docs/assets/previews/settings.jpg) |

---

## 💾 Galeri dan ekspor

- Frem membatasi jumlah pratinjau yang tersimpan di memori saat kamu berpindah foto.
- Progres ekspor dapat dipantau melalui notifikasi Android saat kamu membuka aplikasi lain.
- Pemrosesan warna saat ekspor kini dilakukan per bagian untuk membatasi penggunaan memori.

---

## 🐛 Perbaikan

- Frem mengingat pilihan bahasa dan status pengaturan awal. Setelah selesai, kamu bisa kembali ke aplikasi tanpa mengulang pemilihan bahasa.
- Kamera langsung membuka JPEG di editor saat RAW dinonaktifkan.
- Pratinjau bisa kembali ke resolusi lebih tinggi setelah beban perangkat turun, sesuai batas Mode Hemat RAM.

---

## 📲 Instalasi Android

Unduh **`frem-apps.apk`** di bagian **Assets** dan buka berkas untuk memasang pembaruan. Versi beta ini mendukung Android 7.0 atau lebih baru.

---

## 💬 Masukan selama pengujian

Jika menemukan masalah, [buat laporan](https://github.com/10969ipan/frem-apps/issues/new) dengan model perangkat, versi Android, dan langkah untuk mengulangi masalah.

[Lihat seluruh perubahan sejak v1.0.0](https://github.com/10969ipan/frem-apps/compare/v1.0.0...v1.1.0-beta.1)
