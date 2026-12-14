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

## 2. Menu Utama (`scenes/main_menu.tscn`)

| Yang ingin diubah | Caranya |
| --- | --- |
| Gambar latar | Timpa `assets/ui/main_menu_bg.png`. Rasio 45:32 (2880x2048). Jendela menu otomatis memakai rasio yang sama, jadi gambar tidak ter-crop. |
| Tombol PLAY / SETTING / EXIT | Node `Planks/PlayButton`, `Planks/SettingButton`, `Planks/ExitButton`. Area tombol menutupi seluruh papan (ekor sampai ujung panah) dan `rotation` mengikuti kemiringan papan; `pivot_offset` = tengah badan papan. Posisi teks di tengah badan papan diatur lewat metadata `text_margin_left` / `text_margin_right` (Inspector → Metadata). |
| Font tombol | Font judul dari theme (Hey Comic, lihat §9). Tidak ada path font di `scripts/main_menu.gd`. |
| Ukuran font | Konstanta `PLANK_FONT_SIZE` (24) di `scripts/main_menu.gd`, seragam untuk ketiga papan; 24 dipilih agar SETTING muat di badan papan dengan margin. `CREDITS_FONT_SIZE` (24) untuk tombol KREDIT, `POPUP_TITLE_FONT_SIZE` (28) untuk judul popup. |
| Warna teks | Konstanta `INK`, `INK_HOVER`, `INK_PRESSED`, `CREAM_OUTLINE`, `SHADOW` di `scripts/main_menu.gd`. |
| Efek hover | `_on_plank_hover()` di `scripts/main_menu.gd`: tombol membesar (1.08x), menyala, dan bergoyang halus. Efek tekan ada di `_on_plank_down/up`. |
| Kredit | Tombol kecil `KREDIT` di kiri bawah; isi popup ada di `_open_credits()`. |

Catatan:

- Gambar latar sudah memuat judul **RIMBANA** dan papan kayu kosong, jadi teks
  tombol ditulis langsung di atas papan memakai Hey Comic.
- Jendela menu **1350 x 960** (area desain **640 x 455**). Saat masuk gameplay,
  jendela kembali ke **1440 x 810**.
- **SETTING** membuka popup musik/efek suara. **EXIT** menutup game.
- Popup pengaturan adalah komponen bersama `scenes/settings_popup.tscn`
  (`scripts/settings_popup.gd`), dipakai juga oleh tombol Setting di peta.
  Ubah tampilannya di situ saja, maka menu utama dan peta ikut berubah.

## 3. Peta (`scenes/map.tscn`)

| Yang ingin diubah | Caranya |
| --- | --- |
| Gambar latar peta | Pilih node **Map** → Inspector → **Background** → *Load* gambar, atau timpa `assets/placeholders/map_background.png`. |
| Font UI peta | Ikut theme global (§9). Nama zona dan "Terkunci" (`biome_zone.tscn`, node `Content/Title` dan `LockOverlay/VBox/LockLabel`) memakai variasi `TitleLabel`; status dan koin memakai font teks. |
| Ikon koin | Timpa `assets/ui/icons/coin.png` (otomatis dipusatkan di kotak 20×20). |
| Tombol Setting | Node `TopBar/SettingButton` (pojok kanan atas, ukuran sama dengan Shop 72×62). Geser di viewport. Membuka popup pengaturan bersama. |
| Ikon Setting | Taruh `assets/ui/buttons/btn_setting.png`, otomatis dipakai (dipusatkan, rasio dijaga) tanpa ubah kode. Selama file belum ada, child `GearIcon` menggambar papan kayu + roda gigi. |
| Posisi zona | Pilih **Zones/ZoneHujan**, **ZoneSabana**, atau **ZoneMangrove** → drag di viewport. |
| Ukuran zona | Tarik handle, atau atur `offset_left/top/right/bottom`. |
| Gambar zona | Pilih zona → properti **Art** → *Load*, atau timpa `assets/placeholders/zone_hujan.png`, `zone_sabana.png`, `zone_mangrove.png`. |
| Judul / warna zona | Properti **Zone Title** dan **Accent**. |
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
    `assets/sprites/plants/api_api.png` (kartu jawaban menampilkan "?" sampai ada);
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
| `Gate` | Gerbang akhir level: `Glow`, `PoleL`, `PoleR`. Posisi gerbang menentukan akhir level. |
| `GroundCollision`, `LeftWall`, `PlayerStart` | Collision dan titik awal pemain. Aman digeser. |

Catatan:

