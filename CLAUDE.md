# Pixpress

App menu bar macOS untuk compress dan upscale file lewat drag and drop. Klik ikon di menu bar, panel muncul, drop file, pilih mode Compress atau Upscale, hasil disimpan di samping file asli. Semua proses jalan lokal, tidak ada upload ke server.

## Konteks

- Mesin: MacBook Pro M5 base (RAM 16GB), Apple Silicon, macOS 26 Tahoe
- Developer menjalankan Claude Code dari terminal Antigravity
- Xcode terpasang dan dipanggil lewat `xcodebuild`, jangan minta developer membuka Xcode kecuali untuk signing atau Icon Composer
- Project memakai XcodeGen, jadi `project.yml` adalah sumber kebenaran

## Stack

- Swift 6
- AppKit untuk status item dan `NSPanel`
- SwiftUI untuk isi panel dan Settings
- Deployment target macOS 26.0 (wajib, karena Liquid Glass hanya ada di macOS 26)
- Tanpa dependency pihak ketiga, kecuali model Core ML untuk upscale

## Struktur

```
Pixpress/
  project.yml
  CLAUDE.md
  Sources/
    App/          entry point, AppDelegate
    MenuBar/      status item, PanelController (NSPanel), timer auto close
    Views/        DropZone, ModeToggle, FileRow, Settings
    Compress/     ImageCompressor, PDFCompressor
    Upscale/      Upscaler, TileProcessor, ModelLoader
    Models/       FileJob, JobState, Preset, Settings (UserDefaults)
  Resources/
    Assets.xcassets
    Info.plist
  Tests/
```

## Perintah

```bash
xcodegen generate
xcodebuild -project Pixpress.xcodeproj -scheme Pixpress -configuration Debug -derivedDataPath build build
pkill -x Pixpress; open build/Build/Products/Debug/Pixpress.app
```

Jalankan `xcodegen generate` setiap kali menambah, menghapus, atau memindah file. Jangan pernah mengedit `.xcodeproj` atau `.pbxproj` secara manual. Tambahkan `build/` ke `.gitignore`.

## Signing

- Tahap 1 sampai 3: signing lokal (`CODE_SIGN_IDENTITY = "-"`, tanpa development team)
- Kalau ada fitur yang gagal karena signing, laporkan error-nya ke developer, jangan coba mengakali

## Tahapan

Kerjakan per tahap. Setelah satu tahap selesai dan berhasil build, berhenti dan minta developer mengecek hasilnya sebelum lanjut.

### Tahap 1: Menu bar dan panel

- Status item dengan SF Symbol monokrom (template image)
- Klik membuka `NSPanel` non-activating di bawah ikon. Jangan pakai `MenuBarExtra` karena susah ditutup lewat kode
- Isi panel: toggle Compress / Upscale, drop zone, tombol Quit
- Liquid Glass memakai API resmi: `.glassEffect()`, `GlassEffectContainer`, style tombol glass. Jangan meniru efek kaca dengan blur buatan sendiri
- Drop zone berubah tampilan saat file di-hover
- Belum ada proses file, cukup tampilkan daftar file yang di-drop

### Tahap 2: Auto close

Timer default 7 detik, bisa diatur 5 sampai 10 detik. Timer hanya berjalan kalau semua kondisi ini terpenuhi:
- tidak ada file sedang diproses
- kursor tidak berada di atas panel
- tidak ada drag yang masuk ke panel

Timer reset setiap ada interaksi. Klik di luar panel atau Esc menutup panel langsung.

### Tahap 3: Compress

| Tipe | Cara |
|---|---|
| JPEG, HEIC, PNG, WebP | ImageIO (`CGImageDestination`) dengan quality sesuai preset |
| PDF | PDFKit, recompress gambar di dalam halaman. Jangan rasterize halaman berisi teks |

- Preset: Ringan, Seimbang (default), Maksimal
- Kalau hasil lebih besar atau sama dengan file asli, buang hasilnya dan tampilkan "sudah optimal"
- Jangan pernah menimpa file asli. Output pakai suffix `-pixpress` di folder yang sama
- Metadata (EXIF, lokasi) dihapus secara default, ada opsi untuk mempertahankan
- Tampilkan ukuran sebelum dan sesudah per file

### Tahap 4: Upscale

- Hanya untuk gambar. PDF atau file lain yang di-drop di mode Upscale ditolak dengan pesan jelas
- Skala 2x dan 4x
- Model Real-ESRGAN (BSD-3) dalam format Core ML
- Proses per tile (misal 512x512 dengan overlap) supaya RAM aman. Tolak output di atas 16384 px sisi terpanjang
- Jangan commit file model besar tanpa Git LFS. Tanya developer dulu soal cara distribusi model

### Nanti (jangan dikerjakan tanpa diminta)

- Compress video dengan AVFoundation
- Upscale 8x eksperimental
- Quick Action di Finder

## Aturan app

- `LSUIElement = true`, app tidak muncul di Dock
- Bundle identifier: `com.zackymaulana.pixpress`
- Hormati setting Reduce Transparency dan Increase Contrast
- Teks UI dalam bahasa Indonesia

## Aturan kode

- Tanpa emoji di kode, komentar, log, UI, maupun commit message
- Jangan pakai karakter em dash di mana pun
- Komentar singkat dalam bahasa Inggris, hanya di bagian yang tidak jelas dari kodenya
- Satu tanggung jawab per file, hindari file raksasa
- Swift 6 strict concurrency: tandai kelas UI dengan `@MainActor`, proses berat di luar main thread, jangan matikan pengecekan concurrency untuk membungkam error
- Batasi proses paralel maksimal 2 sampai 3 file. Satu file gagal tidak boleh menghentikan file lain

## Aturan commit

- Commit hanya atas nama Zacky Maulana. Jangan ubah `git config user.name` atau `user.email`
- Jangan tambahkan `Co-Authored-By`, `Generated with`, atau atribusi AI apapun di commit message maupun deskripsi PR
- Format Conventional Commits dalam bahasa Inggris, huruf kecil, tanpa titik di akhir. Contoh: `feat: add auto close timer to panel`
- Satu commit untuk satu perubahan logis
- Commit hanya setelah build berhasil
- Jangan commit `.xcodeproj`, `build/`, `.DS_Store`, file model besar tanpa Git LFS, atau file berisi secret
- Jangan push ke `main` tanpa diminta. Kerjakan di branch `feat/...` atau `fix/...`

## Alur kerja

- Commit setiap selesai satu langkah yang berhasil build
- Kalau build gagal, baca error dari output `xcodebuild`, perbaiki, build ulang
- Kalau ada keputusan yang mengubah perilaku app dan tidak tertulis di sini, tanya developer dulu
- Jelaskan hasil ke developer dalam bahasa Indonesia santai
