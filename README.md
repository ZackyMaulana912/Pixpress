<p align="center">
  <img src="docs/icon.png" width="128" alt="Ikon Pixpress">
</p>

<h1 align="center">Pixpress</h1>

<p align="center">
  Kecilkan ukuran file foto, PDF, dan video, atau perbesar resolusi gambar, langsung dari menu bar Mac.<br>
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

Ukuran file foto, PDF, dan video (dalam MB) sering terlalu besar saat mau dikirim lewat chat, email, atau diunggah ke formulir. Sebaliknya, gambar beresolusi rendah jadi pecah kalau diperbesar. Pixpress menyelesaikan dua hal itu tanpa membuka aplikasi lain dan tanpa mengunggah file ke internet.

- **Compress**: mengecilkan ukuran file JPEG, HEIC, PNG, WebP, dan PDF. Panjang dan lebar foto tetap sama, yang turun hanya ukuran filenya. Ada tiga pilihan: Ringan (ukuran file sekitar 25% lebih kecil), Seimbang (sekitar 45% lebih kecil), dan Maksimal (sekitar 75% lebih kecil).
- **Compress video**: video MOV dan MP4 disimpan ulang dengan format HEVC (H.265) dalam file `.mp4`. Resolusinya tetap sama, dengan pilihan Ringan, Seimbang, dan Maksimal seperti foto. Suara tetap ada, video HDR dari iPhone tetap HDR, dan video portrait tetap tegak.
- **Upscale**: memperbesar resolusi gambar 2x atau 4x dengan AI (Real-ESRGAN). Contohnya, foto 1200 x 800 piksel jadi 2400 x 1600 piksel (2x) atau 4800 x 3200 piksel (4x), dan hasilnya tetap tajam, bukan sekadar ditarik.

## Cara pakai

1. Klik ikon Pixpress di menu bar.
2. Pilih **Compress** atau **Upscale**.
3. Tarik file ke panel.

Bisa juga tanpa membuka panel: klik kanan file di Finder, lalu pilih **Services > Compress dengan Pixpress** atau **Services > Upscale dengan Pixpress**. Bisa untuk beberapa file sekaligus. Kalau menunya belum muncul, nyalakan di **System Settings > Keyboard > Keyboard Shortcuts > Services > Files and Folders**.

Mau berhenti di tengah jalan? Arahkan kursor ke file yang masih menunggu, video yang sedang diproses, atau gambar yang sedang di-upscale, lalu klik tombol batal. File yang belum selesai tidak disimpan.

Hasilnya disimpan di folder yang sama dengan nama berakhiran `-pixpress`. File asli tidak pernah diubah. Info kamera dan lokasi GPS dihapus dari hasil, kecuali kamu menyalakan opsi untuk mempertahankannya. Untuk video, opsi itu mempertahankan lokasi dan tanggal rekam saja, karena format MP4 tidak punya tempat untuk info kamera.

Format hasil gambar bisa dipilih di Pengaturan, berlaku untuk Compress dan Upscale:

- **Otomatis** (bawaan): JPEG dan HEIC tetap, PNG tanpa transparansi dan WebP jadi JPEG.
- **JPEG**: bisa dibuka di mana saja. Bagian transparan jadi putih.
- **HEIC**: ukuran file lebih kecil dari JPEG dan bagian transparan tetap, tapi belum semua perangkat Windows bisa membukanya.

## Pasang

1. Unduh file zip Pixpress terbaru dari halaman [Releases](https://github.com/ZackyMaulana912/Pixpress/releases/latest).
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
xcodebuild -project Pixpress.xcodeproj -scheme Pixpress -configuration Release -derivedDataPath build.noindex build
open build.noindex/Build/Products/Release/Pixpress.app
```

## Kredit

Fitur Upscale memakai model [Real-ESRGAN](https://github.com/xinntao/Real-ESRGAN) karya Xintao Wang dengan lisensi BSD-3-Clause.

## Lisensi

Kode Pixpress memakai lisensi [MIT](LICENSE). Model Real-ESRGAN di dalamnya tetap memakai lisensi BSD-3-Clause miliknya sendiri.
