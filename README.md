<p align="center">
  <img src="docs/icon.png" width="128" alt="Ikon Pixpress">
</p>

<h1 align="center">Pixpress</h1>

<p align="center">
  Kecilkan dan perbesar gambar langsung dari menu bar Mac.<br>
  Tarik file ke panel, hasilnya muncul di samping file asli.
</p>

<p align="center">
  <a href="https://github.com/ZackyMaulana912/Pixpress/releases/latest"><img src="https://img.shields.io/github/v/release/ZackyMaulana912/Pixpress?label=unduh&color=1E9BB5" alt="Unduh versi terbaru"></a>
  <img src="https://img.shields.io/badge/macOS-26%20Tahoe-0B1F4D" alt="macOS 26 Tahoe">
  <img src="https://img.shields.io/badge/proses-100%25%20di%20Mac-0E6E8C" alt="Semua proses di Mac">
</p>

<p align="center">
  <img src="docs/screenshot.png" alt="Panel Pixpress: Compress, Upscale, dan Pengaturan">
</p>

## Untuk apa?

File foto dan PDF sering kebesaran saat mau dikirim lewat chat, email, atau diunggah ke formulir. Sebaliknya, gambar kecil jadi pecah kalau diperbesar. Pixpress menyelesaikan dua hal itu tanpa membuka aplikasi lain dan tanpa mengunggah file ke internet.

- **Compress**: mengecilkan JPEG, HEIC, PNG, WebP, dan PDF. Ada tiga pilihan: Ringan (sekitar 25% lebih kecil), Seimbang (sekitar 45%), dan Maksimal (sekitar 75%).
- **Upscale**: memperbesar gambar 2x atau 4x dengan AI (Real-ESRGAN), jadi hasilnya tetap tajam, bukan sekadar ditarik.

## Cara pakai

1. Klik ikon Pixpress di menu bar.
2. Pilih **Compress** atau **Upscale**.
3. Tarik file ke panel.

Hasilnya disimpan di folder yang sama dengan nama berakhiran `-pixpress`. File asli tidak pernah diubah. Info kamera dan lokasi GPS dihapus dari hasil, kecuali kamu menyalakan opsi untuk mempertahankannya.

## Pasang

1. Unduh `Pixpress-1.0.0.zip` dari halaman [Releases](https://github.com/ZackyMaulana912/Pixpress/releases/latest).
2. Buka zip-nya, lalu pindahkan `Pixpress.app` ke folder **Applications**.
3. Buka Pixpress. Karena app ini belum terdaftar di Apple, macOS akan menahannya saat pertama dibuka. Buka **System Settings > Privacy & Security**, gulir ke bawah, lalu klik **Open Anyway**. Ini cukup sekali saja.

Butuh macOS 26 Tahoe atau lebih baru. Diuji di Mac Apple Silicon.

## Build sendiri

Butuh Xcode, [XcodeGen](https://github.com/yonaskolb/XcodeGen), dan [Git LFS](https://git-lfs.com) (untuk file model AI).

```bash
git lfs install
git clone https://github.com/ZackyMaulana912/Pixpress.git
cd Pixpress
xcodegen generate
xcodebuild -project Pixpress.xcodeproj -scheme Pixpress -configuration Release -derivedDataPath build build
open build/Build/Products/Release/Pixpress.app
```

## Kredit

Fitur Upscale memakai model [Real-ESRGAN](https://github.com/xinntao/Real-ESRGAN) karya Xintao Wang dengan lisensi BSD-3-Clause.
