# Panduan Ganti Aset & Atur Scene

## 1. Placeholder yang bisa diedit

Hampir semua latar dan properti sekarang berupa node **ColorRect** dengan
script `scripts/placeholder.gd` (class `Placeholder`). Blok warna ini bisa
langsung digeser, diubah ukurannya, dirotasi, dan diwarnai di editor Godot.

Cara memakai:

| Ingin dilakukan | Caranya |
| --- | --- |
| Geser / ubah ukuran | Pilih node di scene, lalu drag atau tarik handle di viewport 2D. |
| Ganti warna | Inspector → **Color**. |
| Ganti dengan gambar | Inspector → properti **Art** → *Load* PNG. Blok warna lama tetap tersimpan sebagai cadangan. |
| Atur warna gambar | Properti **Art Modulate**. |
| Kembali ke blok warna | Kosongkan properti **Art**. |

Catatan:

- Gambar **Art** ditampilkan oleh child `ArtPreview` yang dibuat otomatis saat
  game berjalan, jadi child itu tidak tersimpan di file `.tscn`.
- Filter tekstur placeholder memakai **Nearest**. Ganti lewat Inspector node
  bila ingin gambar halus.
- Jangan mengubah nama node yang dipakai skrip (daftar ada di bawah). Posisi,
  ukuran, warna, rotasi, dan **Art** aman diubah.

### Objek dinamis (rintangan, api, sampah, konfeti)

Objek yang muncul berkali-kali tidak dibuat dari kode, tetapi dari **prototipe**
di scene:

- Prototipe disembunyikan otomatis saat game berjalan, lalu diduplikasi.
- Ubah tampilan prototipe (warna/Art/ukuran) → semua objek yang muncul ikut
  berubah.
- Posisi kemunculan diatur lewat node **Marker2D** atau node **Spots**.

### Splash awal (`scenes/splash.tscn`)

Tampil sebelum menu utama: latar hitam dengan teks "Kebangkitan MV3" yang
fade in sambil membesar halus, lalu "mempersembahkan" muncul di bawahnya dengan
fade, lalu keduanya fade out dan pindah ke `main_menu.tscn`. Scene ini
didaftarkan sebagai `run/main_scene` di `project.godot`. Klik/tombol apa pun
melewati splash dan langsung ke menu.

| Yang ingin diubah | Caranya |
| --- | --- |
| Teks atas | Buka `scenes/splash.tscn` → node `Center/VBox/TitleLabel` → ubah `Text`. |
| Teks bawah | Node `Center/VBox/PresentLabel` → ubah `Text`. |
| Font / ukuran / warna teks | Pilih label di Inspector (`Theme Overrides`). |
| Warna latar | Node `Background` (ColorRect) → `Color`. |
| Animasi | `scripts/splash.gd`: fade memakai `TRANS_SINE` + `EASE_IN_OUT`; teks atas juga membesar halus (`TRANS_CUBIC` + `EASE_OUT`) dari skala 0.96 ke 1 lewat node `Center`. |
| Durasi | Pilih node root `Splash` → Inspector (`Fade In` 1,4; `Delay Before Present` 0,55; `Present Fade In` 1,1; `Hold` 1,8; `Fade Out` 1,3 dtk; total ±6,2 dtk). |

### Intro pembuka menu utama (`scripts/main_menu.gd`)

Hanya diputar sekali saat game baru dibuka: splash menyetel
`GameState.play_menu_intro = true`, menu utama memakainya lalu mengosongkannya.
Kembali ke menu dari peta/mini-game tidak memutar intro lagi.

Urutan (relatif setelah splash):

1. 0-1,5 dtk: dedaunan menutup layar tersibak ke kiri dan kanan.
2. 1,5-2,5 dtk: logo **RIMBANA** membal masuk (`TRANS_BACK`, `EASE_OUT`) +
   suara kicau burung.
3. 2,5-2,85 dtk: logo bergeser ke posisi logo di `main_menu_bg.png`.
4. 2,85-3,4 dtk: logo intro memudar (menyatu dengan logo bawaan latar) dan
   tombol PLAY/SETTING/EXIT/KREDIT fade in.

Selama intro, tombol tidak bisa ditekan. Tap/klik/tombol apa pun melompat ke
keadaan akhir menu, dan input itu ditelan supaya tidak menekan tombol menu.

| Yang ingin diubah | Caranya |
| --- | --- |
| Gambar dedaunan | `LEAF_TEXTURE` (sekarang `assets/ui/screens/Foreground 1.png`, dipotong dua dan dicerminkan). |
| Logo intro | `assets/ui/logo_rimbana.png` (dipotong dari `main_menu_bg.png`, latar transparan). Kalau gambar latar diganti, potong ulang logo ini. Tanpa file ini, intro memakai teks `RIMBANA` dengan font judul. |
| Peredupan latar | `INTRO_DIM_ALPHA` (0,72) supaya logo bawaan di gambar latar tidak terlihat dobel saat logo intro tampil. |
| Suara kicau | ID `bird_chirp` (lihat `AudioManager.SFX_FALLBACKS`, sementara memakai `notification.wav`). |
| Posisi akhir logo | `LOGO_TEX_RECT` (kotak logo dalam piksel `main_menu_bg.png`, 2880x2048) dihitung otomatis mengikuti node `Background`. |
| Jeda tiap bagian | Angka di `_play_intro()` (`create_timer`, durasi tween). |

**Aset yang perlu dibuat:** suara kicau burung asli
(`assets/audio/sfx/bird_chirp.ogg` atau `.wav`); sekarang memakai
`notification.wav` sebagai placeholder. Opsional: gambar tirai daun khusus
(dua gambar setengah layar) kalau ingin daunnya lebih rapat dari `Foreground 1.png`.

## 2. Menu Utama (`scenes/main_menu.tscn`)

| Yang ingin diubah | Caranya |
| --- | --- |
| Gambar latar | Timpa `assets/ui/main_menu_bg.png` (sekarang 2880x2048, rasio 45:32). Node `Background` (TextureRect, `stretch_mode` = keep aspect covered) diskalakan **cover** selebar layar 640: tingginya 455 px, digeser ke atas lewat `offset_top` = -65 (langit dipotong 65 px, rumput bawah 30 px; `offset_bottom` = 455 - 360 - 65 = 30,111). Gambar pengganti dengan rasio lain: hitung ulang kedua offset dan geser tombol papan. |
| Tombol PLAY / SETTING / EXIT | Node `Planks/PlayButton`, `Planks/SettingButton`, `Planks/ExitButton` (y atas 129 / 190 / 253, sudah ikut geseran latar -65). Area tombol menutupi seluruh papan (ekor sampai ujung panah) dan `rotation` mengikuti kemiringan papan; `pivot_offset` = tengah badan papan. Teks tombol dikosongkan (`text = ""`); labelnya memakai gambar di node anak `Art` (TextureRect, `expand_mode` ignore size, `stretch_mode` keep aspect centered, `texture_filter` linear). Atur posisi/ukuran gambar lewat offset `Art` di Inspector. `text_margin_left` / `text_margin_right` hanya dipakai untuk teks cadangan/versi web. |
| Gambar tombol | `assets/ui/buttons/btn_menu_play.png` (169x88), `btn_menu_setting.png` (248x62), `btn_menu_exit.png` (161x77); PNG transparan, sudah termasuk bayangan. Timpa dengan nama sama, atau ganti `texture` di node `Art` tiap tombol. |
| Versi web | Bila `GameState.is_web()`, papan EXIT menyembunyikan `Art` dan menampilkan teks `FULLSCREEN` (font theme, `WEB_FULLSCREEN_FONT_SIZE` = 22). |
| Font tombol | Label papan memakai gambar `Art`; font judul theme (Hey Comic, lihat §9) tetap dipakai untuk teks `FULLSCREEN` versi web, KREDIT, dan popup. Tidak ada path font di `scripts/main_menu.gd`. |
| Ukuran font | Ukuran gambar tombol diatur lewat offset node `Art` di `scenes/main_menu.tscn`. Konstanta `PLANK_FONT_SIZE` (24) dipakai untuk teks cadangan/`FULLSCREEN`, `CREDITS_FONT_SIZE` (24) untuk tombol KREDIT, `POPUP_TITLE_FONT_SIZE` (28) untuk judul popup. |
| Warna teks | Warna gambar tombol ada di PNG `Art`; konstanta `INK`, `INK_HOVER`, `INK_PRESSED`, `CREAM_OUTLINE`, `SHADOW` di `scripts/main_menu.gd` dipakai untuk teks cadangan/`FULLSCREEN`. |
| Efek hover | `_on_plank_hover()` di `scripts/main_menu.gd`: tombol membesar (1.08x), menyala, dan bergoyang halus. Efek tekan ada di `_on_plank_down/up`. |
| Kredit | Tombol kecil `KREDIT` di kiri bawah (`CreditsButton`, y 317-347). Isi popup ada di `SettingsPopup.open_credits()` (`scripts/settings_popup.gd`), sama dengan tombol Kredit di popup Pengaturan. **Wajib ditambahkan:** sumber + lisensi gambar stok tunas intro (`tunas_1..4.png`), link menyusul dari tim. |

Catatan:

- Gambar latar sudah memuat judul **RIMBANA** dan papan kayu kosong, jadi label
  tombol (`Art`) ditempel di atas papan. Versi web menampilkan teks FULLSCREEN.
- Area desain menu **640 x 360** (16:9), jendela **1440 x 810**, sama dengan semua layar
  lain. Ukuran jendela tidak lagi berganti saat pindah menu ↔ gameplay.
  (`GameState.apply_menu_window()` dipertahankan namanya, isinya sama dengan
  `apply_game_window()`.)
- Potongan 65 px dipilih supaya yang penting tetap utuh: logo RIMBANA 39 px dari
  tepi atas, papan EXIT 47 px dari tepi bawah, Binar dan KREDIT utuh, dan tepi
  atas jatuh di celah antarburung (tidak ada burung terbelah). Rinciannya di
  komentar atas `scripts/main_menu.gd`.
