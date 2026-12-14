# Font Rimbana

Semua font diatur di **satu tempat**: theme global `assets/ui_theme.tres`.
Script tidak menulis path font (pakai `theme_type_variation`, atau `UI.bold_font()`
di `scripts/ui.gd`). Panduan pemakaian lengkap: `PANDUAN_ASET.md` §9.

| Peran | File | Di theme |
| --- | --- | --- |
| Judul, banner, nama biome/objek, label tombol pendek, label SKOR/TERBAIK/KOIN | `hey_comic.ttf` lewat `font_judul.tres` | `Button`, `TitleLabel` |
| Teks kecil dan panjang, HUD, toast, pilihan kuis | `zt_nature_medium.ttf` | font default, `ButtonLong` |
| Penekanan: angka papan hasil, jawaban benar kuis | `zt_nature_black.ttf` | `BoldLabel` |

`font_judul.tres` = Hey Comic + cadangan ZT Nature Black. Hey Comic versi gratis
**tidak punya** angka `0` dan ``: ; * < > [ ] \ ^ _ ` { | } ~``; karakter itu otomatis
diambil dari ZT Nature Black. Angka di papan hasil seluruhnya ZT Nature Black.

## Mengganti font

1. **Lewat theme:** buka `assets/ui_theme.tres` (font judul: `font_judul.tres`) di Godot,
   ganti font, simpan. Semua layar ikut.
2. **Drop-in font teks:** taruh `ui_font.ttf` / `ui_font.otf` (atau `UI_Font.*`) di folder
   ini. `GameState` memakainya sebagai font default dan `ButtonLong`; font judul tetap.

Ukuran font per komponen diatur lewat kode/Inspector. Font baru bisa lebih lebar atau
tinggi: cek layar dengan `tools/screenshot_ui.tscn` dan `tools/screenshot_quiz.tscn`.

Dari paket font hanya file yang dipakai yang disimpan. `hey_comic.otf` (render identik
dengan `.ttf`) dan varian ZT Nature Thin / Thin Italic / Medium Italic / Black Italic
dihapus 2026-12-14, begitu juga font lama MagicSound dan Kavoon. Unduh ulang dari sumbernya
bila perlu.

---

## Keputusan lisensi tim

**Lisensi font: game diunggah ke itch.io mode Restricted, gratis, tanpa donasi. Hey Comic
dan ZT Nature dipakai dengan syarat itu. Kalau game dibuka untuk publik atau dijual, ganti
ke font berlisensi bebas (OFL) atau beli lisensi dulu.**

Atribusi: cantumkan "Hey Comic oleh Khurasan" dan "ZT Nature oleh Zelowtype" di halaman
Kredit game dan di deskripsi itch.io.

## Sumber dan lisensi

> Ringkasan ini disusun dari file yang ikut dalam paket font, metadata di dalam file font,
> dan halaman unduhan publik (dicek 2026-12-14). **Bukan nasihat hukum.** Sebelum game
> dibuka untuk publik atau dijual, pastikan lisensinya ke pembuat font.

### Ringkasan

| Font | Pemakaian pribadi | Komersial / game yang dipublikasikan | Wajib cantumkan nama pembuat? |
| --- | --- | --- | --- |
| Hey Comic | Boleh (gratis) | **Tidak**, harus beli lisensi komersial | Tidak disebut di file mana pun |
| ZT Nature | Belum pasti | **Belum pasti**; metadata menyebut lisensi komersial berbayar, termasuk *App License* untuk aplikasi | Tidak disebut di file mana pun |

Nama kedua font tetap dicantumkan di layar Kredit menu utama (`scripts/main_menu.gd`)
sebagai bentuk penghargaan, walau tidak diwajibkan secara tertulis.

### Hey Comic

- **Pembuat:** Khurasan (www.khurasan.net, khurasantype@gmail.com).
- **Metadata font:** "Copyright (c) 2019 by Khurasan. All rights reserved." dan
  "Hey Comic is a trademark of Khurasan." Versi 1.000. Izin embedding (fsType):
  *Preview & Print*.
- **File dari paket** (dipindah ke `docs/fonts/hey_comic/`, di luar folder aset):
  - `More Info.txt`: "This product free for personal use. If you want the full version and
    license for commercial use, you can purchase here:" Font Bundles
    (https://fontbundles.net/khurasan/363482-hey-comic) atau The Hungry JPEG
    (https://thehungryjpeg.com/product/3638290-hey-comic). Lalu kontak dan daftar toko
    pembuat. Tidak ada syarat atribusi.
  - `Read me please.pdf`: hanya ucapan terima kasih, daftar toko pembuat (Creative Market,
    Envato Elements, Creative Fabrica, Font Bundles, The Hungry JPEG), tautan donasi
    (paypal.me/jalembe), dan portofolio Behance. **Tidak ada teks lisensi tambahan.**
  - `Hey Comic.jpg`: gambar contoh font.
- **Halaman unduhan publik:** FontSpace menulis "Freeware, Non-Commercial"; DaFont menulis
  "Free for personal use". Lisensi komersial dijual di Creative Fabrica
  (https://www.creativefabrica.com/product/hey-comic/).
- **Kesimpulan:** gratis hanya untuk pemakaian pribadi. Game yang dipublikasikan (berbayar
  maupun gratis) sebaiknya dianggap butuh lisensi komersial atau izin tertulis dari Khurasan.
  File di folder ini adalah versi gratis yang karakternya tidak lengkap; "full version"
  berbayar kemungkinan lengkap (belum dipastikan).

### ZT Nature

- **Pembuat:** Khairunnas untuk Zelowtype (https://www.zelowtype.com).
- **Metadata font:** "Copyright © 2025 by Khairunnas for Zelowtype. All rights reserved."
  dan "ZT Nature is a trademark of Zelowtype." Versi 1.000. Izin embedding (fsType):
  *Installable* (tanpa batasan embedding).
- **Paket tidak berisi file lisensi.** Satu-satunya keterangan lisensi ada di metadata
  font (kolom *License Description*): "Commercial Font Licenses": Desktop License,
  Webfont License, **App and Epub Licenses: Embed fonts in applications and digital
  publications**, dan Enterprise Licenses.
- **Halaman resmi:** https://zelowtype.gumroad.com/l/ztnature (belum bisa dibaca otomatis,
  perlu dicek manual di browser). Situs pihak ketiga saling bertentangan: ada yang menulis
  "Personal Use Only", ada yang menulis bebas komersial.
- **Kesimpulan:** belum pasti. Metadata menunjukkan font komersial berbayar, dan game
  termasuk "aplikasi", jadi kemungkinan butuh *App License*. **Perlu dicatat dari mana
  file ini diunduh** dan lisensi yang berlaku di sana.

### Font lama (sudah dihapus)

- **MagicSound** (Imagex, 2012): metadata "Free for personal use ONLY".
- **Kavoon** (Sorkin Type Co., Viktoriya Grabowska): SIL Open Font License 1.1, bebas untuk
  pemakaian komersial.