- Objek dialog (3 per biome) dibuat dari data di `scripts/biome_data.gd`; posisi
  x-nya diatur lewat `GameState`/`biome_data` dan area dialog.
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
- **Menu Jeda** (explore dan semua mini-game): Lanjutkan, Ulangi, Keluar ke
  Peta, Menu Utama. Kedua tombol keluar memakai popup konfirmasi yang sama
  (`scripts/confirm_popup.gd`, tombol Ya / Batal). Esc/P saat konfirmasi
  terbuka = Batal.
- **HUD atas** (dibuat lewat kode di `_build_hud()`): kapsul koin di kiri atas (latar gelap
  semi-transparan `HUD_CAPSULE_BG`, ikon `coin.png` + angka font teks ZT Nature), tombol
  Jeda di kanan atas, sejajar dan setinggi kapsul (`HUD_TOP`, `HUD_HEIGHT` = 32 px; kalau teks Jeda
  butuh lebih tinggi, kapsul ikut). Nama biome tampil sebagai banner papan kayu kecil di tengah atas
  saat masuk biome, lalu memudar (`NAME_BANNER_HOLD`, `NAME_BANNER_FADE`), dan menjadi judul menu
  Jeda explore. Teks petunjuk ada di bawah baris HUD.
- Panjang level dan posisi gerbang ada di konstanta `scripts/explore.gd`
  (`GATE_X`, panjang tanah). Kursor/tombol HUD tetap di layar.

## 5. Mini-game Hutan Hujan (`scenes/minigame_runner.tscn`)

Node yang bisa diedit:

| Node | Fungsi |
| --- | --- |
| `Placeholders/Parallax` | Latar bergulir otomatis: parallax Hutan Hujan 3 lapis (`Base`, lalu `BG_Decor`, `Middle_Decor`, `Foreground` dari `assets/ui/screens/`, sama seperti explore). Tiap lapisan punya `A`/`B`; `B` dicerminkan, dan salinan ketiga `A2` ditambahkan script saat main. Selama node ini ada, `Sky` (start.png) dan `BgTrees` disembunyikan. Hapus node ini untuk kembali ke latar diam. |
| `Placeholders/Sky`, `Ground`, `Moss`, `BgTrees` | Latar diam lama (cadangan bila `Parallax` tidak ada), tanah, lumut, dan pohon belakang. |
| `Placeholders/TigerPrototype` | Bentuk harimau (diduplikasi saat game berjalan). Gambar: `assets/sprites/minigames/hujan/challenge_tiger.png`. |
| `Placeholders/RockPrototype`, `LogPrototype` | Bentuk rintangan batu dan kayu. Gambar: `assets/sprites/minigames/hujan/challenge_rock.png` dan `challenge_log.png`. |
| `PlayerStart`, `TigerStart`, `ObstacleSpawn` | Marker posisi awal pemain, harimau, dan munculnya rintangan. |
| `GroundCollision` | Collision tanah. Geser Y-nya untuk mengubah permukaan tanah. |

**Mengganti aset tantangan:** timpa langsung ketiga file di
`assets/sprites/minigames/hujan/` (`challenge_tiger.png`, `challenge_rock.png`,
`challenge_log.png`) tanpa mengubah nama. Ukuran gambar akan diskalakan mengikuti
kotak `Body` pada prototipe; ubah `offset_*` node `Body` bila rasio gambar baru
berbeda.

Inspector root **MinigameRunner**:

| Properti | Fungsi |
| --- | --- |
| `player_scene` | Scene pemain pengganti (default `scenes/player.tscn`). |
| `player_frames` | SpriteFrames animasi pemain pengganti. |
| `ground_top` | Posisi permukaan tanah (mengikuti `GroundCollision` saat mulai). |
| `obstacle_collision_size` | Ukuran kotak collision rintangan. |
| `base_speed`, `max_speed_bonus` | Kecepatan lari awal dan tambahannya. |
| `parallax_factors` | Kecepatan gulir tiap lapisan `Parallax`, sebagai pecahan dari kecepatan lari (default BG_Decor 0.12, Middle_Decor 0.30, Foreground 0.55). Latar berhenti saat Jeda, game over, selesai, dan kartu Freeze. |
| `tiger_creep_base`, `tiger_creep_bonus` | Kecepatan harimau mendekat. |
| `jump_velocity` | Kekuatan lompat (makin negatif makin tinggi). |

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
| `intro.tscn` | `Background`, `Sprout/Stem`, `Sprout/LeafL`, `Sprout/LeafR`, `StoryText`, `SkipButton`. |
| `quiz.tscn` | `Background` (TextureRect, `assets/ui/results/result_bg.png`). Isi layar dibuat lewat kode, lihat "Layar kuis" di bawah. |
| `shop.tscn` | `Background` (TextureRect, `assets/ui/shop/shop_bg.png`), `Items/Bibit`, `Items/SuperPupuk`, `Items/Kompos` (barang kios; posisi, ukuran, gambar aman diubah, **jangan ubah `item_id`**). Lihat "Toko" di bawah. |
| `results.tscn` | `Background` (tertutup latar `ResultBoard`), `ConfettiLeaf` (prototipe konfeti; diduplikasi saat menang). |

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
| `btn_retry.png`, `btn_home.png`, `btn_next.png` | ulangi, ke peta, lanjut |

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
- `stars_1.png` saat ini **sementara**, dibuat dari stars_0 + stars_3 (tengah emas). Timpa dengan versi final.
- Tata letak mengikuti desain `docs/mockups/kalo_menang.png` / `kalo_kalah.png`. Papan memakai
  proporsi asli `result_board.png` (tidak diregangkan); banner sedikit menimpa tepi atas papan.
  Bintang menumpang di tepi atas kertas, label rata kiri (Hey Comic, `TitleLabel`) dan angka rata
  kanan (ZT Nature Black, `BoldLabel`), keduanya cokelat tua, tombol di bawah kertas di antara dua paku. Baris 3 tombol: rumah lebih besar dan
  sedikit lebih tinggi. Baris 2 tombol (kuis kalah): sama besar dan sejajar.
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
| `"image"` (per soal) | kartu jawaban | sprite objek; kosong = soal umum (cuaca, lokasi, manfaat) |

File yang belum ada tampil sebagai kotak "?" (tidak menulis nama objek). **Taruh file dengan nama
berikut dan gambar langsung muncul**, tanpa ubah kode:

| File yang ditunggu | Soal |
| --- | --- |
| `assets/sprites/plants/rumput_gajah.png` | Sabana: rumput gajah |

Sprite kuis Mangrove (bakau merah, bekantan, api-api) dan ikon zona Mangrove **ditunda** karena
Mangrove sengaja dikunci; nama file-nya ada di §3 Peta, catatan "Ditunda: Mangrove sengaja dikunci".

- Cek tampilan: `tools/screenshot_quiz.tscn` (cek layout 15 soal x layar soal, kartu benar, kartu
  salah, Lewati; target `masalah layout: 0`). Hasil `quiz_intro`, `quiz_soal_<biome>`,
  `quiz_benar`, `quiz_salah`, `quiz_lewati`, `quiz_score_0..5`.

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
- Jendela menu **1350 x 960** dengan area desain **640 x 455** (45:32).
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
| `assets/audio/voice/` | `intro_1` … `intro_5` | 5 slide intro (durasi slide ikut panjang voice) |
| | `petunjuk_awal` | awal explore, semua biome |
| | `<biome>_<objek>` (key `"voice"` di `biome_data.gd`) | popup info objek: otomatis sekali per sesi, lalu lewat ikon suara |
| | `<biome>_gerbang`, `<biome>_briefing` | popup gerbang, layar briefing |
| `assets/audio/sfx/` | `ui_click` | semua tombol (otomatis) |
| | `ui_popup`, `ui_modal`, `ui_toggle` | menu Jeda; konfirmasi + Setting; toggle suara |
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
- Musik per scene diatur di `SCENE_MUSIC` (audio_manager.gd). Menu utama, intro,
  peta, dan toko belum punya musik (menunggu `bgm_menu`, `bgm_map`).
- Bus: **Music**, **SFX**, **Voice** (`default_bus_layout.tres`, volume bisa
  diatur di tab Audio editor). Toggle Musik membisukan Music; toggle Efek Suara
  membisukan SFX dan Voice. Tersimpan di save.
- SFX yang filenya belum ada bisa diberi cadangan di `SFX_FALLBACKS` (audio_manager.gd);
  `""` = diam tanpa warning. File asli otomatis dipakai begitu ditaruh di `assets/audio/sfx/`.
- Bunyi klik tombol tertentu: `tombol.set_meta(&"sfx", &"pickup")`; `&""` = tanpa bunyi.
- File yang tidak ditemukan muncul sebagai warning `[AudioManager] file audio tidak ditemukan`.
- File mentah dari tim ada di `_audio_import/` (tidak di-commit, diabaikan Godot).