- Cek: `screenshot_ui --only=menu` (logo, papan, Binar, KREDIT di dalam layar;
  juga memotret perpindahan menu → intro, `ui_<tag>_menu_ke_intro_1..4.png`).
- **SETTING** membuka popup Pengaturan (lihat di bawah). **EXIT** menutup game.

### Popup Pengaturan (`scenes/settings_popup.tscn`, `scripts/settings_popup.gd`)

Satu komponen untuk menu utama (SETTING), peta (`TopBar/SettingButton`), dan tombol
**Pengaturan** di menu Jeda explore + semua mini-game. Ubah di sini saja. Acuan:
`docs/mockups/settings.png`.

Dua versi, dipilih lewat `SettingsPopup.open(parent, style)`:
- **Lengkap** (`Style.LENGKAP`, hanya menu utama, `main_menu.gd`): papan gantung dengan dahan
  dan semak; dahan ditambatkan ke tepi kiri layar (tepi kiri mockup di x = 0) supaya ujung
  potongannya di luar layar; tingginya ikut papan seperti di mockup; peredupan 35%.
- **Ringkas** (`Style.RINGKAS`, bawaan: peta, explore, mini-game): tanpa dahan dan semak; papan
  kayu kecil "Pengaturan" di tengah tepi atas papan (kotak `Button` "normal" dari theme, sama
  dengan banner nama biome); peredupan 55%.
- Di kedua versi, bagian papan yang padat (`BOARD_VISIBLE`, tanpa bayangan semi-transparan di
  kanan-bawah PNG) tepat di tengah area yang terlihat (ukuran popup = parent), dihitung ulang
  saat ukurannya berubah (`_layout()`).

| Yang ingin diubah | Caranya |
| --- | --- |
| Papan nama, papan isi, tombol X | Timpa `assets/ui/settings/settings_sign.png`, `settings_board.png`, `btn_close.png` (nama sama). Kalau komposisi gambarnya berubah, perbarui `SIGN_RECT`, `SIGN_FACE`, `BOARD_RECT`, `CLOSE_RECT`. Import memakai mipmap karena gambar diperkecil. |
| Posisi isi | Konstanta `*_RECT` dalam **piksel mockup** (2880x2048), diubah oleh `screen_rect()` (skala 360/2048) ke koordinat "Frame"; `_layout()` menggeser Frame supaya `BOARD_VISIBLE` di tengah. X, ikon, slider, tombol, dan papan judul ikut papan. Papan gantung: x dari tepi kiri layar, y ikut papan (dijepit `SIGN_TOP_MARGIN` dari atas di layar pendek). |
| Tulisan "Pengaturan" | Lengkap: `TITLE_TEXT`, `TITLE_FONT_SIZE` (17), `TITLE_COLOR` di muka papan gantung. Ringkas: papan kecil `PLANK_HEIGHT` (32), `PLANK_FONT_SIZE` (18), `PLANK_PAD_X`, `PLANK_CENTER_Y` (pusat papan 4 px di bawah tepi atas papan isi, tidak menutupi kertas). Font judul (Hey Comic) lewat `TitleLabel`. |
| Ikon musik / efek | `SOUND_ICONS`: `assets/ui/buttons/btn_sound.png` / `btn_speaker.png`; versi bisu `btn_mute_music.png` / `btn_mute_sound.png` tampil saat volume 0. Klik ikon = bisu, klik lagi = kembali ke volume terakhir. |
| Slider | `scripts/volume_slider.gd` (`VolumeSlider`) dari aset Figma `assets/ui/settings/slider_track.png` (800x200, bingkai putih 14, lubang radius 55) dan `slider_fill.png` (730x136, radius 40), keduanya `NinePatchRect` (margin kiri/kanan = radius `TRACK_RADIUS` 70 / `FILL_RADIUS` 40, atas/bawah 0). Isi berjarak `FILL_INSET` 32 px aset (bilangan bulat) dari tepi luar jalur di keempat sisi; panjang isi = 80 + sisa x nilai; 0 = isi disembunyikan. Bayangan = salinan jalur diwarnai #b2b0af, geser `SHADOW_OFFSET_PX` (6, 9) px aset. Ketiganya di dalam Node2D "Art" yang membawa skala (posisi bulat dalam px aset, jadi tidak dibulatkan snap Control); tekstur diberi pinggiran transparan `EDGE_PAD` dan bagian tengah isi diperkecil ke `FILL_CENTER_PX` saat dimuat (`padded_texture()`), supaya tepi halus dan tebal coklat sama. Ganti aset: timpa PNG dengan nama sama; bila ukuran/radius berubah, perbarui konstanta itu. 0-100 langkah 10; klik, ketuk, atau tarik (memilih langkah yang ujung isinya terdekat); panah kiri/kanan setelah diklik. Slider Efek memutar `ui_click` sebagai contoh volume. |
| Tombol Kredit / Cara Main | Bingkai digambar `SettingsPopup.draw_frame_box` (konstanta `BOX_*`), warna `BUTTON_*`, font judul 15 px. Isi Kredit: `SettingsPopup.open_credits()`. Isi Cara Main: `HOWTO_KEYBOARD` / `HOWTO_TOUCH`; versi sentuh dipakai bila input terakhir sentuhan (`SpeechBubble.touch_mode`). Kalau kontrol game berubah, perbarui teksnya. |
| Cara menutup | Tombol X (area klik 40 px), Esc / P, atau klik di luar papan (papan gantung dan papan judul dihitung bagian popup). Popup memancarkan sinyal `closed`. Popup Kredit / Cara Main ditutup lebih dulu dengan cara yang sama. |
| Peredupan | `DIM_LENGKAP` (hitam 35%, menu utama) dan `DIM_RINGKAS` (hitam 55%, supaya HUD di belakang tidak mengganggu). Latar buram di mockup sengaja tidak dipakai. |

- Volume tersimpan di save (`settings`: `music_volume`, `sfx_volume`, `music_last`,
  `sfx_last`) lewat `AudioManager.set_volume()` / `toggle_mute()`. Save lama
  (nyala/mati) otomatis jadi 100/0.
- Dari menu Jeda: game tetap jeda; menu Jeda disembunyikan selama popup terbuka dan tampil
  lagi saat ditutup (`_open_settings()` di `explore.gd` dan `minigame_base.gd`).
- Tes: `<godot> --path . res://tools/screenshot_settings.tscn` (`pengaturan: masalah: 0`).
  Termasuk cek kedua versi (ujung dahan di luar layar, papan judul di tengah, peredupan), jarak
  papan ke keempat tepi layar diukur dari piksel (`settings_<tempat>_tengah.png`, peredupan
  sementara magenta lalu hijau), dan slider di 10/50/100 (`settings_peta_slider_*.png` +
  `_zoom.png`: tebal coklat atas/bawah/kiri/kanan dan diagonal di sudut sama, tanpa celah).
  Volume tersimpan: jalankan sekali dengan `-- --simpan`, lalu sekali lagi dengan `-- --cek`
  (proses baru); `--cek` mengembalikan save seperti semula.

## 3. Peta (`scenes/map.tscn`)

| Yang ingin diubah | Caranya |
| --- | --- |
| Gambar latar peta | Pilih node **Map** → Inspector → **Background** → *Load* gambar, atau timpa `assets/placeholders/map_background.png`. |
| Font UI peta | Ikut theme global (§9). Nama zona (`biome_zone.tscn`, node `Content/Title`) memakai variasi `ZoneTitleLabel` (Hey Comic dipertebal); "Terkunci" (`LockOverlay/VBox/LockLabel`) memakai `TitleLabel`; status dan koin memakai font teks. |
| Ikon koin | Timpa `assets/ui/icons/coin.png` (otomatis dipusatkan di kotak 20×20). |
| Tombol Setting | Node `TopBar/SettingButton` (pojok kanan atas, ukuran sama dengan Shop 72×62). Geser di viewport. Membuka popup pengaturan bersama. |
| Tombol Menu Utama | Node `TopBar/MainMenuButton` di pojok kiri atas: cermin tombol gerigi (72×62, x 8 = jarak gerigi ke tepi kanan, y 4 sama dengan gerigi, efek hover/tekan sama). Ikon digambar child `HomeIcon` (script `gear_icon.gd`, `symbol` = Rumah): papan oranye, bingkai cokelat, rumah krem. Membuka konfirmasi Ya/Batal (`scripts/confirm_popup.gd`) "Kembali ke menu utama? Progresmu sudah tersimpan."; Ya menyimpan lalu ke menu utama. Cek: `tools/screenshot_map.tscn` (`masalah layout: 0`, termasuk tidak menimpa judul). |
| Ikon Setting / Menu Utama | Taruh `assets/ui/buttons/btn_setting.png` (gerigi) / `btn_main_menu.png` (rumah), otomatis dipakai (dipusatkan, rasio dijaga) tanpa ubah kode. Selama file belum ada, `GearIcon` / `HomeIcon` menggambar papan kayu + roda gigi / rumah. Kalau salah satu diberi gambar, beri juga yang lain supaya gayanya tetap sama. |
| Posisi zona | Pilih **Zones/ZoneHujan**, **ZoneSabana**, atau **ZoneMangrove** → drag di viewport. |
| Ukuran zona | Tarik handle, atau atur `offset_left/top/right/bottom`. |
| Gambar zona | Timpa `assets/sprites/map/zones/zone_hujan.png`, `zone_sabana.png`, `zone_mangrove_locked.png` (nama tetap). Versi sekarang dari nastitiayyu: tanpa bingkai putih dan **tanpa tulisan nama**. Versi lama berbingkai dicadangkan di `C:\Users\zahyr\documents\rimbana_cadangan_aset\zona_lama\`. Ikon ini juga dipakai layar kuis (`"zone_icon"` di `biome_data.gd`). Bila gambar diganti, perbarui `ART_USED_RECTS` di `biome_zone.gd` (kotak isi gambar, cadangan untuk web); `tools/screenshot_map.tscn` memberi tahu angka yang benar. |
| Bayangan ikon zona | Supaya ikon (tanpa bingkai putih) tidak tenggelam ke tanah peta, `biome_zone.gd` membuat dua node lewat kode di belakang `Art`: `ArtShadow` (siluet gambar diburamkan, shader `assets/shaders/zone_shadow.gdshader`) dan `GroundShadow` (elips gradasi di dasar gambar). Gambar yang isinya menyentuh tepi bawah kanvas (rumput `zone_sabana.png` terpotong lurus) dipudarkan 8% bagian bawahnya (`assets/shaders/fade_bottom.gdshader` di `Art`). Atur lewat konstanta `SHADOW_*`, `GROUND_SHADOW_*`, `BOTTOM_FADE`. Bayangan berhenti di atas nama zona; `clip_contents` zona dimatikan saat main supaya bayangan tidak terpotong (area klik tetap kotak zona). Shader hanya memakai fitur dasar GLSL ES 3.0 (aman untuk export web/HP). Cek: `tools/screenshot_map.tscn` (pose diam/hover/tekan: bayangan dan gambar tidak mengenai label atau titik-titik jalur). |
| Nama zona | Properti **Zone Title** di tiap zona (`map.tscn`): "Hutan Hujan Tropis", "Hutan Sabana", "Hutan Bakau". Gaya mirip tulisan di ikon lama: cokelat `#754018`, outline putih 4, bayangan tipis, 11 px (`Content/Title` di `biome_zone.tscn`). 11 px dipilih karena "Hutan Hujan Tropis" pas selebar zona Hujan (107 px; zona memotong isi di luar kotaknya). Bila nama diisi, kotak gambar diperpendek setinggi nama + status (`_layout_content()` di `biome_zone.gd`), jadi nama jatuh di tempat tulisan lama dan status tetap di bawahnya. |
| Warna zona | Properti **Accent**. |
| Tambah zona | Klik kanan **Zones** → *Instantiate Child Scene* → `scenes/biome_zone.tscn`, isi `Biome Id` dan `Zone Title`. |

