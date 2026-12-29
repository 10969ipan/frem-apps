# Frem AI — Cloudflare Workers AI Backend (Gratis)

Backend ringan *serverless* untuk fitur **Hapus Objek Generatif** (`@cf/runwayml/stable-diffusion-v1-5-inpainting`) dan **AI Edit Teks** (`@cf/meta/llama-3.1-8b-instruct`) di aplikasi **Frem**.

- **Biaya:** **Rp 0 / Gratis** (Cloudflare Free Plan memberi **10.000 Neurons gratis setiap hari**, reset 00:00 UTC, tanpa kartu kredit).
- **Aman untuk Play Store:** Tidak ada API key yang ditanam di dalam APK Android/iOS.

## Cara Deploy dalam 2 Menit

Pastikan **Node.js** sudah terpasang di laptop Anda, lalu jalankan di folder `d:\Frem\cloudflare-worker`:

```powershell
cd d:\Frem\cloudflare-worker
npm install
npx wrangler login
npx wrangler deploy
```

1. Saat `npx wrangler login`, browser akan terbuka — login/daftar akun **Cloudflare Gratis** lalu klik **Allow**.
2. Setelah `npx wrangler deploy` selesai, Wrangler akan menampilkan URL publik Anda, contohnya:
   ```text
   https://frem-ai-worker.namakamu.workers.dev
   ```
3. Uji cepat di browser dengan membuka `https://frem-ai-worker.namakamu.workers.dev/health` — jika muncul `{"ok":true,...}`, server AI gratis Anda sudah aktif!

## Cara Menghubungkan ke Aplikasi Frem

### Opsi A — Langsung di HP (untuk pengujian instan)
1. Buka aplikasi **Frem** → **Pengaturan** → **AI & Otomatisasi** → **Server AI Cloudflare (Gratis)** *(atau ketuk chip mode AI di halaman **Hapus Objek**)*.
2. Tempel URL Worker Anda (`https://frem-ai-worker.namakamu.workers.dev`), tekan **Simpan**.
3. Sekarang fitur **Hapus Objek** dan **AI Edit Teks** langsung memakai GPU Cloudflare Workers AI gratis!

### Opsi B — Otomatis Aktif untuk Semua User Play Store (tanpa user input apa pun)
Saat build rilis Play Store, sisipkan URL Worker lewat `--dart-define`:

```powershell
flutter build appbundle --release --dart-define=FREM_AI_WORKER_URL=https://frem-ai-worker.namakamu.workers.dev
```
Semua pengguna Play Store akan otomatis menikmati fitur AI Generatif tanpa perlu setting apa pun!