Catatan:

- **Mangrove dikunci keras** dan tidak bisa dibuka sama sekali. Kuncinya ada di
  `scripts/game_state.gd` (`MANGROVE_ALWAYS_LOCKED = true`). Ubah ke `false`
  kalau konten mangrove sudah siap dirilis. Selain lewat peta, `explore.gd`
  juga menolak membuka scene mangrove secara langsung.
- **Ditunda: Mangrove sengaja dikunci.** Aset Mangrove berikut tidak ditunggu dari desainer
  sampai Mangrove dibuka:
  - ikon zona terbuka `assets/sprites/map/zones/zone_mangrove.png` (peta dan kuis sementara
    memakai `assets/placeholders/zone_mangrove.png`; setelah file ada, ganti juga `"zone_icon"`
    mangrove di `biome_data.gd`);
  - sprite kuis `assets/sprites/plants/bakau_merah.png`, `assets/sprites/animals/bekantan.png`,
    `assets/sprites/plants/api_api.png` (kartu jawaban memakai ikon zona sampai ada);
  - papan penanda, latar (parallax), tanah, objek explore, dan mini-game sampah.
- Ikon gembok ada di node `LockOverlay/LockIcon`.
- **Dua keadaan peta:** awalnya gersang (`island_tandus.png`). Peta baru mulai
  menghijau (`island_hijau.png`) setelah pemain membeli **bibit dan pupuk**,
  lalu bertahap makin hijau sesuai kesuburan.
- **Satu jenis bibit untuk semua area:** tekstur pohon hidup diatur lewat
  `Tree Textures` pada node **Map** (satu set, tidak lagi per jenis pohon).
  Setiap bibit menggantikan satu pohon mati dan diisi bergiliran ke
  `SlotsHujan`, `SlotsSabana`, lalu `SlotsMangrove`, supaya ketiga area tumbuh
  bersamaan. Slot yang belum terisi tetap menampilkan pohon mati.
- Tombol zona hutan membesar/miring saat hover dan mengecil saat diklik.
  Mangrove yang terkunci bergetar saat diklik sebagai isyarat tidak bisa masuk.

## 4. Penjelajahan (`scenes/explore.tscn`)

Semua latar, pohon, dan properti biome adalah node ColorRect di bawah
`Placeholders`:

| Grup node | Isi |
| --- | --- |
| `Sky`, `Hills/Hill1..8`, `Horizon` | Langit dan perbukitan. Warna di-tint otomatis sesuai biome. |
| `Soil`, `GroundTop`, `Water` | Tanah, permukaan tanah, dan air (khusus mangrove). |
| `GroundArt/Sabana` | Tanah bertekstur (`tiles/figma/tile_top_middle.png`, diulang sepanjang level, ikut bergulir). Tambah child bernama `Hujan`/`Mangrove` untuk bioma lain; `GroundTop` otomatis disembunyikan bila ada. |
| `GroundArt/Hujan` | Tanah 3 potong `tiles/ground_hujan_left/mid/right.png` (satuan anak = piksel gambar, skala di node `Hujan`). `Left` di awal level, `MidClip/Mid` diulang (texture repeat) 36x, `Right` di akhir setelah gerbang. `MidClip` memotong 12 baris teratas dan menutupi 24 kolom terakhir `Left` agar tidak muncul garis di sambungan. Garis rumput (baris 80 gambar) = permukaan collision y=324. |
| `Backdrop/Hujan/BG_Decor`, `Middle_Decor`, `Foreground` | Parallax Hutan Hujan 3 lapis dari `assets/ui/screens/BG_Decor 1.png`, `Middle_Decor 1.png`, dan `Foreground 1.png` (urutan belakang → depan). Tiap lapisan punya salinan `A`/`B`; `B` dicerminkan agar sambungan mulus. Kecepatan gulir diatur di `HUJAN_PARALLAX_FACTORS` (`scripts/explore.gd`). |
| `Backdrop/Sabana/01..05` | Parallax Sabana 5 lapis: `01 Sky 1.png` (paling belakang), `02 Distant hills 1.png`, `03 Middle savanna 2.png`, `04 Foreground acacias 2.png`, `05 Near grasses 2.png` (paling depan). Tiap lapisan punya dua salinan `A`/`B`; `B` dicerminkan agar sambungan mulus. Tepi kanan gambar dipotong 3 px lewat `AtlasTexture` di scene supaya tidak muncul garis gelap di sambungan. Kecepatan gulir diatur di `PARALLAX_FACTORS` (`scripts/explore.gd`). |
| `Mist/Mist1..6` | Kabut tipis. |
| `Decor/Decor01..14` | Pohon latar belakang (`Trunk`, `Canopy`, `Grass`). Satu set dipakai untuk semua biome dan di-tint otomatis. |
| `Props/Hujan`, `Props/Sabana`, `Props/Mangrove` | Properti khas tiap biome. Hanya grup biome aktif yang ditampilkan. |
| `Gate` | Gerbang akhir level = gapura batu `ArtSprite` (`assets/sprites/explore/gate_finish.png`) dengan cahaya `Glow` di belakangnya. Titik node = tengah lubang di permukaan tanah; posisinya menentukan akhir level. Rincian di "Gapura akhir level" di bawah. |
| `GroundCollision`, `LeftWall`, `PlayerStart` | Collision dan titik awal pemain. Aman digeser. |

Catatan:

- Objek dialog (3 per biome) dibuat dari data di `scripts/biome_data.gd`; posisi
  x-nya diatur lewat `GameState`/`biome_data` dan area dialog.
- Papan penanda tiap objek = Sprite2D `Props/<Biome>/<Objek>/Sign` (gambar
  `assets/sprites/signs/penanda_*.png`). Lebar tampil ~80 px desain: skala 0.2 untuk
  gambar ~400 px (penanda_2/3/4/6), 0.1 untuk gambar ~800 px (penanda_1 versi baru).
  Bila export penanda berubah ukuran, sesuaikan `scale` node `Sign` (tutup Godot dulu).
- Ikon tanda tanya di atas objek memakai `assets/ui/icons/question_mark.png`
  (diganti lewat `QUESTION_MARK_PATH` di `scripts/explore.gd`). Ukurannya
  diatur oleh `QUESTION_MARK_SIZE`; jika file tidak ada, dipakai lingkaran + "?"
  sebagai cadangan.
- Popup info objek berbentuk **gelembung bicara** (`scripts/speech_bubble.gd`,
  dibuat lewat kode, tidak ada node di scene). Muncul otomatis saat pemain masuk
  area objek dan hilang saat keluar area. Tidak ada tombol "Tutup"; pemain tetap
  bebas berjalan.
  - **Gambar di kiri gelembung** = tekstur node `ArtSprite` milik objek
    (`Props/<Biome>/<Objek>/ArtSprite`). Ganti gambar objek = gambar di gelembung
    ikut berubah. Objek tanpa `ArtSprite` (mis. `TallGrass`) memakai huruf awal
    nama sebagai placeholder.
  - **Ujung ekor** menunjuk ke sisi atas `ArtSprite` (atau ColorRect tertinggi bila
    tanpa gambar). Gelembung dijepit di dalam layar dan di bawah baris HUD.
  - Teks maksimal 3 baris per halaman, dipecah per kalimat; nomor halaman `1/2`
    di kiri bawah. Lanjut: klik/tap gelembung atau Enter/E.
    Dengan voice over, ketikan dan pergantian halaman mengikuti voice; tanpa voice
    (sudah didengar / Efek Suara mati) halaman hanya pindah saat ditekan.
  - Petunjuk kanan bawah: `[E] Lewati` saat mengetik, `[E] Lanjut ▶` (kedip pelan)
    bila masih ada halaman, hilang di halaman terakhir. Bila input terakhir berupa
    sentuhan: "Ketuk untuk lewati / lanjut" tanpa ikon E (`SpeechBubble.touch_mode`).
  - Tutorial sekali "Tekan E atau klik gelembung untuk lanjut" (sentuh: "Ketuk
    gelembung untuk lanjut") saat gelembung pertama muncul; hilang setelah tekan
    pertama dan dicatat di save (`bubble_tutorial_seen`, di-reset saat New Game).
  - Menu Jeda menjeda ketikan dan voice over explore (objek, petunjuk, gerbang)
    di posisinya; keluar ke peta / menu utama / Ulangi menghentikan voice.
  - Ukuran, warna, dan kecepatan diatur di konstanta atas `speech_bubble.gd`
    (`WIDTH`, `TEXT_SIZE` = 15 sama dengan teks soal kuis, `BG`, `TYPE_LEAD`, ...).
  - Cek layout: `screenshot_ui --only=bubble` (cetak `masalah layout: N`, target 0).
- **Menu Jeda** (explore dan semua mini-game): Lanjutkan, Pengaturan, Keluar ke
  Peta, Menu Utama. Kedua tombol keluar memakai popup konfirmasi yang sama
  (`scripts/confirm_popup.gd`, tombol Ya / Batal). Esc/P saat konfirmasi
  terbuka = Batal.
- **Ikon Ulangi** (explore dan semua mini-game, `scripts/retry_button.gd`,
  `RetryButton.add_beside()`): tombol gambar `assets/ui/results/btn_retry.png`
  di kiri tombol Jeda, setinggi Jeda (explore 32 px, mini-game 35 px), jarak
  `GAP` 6 px. Hover membesar, ditekan menggelap (`UI.image_button`, sama dengan
  tombol papan hasil). Klik → konfirmasi "Ulangi level ini?" (Ya / Batal), game
  dijeda selama konfirmasi terbuka; Ya = mulai ulang level, Batal / Esc = lanjut
  main. Tidak aktif saat menu Jeda, gerbang, atau briefing terbuka.
- **HUD atas** (dibuat lewat kode di `_build_hud()`): kapsul koin di kiri atas (latar gelap
  semi-transparan `HUD_CAPSULE_BG`, ikon `coin.png` + angka font teks ZT Nature), tombol
  Jeda di kanan atas, sejajar dan setinggi kapsul (`HUD_TOP`, `HUD_HEIGHT` = 32 px; kalau teks Jeda
  butuh lebih tinggi, kapsul ikut). Nama biome tampil sebagai banner papan kayu kecil di tengah atas
  saat masuk biome, lalu memudar (`NAME_BANNER_HOLD`, `NAME_BANNER_FADE`), dan menjadi judul menu
  Jeda explore. Teks petunjuk ada di bawah baris HUD. Ikon Ulangi di kiri Jeda (lihat di atas).
- **Briefing mini-game** (popup sebelum gerbang): tombol "Ganti Kartu", "Mulai", dan "Kembali"
  setara: papan kayu, Hey Comic, font 14, tinggi 34, selebar panel (`BRIEFING_BUTTON_FONT`,
  `BRIEFING_BUTTON_SIZE` di `scripts/explore.gd`).
- Panjang level dan posisi gerbang ada di konstanta `scripts/explore.gd`
  (`GATE_X`, panjang tanah). Kursor/tombol HUD tetap di layar.
- Batas kamera per biome: `CAMERA_EDGE_INSET` di `scripts/explore.gd` = [kiri, kanan] px yang
  dipotong dari ujung level (0..`LEVEL_LENGTH`). Hutan Hujan [7, 8]: `ground_hujan_left.png` dan
  `ground_hujan_right.png` punya sisi tanah hitam ±7 px di ujungnya (63/64 kolom gambar x skala
  0.110279), jadi kamera berhenti sebelum sisi itu. `LeftWall` ikut digeser sejauh batas kiri saat
  game berjalan (di scene tetap x -16), jadi Binar berhenti tepat di tepi layar. Sabana/Mangrove
  [0, 0]. Kalau gambar tanah diganti tanpa sisi hitam, set Hujan ke [0, 0]. Cek:
  `screenshot_binar --only=tepi` (tepi layar tidak hitam, start tidak bergeser).

### Ukuran Binar (`scenes/player.tscn`, `scripts/player.gd`)
- Satu angka: `VISUAL_SCALE` di `player.gd` (sekarang **1.5**; 1.0 = ukuran awal, tinggi 63 px).
  Saat game berjalan `apply_visual_scale()` menghitung semuanya dari angka itu:
  skala sprite (0.18 x skala), **ukuran** collision (36x64 x skala, bukan scale node fisika),
  bayangan (0.5 x skala), kecepatan jalan dan lompat (x akar skala, jadi tinggi lompatan x skala),
  dan kecepatan animasi (/ akar skala, supaya kaki tidak terlihat meluncur).
- Kaki selalu di `FOOT_Y` = 34 px di bawah titik pusat node, jadi `PlayerStart` dan spawn tidak perlu
  digeser saat skala diganti. Nilai di `player.tscn` hanya pratinjau editor (disamakan untuk 1.5).
- Filter sprite dan bayangan: Linear + mipmap (`texture_filter = 4`, `.import` mipmap menyala),
  karena sprite 415x470 diperkecil jauh dan Nearest membuat garisnya bergerigi.
- Gelembung info tidak pernah menutupi kepala Binar saat berdiri (`BUBBLE_HEAD_GAP` di `explore.gd`).
- Cek: `tools/screenshot_binar.tscn` (`--only=filter,explore,runner,gapura,tepi`, target `binar: masalah: 0`).

### Gapura akhir level (`Placeholders/Gate`)
- `Gate/ArtSprite`: Sprite2D `gate_finish.png` (1468x1226), skala **0.18** (tampil ±257x214 px),
  filter Linear + mipmap (`texture_filter = 4`, `.import` mipmap menyala). `centered` mati dan
  `offset = (-670, -1198)`: piksel gambar (670, 1198) = tengah lubang dan dasar batu, jatuh tepat di
  titik node `Gate` (x = `GATE_X` 3120, y = tanah 324). Lubang ±128 px, ±32 px di atas kepala Binar
  1,5x saat berdiri. Saat melompat kepala Binar lewat di depan batu atas (disengaja: gapura latar).
- `Gate/Glow`: cahaya hangat di lubang = Sprite2D `GradientTexture2D` radial dengan
  `CanvasItemMaterial` blend Add, di belakang `ArtSprite` (hanya terlihat lewat lubang). Denyut alpha
  diatur `GATE_GLOW_ALPHA_MIN/MAX` dan `GATE_GLOW_PULSE_SEC` di `scripts/explore.gd`.
- Binar selalu di depan gapura karena pemain ditambahkan setelah `Placeholders`.
- Warna per biome: `GATE_TINTS` di `scripts/explore.gd` (Hujan putih = warna asli, Sabana `#E8D9A8`
  lebih hangat/kering). **Gapura Sabana khusus masih menunggu desainer**: bila ada, ganti
  `ArtSprite.texture` per biome di `_build_gate()` dan set warna Sabana ke `Color.WHITE`.
- Ganti gambar dengan ukuran kanvas lain: atur ulang `offset` (titik tengah lubang + dasar batu dalam
  piksel gambar) dan skala, lalu cek `screenshot_binar --only=gapura` (mengukur dasar, lubang, dan
  tumpang-tindih HUD dari alpha gambar).
- Area pemicu (70x200, dibuat di `_build_gate()`) tidak bergantung pada gambar; Binar terpicu di x≈3045.

### Posisi awal Binar dan tombol sentuh (`scripts/explore.gd`, `scripts/touch_controls.gd`)
- Binar mulai di x = maks(`PlayerStart`, `PLAYER_START_X` 200) untuk semua pemain. `PlayerStart`
  di scene tetap x 100; di x 100 Binar tertutup tombol sentuh kiri bawah. Objek pertama (x 620)
  baru terpicu di x ±528, kamera tetap dibatasi `CAMERA_EDGE_INSET` (tanpa sisi hitam).
- Tombol sentuh dibuat script (tidak ada node di scene), semua digambar kode dengan gaya kayu/krem
  (warna di konstanta `FACE`, `EDGE`, `INK` di `touch_controls.gd`):

  | Tombol | Kotak (px desain 640x360) | Fungsi |
  | --- | --- | --- |
  | ← / → | (18,290) dan (86,290), 56x56 | tahan = jalan (aksi `move_left` / `move_right`) |
  | Lompat | (566,290), 56x56 | aksi `jump`; bisa bersamaan dengan jari lain (multitouch) |
  | Lanjut / Lewati | (478,290), 76x56 | = tombol E di gelembung; tampil hanya bila `SpeechBubble.next_action()` bukan NONE |

  Zona sentuh jauh lebih besar dari gambar (`ZONE_TOP` 262 sampai tepi bawah layar; ← dari tepi kiri
  layar, batas ←/→ di tengah celah, → sampai 24 px di kanannya, Lompat sampai tepi kanan layar, batas
  Lanjut/Lompat di tengah celah) supaya ketukan cepat yang meleset tetap kena; jari yang bergeser
  masuk ke panah dari luar ikut menekan. Gelembung selalu di atas kepala Binar, jadi tidak tertimpa.
  `action_press`/`action_release` dipanggil langsung saat jari turun/naik (jeda sama dengan keyboard:
  2 frame fisika). Ketukan yang turun dan naik sebelum ada langkah fisika (fps HP turun) dilepas di
  langkah berikutnya, jadi Binar tetap melangkah. Ukuran 56 px dipilih karena layar 640x360
  diperbesar min(lebar/640, tinggi/360) kali; di HP mendatar (tinggi ±330-412 dp) 56 px = ±51-64 dp.
  Alpha 0,72, ditekan 0,95, menimpa Binar 0,30 (tetap bisa ditekan).
- Tampil hanya bila input terakhir sentuhan (`SpeechBubble.touch_mode`, diisi `note_input()`) dan Binar
  bisa dikendalikan; disembunyikan selama menu Jeda, konfirmasi, popup gerbang, briefing. Keyboard /
  mouse asli menyembunyikannya lagi (klik mouse < 0,8 dtk setelah sentuhan diabaikan).
- Petunjuk atas layar versi sentuh: `HINT_TOUCH` di `explore.gd`; versi keyboard tetap `"hint"` di
  `biome_data.gd`. Petunjuk gelembung versi sentuh: `HINT_*_TOUCH` dan `TUTORIAL_TEXT_TOUCH` di
  `speech_bubble.gd`. Cara Main versi sentuh: `HOWTO_TOUCH` di `settings_popup.gd`.

### Area sentuh tombol kecil (`scripts/touch_hit.gd`, `UI.ensure_touch_hit`)
- Semua tombol yang dibuat lewat `UI.button`, `UI.style_button`, `UI.image_button`, atau memakai
  `UI.add_hover_motion` otomatis punya area sentuh minimal `UI.TOUCH_MIN` (44 px) di sekeliling
  gambarnya, tanpa mengubah tampilan. Tombol lain: panggil `UI.ensure_touch_hit(tombol)` (mis. KREDIT
  di menu utama, ikon suara gelembung). Ikon Ulangi menggeser area sentuhnya ke kiri (`hit_shift`)
  supaya tidak masuk ke tombol Jeda. Tombol X Pengaturan: `CLOSE_HIT_SIZE` 44.
- Cek: `tools/test_sentuh.tscn` (lihat §5 runner dan bagian tes di CLAUDE.md), target
  `sentuh: masalah layout: 0`.

## 5. Mini-game Hutan Hujan (`scenes/minigame_runner.tscn`)

Node yang bisa diedit:

| Node | Fungsi |
| --- | --- |
| `Placeholders/Parallax` | Latar bergulir otomatis: parallax Hutan Hujan 3 lapis (`Base`, lalu `BG_Decor`, `Middle_Decor`, `Foreground` dari `assets/ui/screens/`, sama seperti explore). Tiap lapisan punya `A`/`B`; `B` dicerminkan, dan salinan ketiga `A2` ditambahkan script saat main. Selama node ini ada, `Sky` (start.png) dan `BgTrees` disembunyikan. Hapus node ini untuk kembali ke latar diam. |
| `Placeholders/Sky`, `Ground`, `Moss`, `BgTrees` | Latar diam lama (cadangan bila `Parallax` tidak ada), tanah, lumut, dan pohon belakang. `Ground` dan `Moss` disembunyikan selama tanah bergulir aktif. |
| Tanah bergulir (dibuat script: `Placeholders/GroundScroll/Tile`) | Tanah Hutan Hujan sama dengan explore: `assets/sprites/tiles/ground_hujan_mid.png` diulang (tepi kiri-kanan gambar menyambung), skala 0.110279, node di y `ground_top` - 8,822 (konstanta `GROUND_TILE_*` di `minigame_runner.gd`). Bergeser `_speed * delta` per frame, sama persis dengan rintangan, jadi batu/kayu tidak meluncur di atas tanah; berhenti saat Jeda, game over, selesai, dan Freeze. Ganti gambarnya dengan menimpa file itu (harus tetap menyambung kiri-kanan). Cek: `tools/screenshot_binar.tscn -- --only=runner` (bot 30 dtk: sinkron tanah-rintangan, tidak ada garis di sambungan). |
| `Placeholders/TigerPrototype` | Bentuk harimau (diduplikasi saat game berjalan). Atur posisi, ukuran (`scale` 0,33), `offset` (`-900, -625`), `centered` (`false`), `texture_filter` (Linear + Mipmap), dan animasi langsung di node `AnimatedSprite2D` lewat editor; skrip hanya memutar animasinya tanpa menimpa properti tampilan. Origin node = ujung moncong sekaligus telapak kaki (region tiap frame `AtlasTexture` sudah dipotong 900x625 dan disejajarkan kanan-bawah). Gambar: `assets/sprites/minigames/hujan/challenge_tiger.png`. |
| `Placeholders/RockPrototype`, `LogPrototype` | Bentuk rintangan batu dan kayu. Gambar: `assets/sprites/minigames/hujan/challenge_rock.png` dan `challenge_log.png`. |
| `PlayerStart`, `TigerStart`, `ObstacleSpawn` | Marker posisi awal pemain, harimau, dan munculnya rintangan. |
| `GroundCollision` | Collision tanah. Geser Y-nya untuk mengubah permukaan tanah. |

**Mengganti aset tantangan:** timpa langsung ketiga file di
`assets/sprites/minigames/hujan/` (`challenge_tiger.png`, `challenge_rock.png`,
`challenge_log.png`) tanpa mengubah nama. Untuk batu/kayu, ukuran gambar mengikuti
kotak `Body` pada prototipe; ubah `offset_*` node `Body` bila rasio gambar baru
berbeda. Untuk harimau, atur posisi/ukuran/offset di node `AnimatedSprite2D` pada
`Placeholders/TigerPrototype`. Keenam frame di `SpriteFrames` memakai region
`AtlasTexture` 900x625 yang sudah dipotong dan disejajarkan supaya ujung moncong
tepat di tepi kanan dan kaki di tepi bawah tiap frame (offset `(-900, -625)`).
Kalau gambar pengganti punya tata letak berbeda, sesuaikan `region` tiap frame
di editor (atau ubah `scale`/`offset` node) agar tidak melayang atau terpotong.

Inspector root **MinigameRunner**:

| Properti | Fungsi |
| --- | --- |
| `player_scene` | Scene pemain pengganti (default `scenes/player.tscn`). |
| `player_frames` | SpriteFrames animasi pemain pengganti. |
| `ground_top` | Posisi permukaan tanah (mengikuti `GroundCollision` saat mulai). |
| `obstacle_collision_size` | Ukuran kotak collision rintangan. |
| `base_speed`, `max_speed_bonus` | Kecepatan lari awal dan tambahannya. |
| `parallax_factors` | Kecepatan gulir tiap lapisan `Parallax`, sebagai pecahan dari kecepatan lari (default BG_Decor 0.12, Middle_Decor 0.30, Foreground 0.55). Latar berhenti saat Jeda, game over, selesai, dan kartu Freeze. |
| `tiger_creep_base`, `tiger_creep_bonus` | Kecepatan harimau mendekat (default 1,5 dan 3,0). Dipilih supaya dengan sisa 1 nyawa (2 tabrakan) harimau tetap tidak menangkap Binar sampai waktu habis, jadi hasilnya bintang 1; kalah terjadi saat tabrakan ke-3. |
| `jump_velocity` | Kekuatan lompat (makin negatif makin tinggi). Bawaan = konstanta `RUNNER_JUMP_VELOCITY` (-430), sengaja tidak ikut lompatan explore Binar 1.5x supaya jarak rintangan tersempit tetap bisa dilompati (alasan di komentar script). |

**Lompat dengan sentuhan / mouse:** ketuk atau klik di mana saja di area permainan (tahan = terus
melompat). Ketukan yang mengenai tombol HUD (Jeda, Ulangi, tombol menu Jeda) dipakai tombolnya dan
tidak membuat Binar melompat (`_unhandled_input` di `minigame_runner.gd`). Runner sengaja tanpa
tombol Lompat di layar: tombol di kanan bawah akan menutupi rintangan yang datang.

## 6. Mini-game Api (`scenes/minigame_fire.tscn`)

| Node | Fungsi |
| --- | --- |
| `Placeholders/Sky`, `Sun`, `Hills/Hill1..4` | Langit, matahari, dan bukit sabana. |
| `Placeholders/SabanaHills`, `SabanaMiddle`, `SabanaAcacias`, `DryGrass` | Lapisan latar Sabana dari `assets/sprites/backgrounds/01..05` (versi diam, tanpa parallax). |
| `Placeholders/Soil`, `Tufts/Tuft*` | Tanah kering dan rumpun rumput. |
| `Placeholders/FirePrototype` | Bentuk api (`Flame` AnimatedSprite2D), diduplikasi saat api muncul. |
| `Placeholders/Decals` | Tempat bekas terbakar ditambahkan saat game berjalan. |

Ganti nyala api lewat spritesheet `assets/sprites/minigames/fire_sheet.png`
(grid 4×2, 8 frame). Urutan frame dan kecepatan animasi ada di
`assets/sprites/minigames/fire_frames.tres`; node `Flame` memakai animasi
`burn`. Geser `FirePrototype` untuk mengubah posisi api; skalanya tumbuh
otomatis seiring waktu. Ikon kesehatan hutan digambar oleh skrip (`LeafIcon`).
Baris "Hutan:" ditambatkan 10 px di kiri ikon Ulangi (`HEALTH_ROW_GAP` di
`scripts/minigame_fire.gd`), jadi ikut bergeser bila HUD berubah.

## 7. Mini-game Sampah (`scenes/minigame_trash.tscn`)

| Node | Fungsi |
| --- | --- |
| `Placeholders/Sky`, `Water`, `Mud`, `MudTop` | Langit, air pasang, lumpur, dan garis pantai. |
| `Placeholders/Roots/Root1..9` | Akar bakau yang menjuntai. |
| `Placeholders/TrashSpots/Spot1..8` | Titik kemunculan sampah. Geser marker untuk memindahkan sampah. |
| `Placeholders/BottlePrototype` | Bentuk botol (`Body`, `Cap`). |
| `Placeholders/BagPrototype` | Bentuk kantong plastik (`Bag`, `Tie`). |

Sampah bisa diseret ke luar area akar untuk dibersihkan. Jumlah target ada di
konstanta `TOTAL_TRASH` di `scripts/minigame_trash.gd`.

## 8. Intro, Kuis, Toko, Hasil

| Scene | Node yang bisa diedit |
| --- | --- |
| `intro.tscn` | `Background` (ColorRect), `Video` (VideoStreamPlayer, `assets/video/intro.ogv`), `StoryText` (subtitle), `SkipButton`. Lihat "Video intro" di bawah. |
| `quiz.tscn` | `Background` (TextureRect, `assets/ui/results/result_bg.png`). Isi layar dibuat lewat kode, lihat "Layar kuis" di bawah. |
| `shop.tscn` | `Background` (TextureRect, `assets/ui/shop/shop_bg.png`), `Items/Bibit`, `Items/SuperPupuk`, `Items/Kompos` (barang kios; posisi, ukuran, gambar aman diubah, **jangan ubah `item_id`**). Lihat "Toko" di bawah. |
| `results.tscn` | `Background` (tertutup latar `ResultBoard`), `ConfettiLeaf` (prototipe konfeti; diduplikasi saat menang). |

### Video intro (`scripts/intro.gd`)

Intro pembuka berupa **satu video** yang sudah memuat gambar, latar, musik, efek suara, dan voice over sekaligus.

| | |
| --- | --- |
| File | `assets/video/intro.ogv` (Ogg Theora + Vorbis, 1280x720, sekitar 42 dtk). |
| Format | `VideoStreamPlayer` hanya membaca `.ogv` (Theora untuk gambar, Vorbis untuk suara); `.MOV`/`.MP4` tidak didukung. Konversi dengan ffmpeg: `-c:v libtheora -q:v 7 -pix_fmt yuv420p -c:a libvorbis -q:a 5`. |
| Ganti video | Timpa `assets/video/intro.ogv` dengan nama sama, atau pilih stream lain di node `Video` (Inspector). Mengganti nama file harus ikut mengubah `stream` di `scenes/intro.tscn`. |
| Suara | Audio video ikut diputar oleh node `Video` (bus `SFX`, volume lewat `volume_db` di Inspector). Tidak ada BGM/voice over terpisah: `SCENE_MUSIC` tidak punya entri `intro`, file `bgm_intro` dan `intro_1..5` tidak dipakai lagi. |
| Lewati | Tombol `SkipButton` ("Lewati >") menghentikan video lalu pindah ke `scenes/map.tscn`; saat video selesai normal, sinyal `finished` juga pindah ke peta. Tanpa stream, langsung ke peta. |
| Subtitle | Node `StoryText` (Label; gaya, posisi, ukuran font di Inspector) dan daftar `SUBTITLES` di `scripts/intro.gd`: satu entri per kalimat (7 kalimat) berisi teks + `start`/`end` detik mengikuti jeda voice over video. Fade memakai `TRANS_SINE` + `EASE_IN_OUT` (`SUBTITLE_FADE_IN` 0,45 dtk, `SUBTITLE_FADE_OUT` 0,4 dtk). Pastikan `end` + fade out tidak melewati `start` kalimat berikutnya supaya teks tidak bertumpuk. Kalau video diganti, sesuaikan waktu subtitle. |
| Edit tampilan | Buka `scenes/intro.tscn`: `Background` (warna latar gelap sebelum/selama video), `Video` (`expand = true`, memenuhi layar), `StoryText` (subtitle), `SkipButton` (posisi, ukuran, teks, font size). |

Cek cepat: `godot --headless --path . --fixed-fps 60 --quit-after 120 res://scenes/intro.tscn` (harus tanpa error), atau `screenshot_ui --only=intro`.

### Layar hasil: kuis dan mini-game (komponen `scripts/result_board.gd`)

Satu komponen `ResultBoard` dipakai layar skor kuis (`quiz.gd`, `_show_score()`) dan layar hasil
mini-game (`results.gd`). Dibangun lewat kode (tidak ada node baru di `.tscn`), memakai gambar di
`assets/ui/results/`. Ganti gambar dengan **menimpa file bernama sama**.

| File | Dipakai untuk |
| --- | --- |
| `result_bg.png` | latar hutan buram, menutupi layar tanpa gepeng, digelapkan 30% |
| `result_banner_menang.png` / `result_banner_kalah.png` | banner VICTORY / DEFEAT |
| `result_board.png` | papan kayu; bintang + baris nilai (+ catatan kecil) ditulis di area kertas |
| `stars_0.png` … `stars_3.png` | rating 0-3 bintang |
| `btn_retry.png`, `btn_home.png`, `btn_next.png` | ulangi, ke peta, lanjut (gambar mengisi penuh kanvas, termasuk bingkai putih) |

**Kuis:** baris SKOR/TERBAIK. Bintang dari 5 soal: 0-1 benar = 0, 2-3 = 1, 4 = 2, 5 = 3
(`STAR_THRESHOLDS` 40/80/100% di `quiz.gd`). **0 bintang = kalah**: banner DEFEAT, tombol Lanjut
disembunyikan, muncul syarat lulus ("Jawab minimal N soal…"). Kuis baru dihitung selesai kalau
minimal 1 bintang; skor terbaik tetap dicatat (`GameState.mark_quiz_done(..., passed)`).
Lanjut = ke peta.

**Mini-game:** baris "KOIN +n" (dianimasikan naik) + catatan bonus kartu bila ada. Menang: banner
menang, bintang 1-3 sesuai aturan tiap mini-game, konfeti. Gagal: banner kalah, 0 bintang, KOIN +0,
dua baris pesan ("Hampir! Hutan masih butuh kamu." / "Kamu tetap bisa lanjut ke kuis."), musik
berhenti + jingle kalah. Tombol: ulangi (main ulang mini-game), rumah (peta), lanjut (kuis), juga
saat gagal. Koin dan status "saved" tetap hanya saat menang (`minigame_base._finish`).

- Gambar harus **PNG transparan** (latar di luar tombol/papan tidak boleh putih).
- Ukuran tombol (`BUTTON_SIZE_PX` / `HOME_BUTTON_SIZE_PX`) = ukuran luar gambar, termasuk bingkai putih.
  Bila export tombol berubah ukuran kanvas, sesuaikan angka itu supaya ukuran di layar tetap.
- Tata letak mengikuti desain `docs/mockups/kalo_menang.png` / `kalo_kalah.png`. Papan memakai
  proporsi asli `result_board.png` (tidak diregangkan); banner sedikit menimpa tepi atas papan.
  Bintang menumpang di tepi atas kertas, label rata kiri (Hey Comic, `TitleLabel`) dan angka rata
  kanan (ZT Nature Black, `BoldLabel`), keduanya cokelat tua, tombol di bawah kertas di antara dua paku. Baris 3 tombol: rumah lebih besar dan
  sedikit lebih tinggi. Baris 2 tombol (kuis kalah): sama besar dan sejajar.
- Celah antar bingkai tombol `BUTTON_GAP_PX` = **21 px gambar papan** (sesuai mockup, ±4 px di
  layar). Baris 3 tombol tetap di dalam kertas, di antara kedua paku, dan simetris terhadap tengah
  kertas (x 671 gambar papan). Paku di gambar sendiri tidak simetris, jadi jarak ke paku kiri
  lebih lebar dari ke paku kanan. Tombol dibuat lewat `UI.image_button()` (juga dipakai ikon
  Ulangi di HUD).
- Pesan di bawah papan: maksimal 2 baris (11 px dan 10 px); baris 2 berwarna kuning.
- Posisi di dalam papan diatur konstanta `*_PX` di atas `result_board.gd`, dalam **piksel gambar
  `result_board.png`** (1406×1306), jadi ikut mengecil bersama `BOARD_H`: `STARS_RECT_PX`,
  `ROWS_LEFT_PX`/`ROWS_RIGHT_PX`, `ROWS_CENTER_Y_PX`, `ROW_PITCH_PX`, `ROW_FONT_PX`,
  `BUTTON_SIZE_PX`, `HOME_BUTTON_SIZE_PX`, `BUTTON_CENTER_Y_PX`, `HOME_CENTER_Y_PX`,
  `UNIFORM_CENTER_Y_PX`. Posisi di layar: `BOARD_H`, `BOARD_Y`, `BANNER_Y`, `MESSAGE_Y`.
  Kalau gambar papan diganti dengan tata letak kertas berbeda, ukur ulang nilai `*_PX`.
- Cek tampilan: `tools/screenshot_ui.tscn -- --only=quiz,results`
  (hasil `ui_<tag>_quiz_score_<N>benar.png`, `ui_<tag>_results_1..3/bonus/kalah.png`).

### Layar kuis (`scripts/quiz.gd`)

Mengikuti desain `docs/mockups/quiz_intro.png`, `quiz_soal.png`, `quiz_benar.png`, `quiz_salah.png`.
Semua panel, warna, dan teks dibuat lewat kode (tidak ada gambar UI khusus kuis); latar =
`result_bg.png` (node `Background` di `quiz.tscn`, tanpa digelapkan).

- **Bank soal dan undian:** soal di `scripts/biome_data.gd` (`"quiz"`): Hutan Hujan dan Sabana
  10 soal, Mangrove 5. Setiap kuis dimulai (termasuk "Ulangi Kuis"), `draw_questions()` di
  `quiz.gd` mengambil **5 soal acak** dengan urutan acak dan **mengacak isi pilihan A-D** (huruf
  tetap berurutan; `"answer"` ikut dipindah). Soal yang mirip, atau yang teksnya menyebut jawaban
  soal lain, didaftarkan di `"quiz_exclusive_pairs"` per biome (pasangan **nomor soal**, 1 = soal
  pertama) dan tidak pernah keluar bersamaan. Menambah/mengubah soal: edit `biome_data.gd`, lalu
  jalankan `tools/test_quiz_acak.tscn` (target `kuis acak: masalah: 0`; mengecek undian 1000x,
  sebaran kemunculan tiap soal 25-75%, dan undian tidak pernah gagal mengambil 5 soal). Opsi
  `-- --soal=<path>` mencocokkan bank dengan dokumen soal tim (format `soal_kuis.txt`: "N. soal",
  "A. .. · B. .. · C. .. · D. ..", "Jawaban: X", penjelasan, baris "Pasangan ...").
- **Intro:** judul putih bergaris tepi hijau tua (Hey Comic), kartu putih "5 soal singkat"
  (ZT Nature Black), tombol hijau tua "Mulai Kuis" dan "Kembali ke Peta".
- **Soal:** papan hijau tua "Kuis [nama biome]" + "Soal n dari 5"; panel hijau limau berisi ikon
  zona biome, teks soal, dan 4 pilihan (grid 2x2, kotak huruf A-D di kiri). Teks pilihan pindah
  baris otomatis; bila isi lebih tinggi dari layar, kotak gambar yang mengecil (`IMAGE_MAX_H` →
  `IMAGE_MIN_H`). "Lewati >>" di kanan bawah: dihitung **salah**, lalu kartu jawaban salah.
- **Kartu jawaban:** bentuk sama untuk benar dan salah, hanya warnanya beda (`CARD_RIGHT` /
  `CARD_WRONG`). Judul dengan ikon ✓/✗ yang **digambar** (`MarkIcon`; kedua font tidak punya
  karakter itu), garis pemisah, gambar objek kecil di kiri, "Jawaban kamu: **…**" / "Jawaban yang
  benar adalah **…**" (tebal, ZT Nature Black), penjelasan, tombol "Lanjut" hijau tua.
- **Palet** (konstanta `COLOR_*` di atas `quiz.gd`, diambil dari mockup): hijau tua `#155C0B`,
  panel `#98C018`, teks `#05352B`, tombol pilihan `#044B43`, kotak huruf `#539820`, kartu benar
  `#EBFF9F`. Kartu salah: latar `#FFDFD3`, judul + garis `#7A1F12`, teks `#4A2A12`, jawaban benar
  `#1F5F10`.

**Gambar soal** (data di `scripts/biome_data.gd`):

| Kunci | Tampil di | Isi |
| --- | --- | --- |
| `"zone_icon"` (per biome) | layar soal, semua soal biome itu (supaya tidak membocorkan jawaban); kartu untuk soal umum | `map/zones/zone_hujan.png`, `zone_sabana.png`; Mangrove sementara `placeholders/zone_mangrove.png` |
| `"image"` (per soal) | kartu jawaban | sprite objek; kosong = soal umum (cuaca, lokasi, manfaat): kartu memakai ikon zona |

Gambar objek yang filenya belum ada: kartu memakai **ikon zona biome**, sama seperti soal umum
(tidak menampilkan "?" dan tidak menulis nama objek). **Taruh file dengan nama berikut dan gambar
langsung muncul**, tanpa ubah kode:

| File yang ditunggu | Soal |
| --- | --- |
| `assets/sprites/plants/rumput_gajah.png` | Sabana: rumput gajah |

Sprite kuis Mangrove (bakau merah, bekantan, api-api) dan ikon zona Mangrove **ditunda** karena
Mangrove sengaja dikunci; nama file-nya ada di §3 Peta, catatan "Ditunda: Mangrove sengaja dikunci".

- Cek tampilan: `tools/screenshot_quiz.tscn` (cek layout semua soal bank x 3 susunan baris grid
  2x2, karena pilihan diacak, ditambah kartu benar, kartu salah, Lewati; target `masalah layout: 0`).
  Hasil `quiz_intro`, `quiz_soal_<biome>` (susunan tertinggi), `quiz_terpanjang`,
  `quiz_kartu_terpanjang`, `quiz_baru_<biome>_<n>_soal/_kartu`, `quiz_benar`, `quiz_salah`,
  `quiz_lewati`, `quiz_score_0..5`.

### Toko kios (`scripts/shop.gd`, `scripts/shop_item.gd`)

Toko berupa **kios**: barang di kios bisa diklik/ketuk. Acuan posisi dan ukuran barang:
`docs/mockups/shop_full.png` (botol dan karung kuning kecil di mockup bukan barang dijual).

| Item | Harga | Efek | Minimal | Maksimal | Node | Gambar |
| --- | --- | --- | --- | --- | --- | --- |
| Bibit Pohon | 40 koin | Menanam 1 pohon, kesuburan +1 | 1 | 24 | `Items/Bibit` (nampan tengah) | `item_bibit.png` |
| Pupuk Kompos | 60 koin | Kesuburan +1 | 1 | 4 | `Items/Kompos` (tanah depan kiri) | `item_kompos.png` |
| Super Pupuk | 110 koin | Kesuburan +3 | 1 | 2 | `Items/SuperPupuk` (nampan kanan) | `item_super_pupuk.png` |

Batas pembelian ada di `GameState.PURCHASE_LIMITS`. Peta baru menghijau setelah pemain membeli
**bibit dan pupuk**. Semua area memakai satu jenis bibit yang sama.

**Gambar** (`assets/ui/shop/`, ganti dengan **menimpa file bernama sama**):

- `shop_bg.png`: latar kios kosong (1440x1024). Import **Lossy** (file asli ±2 MB, hasil import
  ±115 KB), filter Linear. Dipasang mode *keep aspect covered*: menutupi layar 640x360 tanpa
  gepeng, kios tetap di tengah, ±47 px atas dan bawah gambar terpotong. Kalau ukuran/rasio
  gambar berubah, posisi barang ikut bergeser: cek ulang dengan `--only=shop`.
- `item_*.png`: barang, terpotong pas di barangnya (latar transparan). Import dengan mipmap,
  filter Linear+Mipmap (gambar diperkecil ±0,2x). **Area klik mengikuti bentuk gambar**: piksel
  dengan alpha < 0,1 tidak bisa diklik (`ShopItem.ALPHA_THRESHOLD`).

**Posisi barang** (piksel layar 640x360): Bibit (262, 201) 115x48, Super Pupuk (378, 192) 72x58,
sama dengan mockup (selisih < 1 px). Kompos (198, 266) 124x91: **sengaja 10 px lebih tinggi**
dari mockup, karena di mockup bagian bawahnya jatuh di luar layar setelah latar dipotong; proporsi
kompos dijaga (di mockup sedikit gepeng). Geser barang di editor (node `Items/*`); jaga
`stretch_mode` = Keep Aspect Centered.

**Perilaku:**

- Sorot (mouse): barang membesar 1,05x dari tengah bawah + label kecil nama dan harga di atasnya.
  Mode sentuh (`SpeechBubble.touch_mode`, ikut input terakhir): tanpa sorot, ketuk langsung popup.
- Klik/ketuk: popup kecil di atas barang (ekor menunjuk barang) berisi nama, deskripsi, harga,
  "Dibeli x dari y", tombol Beli, dan tombol X. Popup digeser supaya tidak menutupi barang lain
  atau HUD (kompos: bergeser ke kiri) dan tidak naik ke pita pesan (`POPUP_MIN_TOP`). Tutup: X,
  Esc, atau klik area kosong.
- Koin kurang: barang bergoyang, kapsul koin bergoyang + merah, pesan "Koin belum cukup...".
  Gerak barang selalu relatif ke posisi istirahat dan tween lama di-kill, jadi spam klik aman.
- Batas tercapai: barang redup + label "Habis". Tetap bisa diklik; di popup tombol jadi "Habis"
  (nonaktif) + "Batas beli sudah tercapai."
- Beli berhasil: sfx `buy`, barang melompat, pesan lama dihapus, lalu 0,35 dtk kemudian kartu acak
  muncul (selama jeda klik Beli diabaikan). Setelah "Simpan", tombol Kartu berkedip.
- HUD: Kembali (kiri atas), judul kecil "Toko Hutan" (tengah atas), kapsul koin (kanan atas,
  ditambatkan ulang tiap angka berubah), tombol **Kartu** di bawahnya: membuka/menutup panel
  **Koleksi Kartu** (kanan, x 466-630, tidak menutupi barang; pasang/lepas kartu). Popup barang
  dan panel kartu tidak terbuka bersamaan. Pita petunjuk di kiri bawah ("Klik/Ketuk barang untuk
  membeli" + "Beli 1 bibit dan 1 pupuk apa saja supaya peta mulai hijau!"), karena kompos
  menempati tengah bawah sampai tepi layar. Semua teks di atas panel gelap semi-transparan.
- Cek tampilan: `tools/screenshot_ui.tscn -- --only=shop` (target `toko: masalah layout: 0`;
  hasil `ui_<tag>_shop_awal`, `shop_sorot_<id>`, `shop_popup_<id>`, `shop_koin_kurang`,
  `shop_habis`, `shop_popup_habis`, `shop_beli_lompat`, `shop_beli_kartu`, `shop_kartu`,
  `shop_sentuh`, `shop_banding_mockup` = mockup ditumpuk 50%) dan `--only=shop_spam` (Beli
  di-spam saat koin 0; target `toko spam: OK`). Tes beli menulis save, tapi save dicadangkan
  dan dikembalikan otomatis.

## 9. Font

Semua font diatur di **satu tempat**: theme global `assets/ui_theme.tres`
(dipasang lewat `project.godot` dan `GameState`). Script tidak menulis path font;
pilih font lewat `theme_type_variation`, atau `UI.bold_font()` bila butuh objek
Font langsung. Sumber dan lisensi: `assets/fonts/README.md`.

| Peran | Font | Di theme | Dipakai untuk |
| --- | --- | --- | --- |
| Judul / label pendek | Hey Comic (`hey_comic.ttf`) lewat `assets/fonts/font_judul.tres` | `Button`, `TitleLabel` | judul layar, banner, nama biome, nama objek di gelembung, label tombol pendek (PLAY, Mulai, Lanjut, Beli, Pasang, Jeda, Kembali), label SKOR/TERBAIK/KOIN |
| Nama zona peta | Hey Comic dipertebal (FontVariation `variation_embolden` 0,6 di dalam theme, dasar `font_judul.tres`) | `ZoneTitleLabel` | nama zona di peta, meniru tulisan tebal di ikon zona lama |
| Teks | ZT Nature Medium (`zt_nature_medium.ttf`) | font default, `ButtonLong` | narasi intro, gelembung info, soal + pilihan + penjelasan kuis, Setting, deskripsi toko, petunjuk, toast, HUD |
| Tebal | ZT Nature Black (`zt_nature_black.ttf`) | `BoldLabel` | angka papan hasil, jawaban benar di kuis |

- Hey Comic versi gratis **tidak punya** angka `0` dan ``: ; * < > [ ] \ ^ _ ` { | } ~``.
  `font_judul.tres` = Hey Comic + cadangan ZT Nature Black, jadi karakter itu otomatis
  diambil dari ZT Nature Black. Angka papan hasil seluruhnya ZT Nature Black supaya gayanya
  tidak campur.
- Hey Comic tampak lebih kecil dari font lama pada ukuran yang sama: papan menu
  memakai 24 (dulu 12 dengan MagicSound).
- Tanda ▶ di petunjuk gelembung digambar (`speech_bubble.gd`), bukan glyph font.

Mengganti font:

1. **Lewat theme:** buka `assets/ui_theme.tres` (atau `font_judul.tres` untuk font
   judul), ganti font, simpan. Semua layar ikut.
2. **Drop-in font teks:** taruh `ui_font.ttf`/`ui_font.otf` di `assets/fonts/`.
   `GameState` memakainya sebagai font default dan `ButtonLong` (font judul tetap).

## 10. Resolusi & filter pixel

- Layar desain gameplay: **640 x 360**; jendela gameplay **1440 x 810**.
- Menu utama memakai area dan jendela yang sama (640 x 360 / 1440 x 810); lihat §2.
- Mode stretch: **canvas_items** dengan skala *fractional*.
- Tekan **F11** untuk fullscreen.
- Filter tekstur: **Nearest** (Project Settings → Rendering → Textures →
  Canvas Textures → Default Texture Filter, dan eksplisit di node gambar).
- Sprite karakter (pemain, harimau, batu, kayu) tetap pixel art dan diskalakan
  dengan Nearest. Untuk hasil paling rata, pakai jendela 1280x720 (2x) atau
  fullscreen 1920x1080 (3x).

## 11. Audio (`scripts/audio_manager.gd`, autoload `AudioManager`)

File dicari lewat **ID = nama file tanpa ekstensi**. `.ogg`, `.wav`, dan `.mp3`
sama-sama dikenali, jadi untuk mengganti suara cukup **timpa file dengan nama
yang sama** (boleh beda format). Musik dan voice over sebaiknya `.ogg`, SFX
pendek `.wav`. Nama file huruf kecil + garis bawah.

| Folder | ID | Dipakai |
|---|---|---|
| `assets/audio/music/` | `bgm_hujan`, `bgm_sabana`, `bgm_mangrove` | explore, mini-game api/sampah, hasil; kuis memakai musik yang sama −6 dB |
| | `bgm_runner` | mini-game runner (loop) |
| | `bgm_menu` | menu utama (loop) |
| | `bgm_intro` | tidak dipakai (intro memakai audio di `assets/video/intro.ogv`) |
| `assets/audio/voice/` | `intro_1` … `intro_5` | tidak dipakai (suara intro ada di `assets/video/intro.ogv`) |
| | `petunjuk_awal` | awal explore, semua biome |
| | `<biome>_<objek>` (key `"voice"` di `biome_data.gd`) | popup info objek: otomatis sekali per sesi, lalu lewat ikon suara |
| | `<biome>_gerbang`, `<biome>_briefing` | popup gerbang, layar briefing |
| `assets/audio/sfx/` | `ui_click` | semua tombol (otomatis) |
| | `ui_popup`, `ui_modal`, `ui_toggle` | menu Jeda; konfirmasi + popup Pengaturan; ikon bisu di Pengaturan |
| | `jump`, `pickup` | lompat; koin mini-game |
| | `card_equip`, `card_unequip` | pasang / lepas kartu (toko, popup kartu di briefing explore). File `.mp3` dari tim audio (nama asli di `assets/audio/CREDITS.txt`) |
| | `buy`, `buy_fail` | beli berhasil / gagal (koin kurang, batas penuh). Cadangan: `pickup` / `quiz_wrong` |
| | `fire_loop`, `fire_extinguish` | mini-game api: loop selama ada api (volume ikut jumlah api), api dipadamkan. Diam sampai file ada |
| | `quiz_correct`, `quiz_wrong`, `star`, `card_get` | kuis, bintang hasil, dapat kartu |
| | `activation` | peta: tahap naik / zona baru "Terselamatkan" |
| | `jingle_kalah` | kalah mini-game, diputar maks. 3 dtk + fade out |
| | `transition`, `appear_1`, `appear_2`, `notification`, `swoosh` | belum dipakai |

- Selama voice over berjalan (atau dijeda), bus Music otomatis dikecilkan `MUSIC_DUCK_DB`
  (−10 dB) supaya narator tidak tertutup musik, lalu kembali setelah voice selesai.
  Tes: `screenshot_ui --only=voice` (`voice: masalah: 0`).
- Saat mengganti nama file dari tim audio, catat nama aslinya di `assets/audio/CREDITS.txt`.
- File yang terlalu pelan/keras disesuaikan lewat `FILE_VOLUME_DB` (audio_manager.gd), kunci
  `"<kategori>/<nama>"` dalam dB, mis. `"sfx/card_equip": 6.0`. Ukur dengan ffmpeg
  `-af ebur128=peak=true` dan jaga puncak <= -1 dB. Kalau file-nya diganti versi baru, cek ulang
  angkanya (hapus bila sudah setara).
- `bgm_sabana` mulai dan loop dari 29,3 dtk (`MUSIC_LOOP_START`, lewat `loop_offset`)
  karena awal lagunya penuh suara hewan; file-nya sudah dipotong berakhir di 260,35 dtk.
  Kalau file musik diganti, perbarui angka di `MUSIC_LOOP_START`.
- Musik per scene diatur di `SCENE_MUSIC` (audio_manager.gd). Menu utama memakai
  `bgm_menu`; intro sengaja tanpa entri karena musik, SFX, dan voice over menyatu di
  video (`Video` memakai bus SFX); peta dan toko belum punya musik (menunggu `bgm_map`).
  Scene tanpa entri menghentikan musik scene sebelumnya dengan fade.
- Bus: **Music**, **SFX**, **Voice** (`default_bus_layout.tres`). Slider Musik di popup
  Pengaturan mengatur Music; slider Efek Suara mengatur SFX dan Voice. Volume 0-100
  diubah ke dB dengan kurva kuadrat (`AudioManager.volume_to_db`: 50% = -12 dB,
  10% = -40 dB, 0 = bisu). Ducking voice over ditambahkan di atas volume slider.
  Tersimpan di save.
- SFX yang filenya belum ada bisa diberi cadangan di `SFX_FALLBACKS` (audio_manager.gd);
  `""` = diam tanpa warning. File asli otomatis dipakai begitu ditaruh di `assets/audio/sfx/`.
- Bunyi klik tombol tertentu: `tombol.set_meta(&"sfx", &"pickup")`; `&""` = tanpa bunyi.
- File yang tidak ditemukan muncul sebagai warning `[AudioManager] file audio tidak ditemukan`.
- File mentah dari tim ada di `_audio_import/` (tidak di-commit, diabaikan Godot).

## 12. Export Web / itch.io

Satu perintah (dari folder proyek; tutup Godot editor dulu):

    powershell -ExecutionPolicy Bypass -File tools/export_web.ps1

Skrip ini meng-import ulang, mengekspor preset **"Web"** (`export_presets.cfg`) ke
`build/web/index.html`, lalu membuat `build/rimbana_web.zip` dengan semua file di **akar zip**
(syarat itch.io). Godot di lokasi lain: tambahkan `-Godot "<path ke ..._console.exe>"`.
Folder `build/` di-gitignore.

Manual (sama saja):

    <godot> --headless --path . --export-release "Web" build/web/index.html
    Compress-Archive -Path build/web/* -DestinationPath build/rimbana_web.zip -Force

Uji lokal: `cd build/web` lalu `python -m http.server 8765`, buka `http://127.0.0.1:8765`.
Membuka `index.html` langsung dari disk (file://) tidak jalan.

Preset "Web" (jangan diubah tanpa alasan):
- Thread **mati** (itch.io tanpa SharedArrayBuffer; lebih aman di HP). VRAM desktop + mobile nyala,
  `import_etc2_astc=true` di `project.godot` (saat ini tidak ada tekstur VRAM, jadi tanpa efek).
- Canvas resize **adaptive**, fokus canvas saat mulai. `head_include`: meta viewport
  `user-scalable=no` + CSS `touch-action: none` di html/body/#canvas (tanpa zoom ketuk dua kali).
- Exclude: `tools/* screenshots/* docs/* _audio_import/* build/* *.md`. Aset yang dimuat lewat
  `load("res://...")` dari string tetap ikut (mode "semua resource"). **Aset baru di luar
  `assets/` atau `scenes/` cek dulu tidak masuk filter exclude.**

Perilaku khusus web (`GameState.is_web()`):
- Papan ketiga menu utama = **FULLSCREEN** (font 22; "LAYAR PENUH" tidak muat), nyala/mati
  bergantian. Desktop tetap EXIT. Bila halaman induk melarang layar penuh, tombol diam.
- Ukuran/posisi jendela tidak diatur (`_apply_window_size`, `_center_window` dilewati).
- Save di IndexedDB browser (`/userfs/godot/app_userdata/Rimbana/kebangkitan_save.json`); hilang bila
  pemain menghapus data situs. Bila IndexedDB diblokir, game tetap jalan tanpa simpan permanen.
- Audio baru berbunyi setelah klik/ketukan pertama (aturan browser, ditangani Godot).

Pengaturan halaman itch.io: jenis proyek HTML, unggah `rimbana_web.zip`, centang "This file will be
played in the browser". Embed: ukuran 16:9 (mis. 1280x720 atau 960x540), nyalakan **Mobile friendly**
(orientasi Landscape) dan **Fullscreen button**.
