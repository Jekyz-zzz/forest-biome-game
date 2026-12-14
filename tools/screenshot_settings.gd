extends Node
## Script debug: popup Pengaturan (SettingsPopup) dari menu utama (versi
## lengkap), peta, Jeda explore, dan Jeda mini-game runner (versi ringkas), plus
## cek otomatis tata letak dan perilaku (slider, ikon bisu, Kredit, Cara Main
## mouse/sentuh, cara menutup) dan bentuk slider dari piksel screenshot
## (nilai 10, 50, 100).
##
## Jalankan dari folder proyek (JANGAN pakai --headless, butuh render):
##   <godot.exe> --path . res://tools/screenshot_settings.tscn
##       screenshot + cek, mencetak "pengaturan: masalah: N" (target 0).
##       Save dicadangkan di awal dan dikembalikan di akhir.
##   <godot.exe> --path . res://tools/screenshot_settings.tscn -- --simpan
##   <godot.exe> --path . res://tools/screenshot_settings.tscn -- --cek
##       Cek volume tetap tersimpan setelah game ditutup lalu dibuka lagi:
##       --simpan mengubah volume lalu keluar; --cek (proses baru) memeriksa
##       save, bus audio, dan slider, menguji migrasi save lama (nyala/mati),
##       lalu mengembalikan save seperti sebelum --simpan.
## Hasil: screenshots/debug/settings_<nama>.png, lalu game keluar sendiri.

const OUT_DIR := "res://screenshots/debug"
const WAIT_FRAMES := 12
## Cadangan save antara --simpan dan --cek (dua proses terpisah).
const BACKUP_PATH := "user://pengaturan_tes_cadangan.json"
const NO_SAVE_MARK := "TIDAK_ADA_SAVE"

## Bagian gambar yang terlihat (piksel gambar), untuk cek tata letak.
const SIGN_OPAQUE := Rect2(31, 32, 1290, 685)
const BOARD_PAPER := Rect2(76, 71, 674, 462)
## Ukuran sentuh minimum (px layar 640x360; x2,25 di jendela 1440x810).
const MIN_TOUCH := 32.0
## Jarak minimum teks dari tepi tombol / muka papan nama.
const TEXT_PAD := 4.0
## Jarak coklat di mockup (px mockup) antara isi hijau dan bingkai putih,
## hanya untuk dicetak berdampingan dengan hasil ukur.
const MOCKUP_GAP := 18.0
## Toleransi ukur slider (px jendela): selisih antarsisi dan dari target.
const GAP_TOLERANCE := 1.0
const GAP_TOLERANCE_ABS := 1.5
## Tebal coklat diagonal di sudut boleh beda sejauh ini dari sisi lurus.
const CORNER_TOLERANCE := 1.5
## Papan di tengah: selisih jarak kiri-kanan / atas-bawah (px jendela).
const CENTER_TOLERANCE := 2.0
## Dua warna peredupan sementara saat mengukur jarak papan ke tepi layar:
## piksel yang tidak berubah di antara keduanya = papan padat (alpha >= 50%).
const MEASURE_DIM_A := Color(1, 0, 1, 1)
const MEASURE_DIM_B := Color(0, 1, 0, 1)

var _problems: PackedStringArray = []
var _closed_count := 0
## Gambar screenshot terakhir (untuk ukur piksel slider).
var _last_image: Image
## Bagian papan padat (alpha >= 50%) dalam piksel gambar papan; bayangan
## semi-transparan di kanan-bawah PNG tidak dihitung.
var _board_solid := Rect2i()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	if args.has("--simpan"):
		await _save_phase()
	elif args.has("--cek"):
		GameState.apply_game_window()
		await _settle()
		await _check_phase()
	else:
		await _main_phase()
	for p in _problems:
		print("[pengaturan] MASALAH: ", p)
	print("pengaturan: masalah: %d" % _problems.size())
	# Tunggu sfx terakhir selesai supaya tidak ada peringatan saat keluar.
	await get_tree().create_timer(0.8).timeout
	get_tree().quit()


# ------------------------------------------------------------- bagian utama --

func _main_phase() -> void:
	var backup: Variant = _backup_save()
	AudioManager.set_volume("music", 100)
	AudioManager.set_volume("sfx", 100)
	await _case_main_menu()
	GameState.apply_game_window()
	await _settle()
	await _case_map()
	await _case_pause("res://scenes/explore.tscn", "hujan", "explore")
	await _case_pause("res://scenes/minigame_runner.tscn", "hujan", "runner")
	_restore_save(backup)


func _case_main_menu() -> void:
	GameState.apply_menu_window()
	await get_tree().create_timer(0.3).timeout
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await _settle()
	var popup: SettingsPopup = menu._open_settings()
	await _settle()
	if popup.style != SettingsPopup.Style.LENGKAP:
		_fail("menu utama: popup bukan versi lengkap")
	await _check_layout(popup, "menu utama")
	await _shot("menu")
	# Klik di papan nama dan dahan tidak menutup; klik di luar menutup.
	popup.closed.connect(_on_closed)
	var before := _closed_count
	await _click_at(popup._title.get_global_rect().get_center())
	await _click_at(_sign_point(popup, Vector2(80, 120)))  # dahan dekat tepi kiri
	await _settle()
	if _closed_count != before:
		_fail("menu utama: klik di papan nama / dahan menutup popup")
	# Pojok kanan bawah layar menu (kini 640x360, sama dengan layar lain).
	await _click_at(Vector2(620, 345))
	await _settle()
	_expect_closed("menu utama: klik di luar papan", before + 1)
	# Tombol X juga menutup di menu utama.
	popup = menu._open_settings()
	popup.closed.connect(_on_closed)
	await _settle()
	await _click_at(popup._close_button.get_global_rect().get_center())
	await _settle()
	_expect_closed("menu utama: tombol X", before + 2)
	# Tombol KREDIT menu utama memakai popup kredit bersama.
	var credits: Control = menu._open_credits()
	await _settle()
	_check_info(credits, "kredit menu utama", "Zelowtype")
	await _shot("menu_kredit")
	await _key(KEY_ESCAPE)
	if is_instance_valid(credits):
		_fail("menu utama: Esc tidak menutup popup kredit")
	menu.queue_free()
	await get_tree().process_frame


func _case_map() -> void:
	_closed_count = 0  # hitungan dari kasus menu utama tidak ikut
	GameState.ending_shown = true  # cegah popup ending (save dikembalikan di akhir)
	var map := (load("res://scenes/map.tscn") as PackedScene).instantiate()
	add_child(map)
	await _settle()
	var popup: SettingsPopup = map._open_settings()
	popup.closed.connect(_on_closed)
	await _settle()
	if popup.style != SettingsPopup.Style.RINGKAS:
		_fail("peta: popup bukan versi ringkas")
	await _check_layout(popup, "peta")
	await _shot("peta")
	await _check_slider_shapes(popup, "peta")

	# 1) Slider Musik: tarik dari 30% ke 70%.
	var music := popup._sliders["music"] as VolumeSlider
	var sfx := popup._sliders["sfx"] as VolumeSlider
	await _drag(_slider_point(music, 30), _slider_point(music, 70))
	_expect_volume("tarik slider musik", "music", 70)
	_expect_saved("tarik slider musik", "music_volume", 70)
	await _shot("peta_musik_70")

	# 2) Ujung kiri = 0: ikon bisu, bus Music bisu.
	await _click_at(_slider_point(music, 0) - Vector2(2, 0))
	_expect_volume("klik ujung kiri musik", "music", 0)
	_expect_icon(popup, "music", true)
	_expect_bus("musik 0", "Music", true)

	# 3) Slider Efek 50%: contoh bunyi klik terdengar.
	await get_tree().create_timer(0.6).timeout  # bunyi klik sebelumnya selesai
	await _click_at(_slider_point(sfx, 50))
	_expect_volume("klik slider efek", "sfx", 50)
	if not _sfx_playing("ui_click"):
		_fail("slider efek: contoh bunyi ui_click tidak diputar")
	var expect_db := AudioManager.volume_to_db(50)
	var sfx_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))
	if absf(sfx_db - expect_db) > 0.05:
		_fail("bus SFX %.2f dB, harusnya %.2f dB" % [sfx_db, expect_db])

	# 4) Ikon Efek: bisu (SFX + Voice), lalu nyala lagi ke volume terakhir.
	await _click_at((popup._icons["sfx"] as Control).get_global_rect().get_center())
	_expect_volume("ikon efek (bisu)", "sfx", 0)
	_expect_icon(popup, "sfx", true)
	_expect_bus("efek bisu", "SFX", true)
	_expect_bus("efek bisu", "Voice", true)
	if sfx.value != 0:
		_fail("ikon efek: slider tidak ikut 0 (%d)" % sfx.value)
	await _mouse_move(Vector2(4, 4))
	await _settle()
	await _shot("peta_volume_0")
	await _click_at((popup._icons["sfx"] as Control).get_global_rect().get_center())
	_expect_volume("ikon efek (nyala)", "sfx", 50)
	_expect_icon(popup, "sfx", false)
	_expect_bus("efek nyala", "Voice", false)
	await _click_at((popup._icons["music"] as Control).get_global_rect().get_center())
	_expect_volume("ikon musik (nyala, kembali ke volume terakhir)", "music", 70)

	# 5) Cara Main versi mouse/keyboard, tutup dengan klik di luar panel.
	await _click_at(_button(popup, "Cara Main").get_global_rect().get_center())
	await _settle()
	if not popup.info_open():
		_fail("Cara Main tidak terbuka")
	else:
		_check_info(popup._info, "cara main (mouse)", "Esc atau P")
		await _shot("peta_cara_main")
		await _click_at(Vector2(6, 354))
		await _settle()
		if popup.info_open():
			_fail("Cara Main: klik di luar panel tidak menutup")
		if not is_instance_valid(popup) or _closed_count > 0:
			_fail("Cara Main: klik di luar ikut menutup popup Pengaturan")

	# 6) Cara Main versi sentuh (ketuk sungguhan), lalu kembali ke mouse.
	await _tap_at(_button(popup, "Cara Main").get_global_rect().get_center())
	await _settle()
	if not popup.info_open():
		_fail("Cara Main (sentuh) tidak terbuka")
	else:
		_check_info(popup._info, "cara main (sentuh)", "pakai keyboard")
		await _shot("peta_cara_main_sentuh")
		await _mouse_move(Vector2(20, 20))
		await _settle()
		if _find_label(popup._info, "Esc atau P") == null:
			_fail("Cara Main: isi tidak kembali ke versi mouse setelah mouse bergerak")
		await _key(KEY_ESCAPE)
		if popup.info_open():
			_fail("Cara Main: Esc tidak menutup")
		if _closed_count > 0:
			_fail("Cara Main: Esc ikut menutup popup Pengaturan")

	# 7) Kredit.
	await _click_at(_button(popup, "Kredit").get_global_rect().get_center())
	await _settle()
	if not popup.info_open():
		_fail("Kredit tidak terbuka")
	else:
		_check_info(popup._info, "kredit (pengaturan)", "Zelowtype")
		await _shot("peta_kredit")
		await _click_at(_find_button(popup._info, "Tutup").get_global_rect().get_center())
		await _settle()
		if popup.info_open():
			_fail("Kredit: tombol Tutup tidak menutup")

	# 8) Klik di papan dan di papan nama tidak menutup; klik di luar menutup.
	await _click_at(popup._board.get_global_rect().get_center() + Vector2(0, 70))
	await _click_at(popup._title.get_global_rect().get_center())
	await _settle()
	if _closed_count > 0:
		_fail("klik di papan / papan nama menutup popup")
	await _click_at(Vector2(600, 340))
	await _settle()
	_expect_closed("klik di luar papan", 1)

	# 9) Esc, P, dan X.
	for how in ["Esc", "P", "X"]:
		popup = map._open_settings()
		popup.closed.connect(_on_closed)
		await _settle()
		var before := _closed_count
		match how:
			"Esc":
				await _key(KEY_ESCAPE)
			"P":
				await _key(KEY_P)
			"X":
				await _click_at(popup._close_button.get_global_rect().get_center())
		await _settle()
		_expect_closed(how, before + 1)
	map.queue_free()
	await get_tree().process_frame


## Pengaturan dari menu Jeda: game tetap jeda, tutup kembali ke menu Jeda.
func _case_pause(path: String, biome_id: String, label: String) -> void:
	GameState.current_biome = biome_id
	var sc := (load(path) as PackedScene).instantiate()
	add_child(sc)
	await _settle()
	await get_tree().create_timer(1.0).timeout
	sc._set_paused(true)
	await _settle()
	var btn := _find_button(sc._pause_menu, "Pengaturan")
	if btn == null:
		_fail("%s: tombol Pengaturan tidak ada di menu Jeda" % label)
		sc.queue_free()
		return
	_check_inside(_panel_of(sc._pause_menu), "%s: menu Jeda" % label, 2.0)
	await _shot("%s_jeda" % label)

	for how in ["Esc", "X", "luar"]:
		await _click_at(btn.get_global_rect().get_center())
		await _settle()
		if not sc._settings_open():
			_fail("%s: Pengaturan tidak terbuka dari Jeda" % label)
			break
		if sc._pause_menu.visible:
			_fail("%s: menu Jeda masih tampil di belakang Pengaturan" % label)
		if how == "Esc":
			if sc._settings_popup.style != SettingsPopup.Style.RINGKAS:
				_fail("%s: popup bukan versi ringkas" % label)
			await _check_layout(sc._settings_popup, label)
			await _shot("%s_pengaturan" % label)
			await _check_still_paused(sc, label)
		match how:
			"Esc":
				await _key(KEY_ESCAPE)
			"X":
				await _click_at(sc._settings_popup._close_button.get_global_rect().get_center())
			"luar":
				await _click_at(Vector2(6, 354))
		await _settle()
		if sc._settings_open():
			_fail("%s: %s tidak menutup Pengaturan" % [label, how])
		if not sc._paused:
			_fail("%s: game tidak jeda lagi setelah %s" % [label, how])
		if not sc._pause_menu.visible:
			_fail("%s: menu Jeda tidak kembali setelah %s" % [label, how])
	await _shot("%s_jeda_kembali" % label)
	sc._set_paused(false)
	sc.queue_free()
	await get_tree().process_frame


func _check_still_paused(sc: Node, label: String) -> void:
	if sc.has_method("_game_tick"):
		var t: float = sc.time_left
		await get_tree().create_timer(0.6).timeout
		if not is_equal_approx(t, sc.time_left):
			_fail("%s: waktu berjalan saat Pengaturan terbuka (%.2f -> %.2f)" % [label, t, sc.time_left])
	else:
		var player: BinarPlayer = sc._player
		if player.control_mode != BinarPlayer.ControlMode.LOCKED:
			_fail("%s: Binar tidak terkunci saat Pengaturan terbuka" % label)


# ---------------------------------------------------------- simpan / cek --

func _save_phase() -> void:
	if not FileAccess.file_exists(BACKUP_PATH):
		var f := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
		if FileAccess.file_exists(GameState.SAVE_PATH):
			f.store_buffer(FileAccess.get_file_as_bytes(GameState.SAVE_PATH))
		else:
			f.store_string(NO_SAVE_MARK)
		f.close()
	AudioManager.set_volume("music", 30)
	AudioManager.set_volume("sfx", 70)
	AudioManager.toggle_mute("sfx")
	print("[pengaturan] --simpan: musik 30, efek 70 lalu dibisukan lewat ikon. Jalankan --cek.")


func _check_phase() -> void:
	if not FileAccess.file_exists(BACKUP_PATH):
		_fail("--cek: jalankan --simpan dulu")
		return
	# Proses baru: GameState sudah memuat save, AudioManager sudah menerapkannya.
	_expect_volume("setelah dibuka lagi", "music", 30)
	_expect_volume("setelah dibuka lagi", "sfx", 0)
	if int(GameState.settings.get("sfx_last", 0)) != 70:
		_fail("sfx_last %s, harusnya 70" % GameState.settings.get("sfx_last"))
	var music_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	if absf(music_db - AudioManager.volume_to_db(30)) > 0.05:
		_fail("bus Music %.2f dB setelah dibuka lagi, harusnya %.2f" % [music_db, AudioManager.volume_to_db(30)])
	_expect_bus("setelah dibuka lagi", "Music", false)
	_expect_bus("setelah dibuka lagi", "SFX", true)
	_expect_bus("setelah dibuka lagi", "Voice", true)
	print("[pengaturan] dibuka lagi: musik %d (%.1f dB), efek %d, efek terakhir %d" % [
		AudioManager.get_volume("music"), music_db, AudioManager.get_volume("sfx"),
		int(GameState.settings.get("sfx_last", 0))])

	var popup := SettingsPopup.open(self)
	await _settle()
	if (popup._sliders["music"] as VolumeSlider).value != 30:
		_fail("slider musik tidak 30 setelah dibuka lagi")
	if (popup._sliders["sfx"] as VolumeSlider).value != 0:
		_fail("slider efek tidak 0 setelah dibuka lagi")
	_expect_icon(popup, "sfx", true)
	_expect_icon(popup, "music", false)
	await _shot("dibuka_lagi")
	await _click_at((popup._icons["sfx"] as Control).get_global_rect().get_center())
	_expect_volume("ikon efek setelah dibuka lagi", "sfx", 70)
	popup.close()
	await _settle()

	# Migrasi save lama: toggle nyala/mati -> 100/0.
	# [isi settings di save, musik, efek, musik terakhir, efek terakhir]
	for old in [
		[{"music": false, "sfx": true}, 0, 100, 100, 100],
		[{"music": true, "sfx": false}, 100, 0, 100, 100],
		[{"music_volume": 40.0, "sfx_volume": 0.0, "music_last": 40.0, "sfx_last": 60.0}, 40, 0, 40, 60],
	]:
		_write_save({"coins": 5, "settings": old[0]})
		GameState.load_game()
		AudioManager.apply_settings()
		var s := GameState.settings
		var ok: bool = (
			AudioManager.get_volume("music") == old[1] and AudioManager.get_volume("sfx") == old[2]
			and int(s["music_last"]) == old[3] and int(s["sfx_last"]) == old[4]
			and not s.has("music") and not s.has("sfx")
			and typeof(s["music_volume"]) == TYPE_INT
		)
		if not ok:
			_fail("migrasi %s -> %s" % [old[0], s])
		else:
			print("[pengaturan] migrasi %s -> %s" % [old[0], s])
	_expect_bus("migrasi terakhir (efek 0)", "SFX", true)
	if int(GameState.settings["sfx_last"]) != 60:
		_fail("migrasi: sfx_last hilang (%s)" % GameState.settings["sfx_last"])

	# Kembalikan save seperti sebelum --simpan.
	var data := FileAccess.get_file_as_bytes(BACKUP_PATH)
	if data.get_string_from_utf8() == NO_SAVE_MARK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	else:
		var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
		f.store_buffer(data)
		f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP_PATH))
	GameState.load_game()
	AudioManager.apply_settings()
	print("[pengaturan] save dikembalikan seperti sebelum --simpan")


func _write_save(data: Dictionary) -> void:
	var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


# ------------------------------------------------------------ cek layout --

func _check_layout(popup: SettingsPopup, where: String) -> void:
	await _mouse_move(Vector2(2, 2))  # lepas hover (skala tombol kembali 1)
	var screen := popup.get_viewport_rect()
	var lengkap := popup.style == SettingsPopup.Style.LENGKAP
	var frame_pos := popup._frame.global_position
	var want_frame := screen.size / 2.0 - SettingsPopup.screen_rect(SettingsPopup.BOARD_VISIBLE).get_center()
	if frame_pos.distance_to(want_frame) > 0.5:
		_fail("%s: area popup tidak di posisinya (%s, harusnya %s)" % [where, frame_pos, want_frame])

	var dim := popup.get_node("Dim") as ColorRect
	var want_dim := SettingsPopup.DIM_LENGKAP.a if lengkap else SettingsPopup.DIM_RINGKAS.a
	if dim == null or absf(dim.color.a - want_dim) > 0.005:
		_fail("%s: peredupan %s, harusnya %.2f" % [where, dim.color.a if dim else -1.0, want_dim])

	var board := popup._board.get_global_rect()
	var board_scale := popup._board.size / Vector2(popup._board.texture.get_size())
	var paper := Rect2(popup._board.global_position + BOARD_PAPER.position * board_scale, BOARD_PAPER.size * board_scale)
	var close_art := popup._close_button.get_node("Art") as Control
	if lengkap:
		_check_sign(popup, screen, frame_pos, where)
	else:
		_check_plank(popup, screen, _board_visible(popup), paper, close_art.get_global_rect(), where)
	# Area klik tombol X utuh di layar.
	_check_rect_inside(popup._close_button.get_global_rect(), screen, "%s: area klik tombol X" % where, 0.0)
	var parts := {
		"papan": board,
		"tombol X": close_art.get_global_rect(),
	}
	var content := {}
	for kind in ["music", "sfx"]:
		content["ikon " + kind] = (popup._icons[kind] as Control).get_global_rect()
		content["slider " + kind] = (popup._sliders[kind] as Control).get_global_rect()
	for b in popup._buttons:
		content["tombol " + b.text] = b.get_global_rect()
	parts.merge(content)
	for part in parts:
		_check_rect_inside(parts[part], screen, "%s: %s" % [where, part], 1.0)
	# Isi papan di dalam kertas (termasuk bayangan 1,5 px).
	for part in content:
		var r: Rect2 = content[part]
		var shadow := SettingsPopup.BOX_SHADOW_OFFSET.max(VolumeSlider.SHADOW_OFFSET_PX * SettingsPopup.MOCKUP_SCALE)
		r = r.grow_individual(0, 0, shadow.x, shadow.y)
		_check_rect_inside(r, paper, "%s: %s di kertas papan" % [where, part], 0.0)
	# Tidak saling menimpa.
	var names := content.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			if (content[names[i]] as Rect2).grow(-0.5).intersects(content[names[j]]):
				_fail("%s: %s menimpa %s" % [where, names[i], names[j]])

	# Posisi sesuai mockup (relatif terhadap area 640x360; papan nama versi
	# lengkap dicek terpisah di _check_sign karena ditambatkan ke tepi kiri).
	var mock := {
		"papan": [popup._board.get_global_rect(), SettingsPopup.BOARD_RECT],
		"tombol X": [close_art.get_global_rect(), SettingsPopup.CLOSE_RECT],
		"slider musik": [(popup._sliders["music"] as Control).get_global_rect(), SettingsPopup.SLIDER_RECTS["music"]],
		"slider efek": [(popup._sliders["sfx"] as Control).get_global_rect(), SettingsPopup.SLIDER_RECTS["sfx"]],
		"ikon musik": [(popup._icons["music"] as Control).get_global_rect(), SettingsPopup.ICON_RECTS["music"]],
		"ikon efek": [(popup._icons["sfx"] as Control).get_global_rect(), SettingsPopup.ICON_RECTS["sfx"]],
		"tombol Kredit": [popup._buttons[0].get_global_rect(), SettingsPopup.BUTTON_RECTS[0]],
		"tombol Cara Main": [popup._buttons[1].get_global_rect(), SettingsPopup.BUTTON_RECTS[1]],
	}
	var worst := 0.0
	for part in mock:
		var got: Rect2 = mock[part][0]
		var want := SettingsPopup.screen_rect(mock[part][1])
		want.position += frame_pos
		var d := maxf(got.position.distance_to(want.position), got.end.distance_to(want.end))
		worst = maxf(worst, d)
		if d > 1.0:
			_fail("%s: %s bergeser %.1f px dari mockup (%s, mockup %s)" % [where, part, d, got, want])
	print("[pengaturan] %s: selisih terbesar dari mockup %.2f px" % [where, worst])

	# Teks muat (judul versi ringkas dicek di _check_plank).
	var title := popup._title
	var tw := _text_width(title, title.text)
	var face := title.get_global_rect()
	if lengkap and (tw + 2.0 * TEXT_PAD > face.size.x or title.get_minimum_size().y > face.size.y):
		_fail("%s: \"%s\" (%.0f px) tidak muat di papan nama (%.0f px)" % [where, title.text, tw, face.size.x])
	for b in popup._buttons:
		var bw := _text_width(b, b.text)
		if bw + 2.0 * (TEXT_PAD + SettingsPopup.BOX_FRAME_WIDTH) > b.size.x:
			_fail("%s: teks \"%s\" (%.0f px) terlalu lebar untuk tombol (%.0f px)" % [where, b.text, bw, b.size.x])
		print("[pengaturan] %s: tombol %s teks %.0f px / tombol %.0f px" % [where, b.text, bw, b.size.x])
	print("[pengaturan] %s: judul %.0f px / %s %.0f px" % [where, tw, "muka papan nama" if lengkap else "label papan judul", face.size.x])

	# Ukuran sentuh.
	var touch := {
		"tombol X (area klik)": popup._close_button.size,
		"tombol Kredit": popup._buttons[0].size,
		"tombol Cara Main": popup._buttons[1].size,
	}
	for kind in ["music", "sfx"]:
		touch["ikon " + kind] = (popup._icons[kind] as Control).size
		touch["slider " + kind] = (popup._sliders[kind] as Control).size
	for part in touch:
		var s: Vector2 = touch[part]
		if minf(s.x, s.y) < MIN_TOUCH:
			_fail("%s: %s terlalu kecil untuk disentuh (%s)" % [where, part, s])

	await _check_centered(popup, where)


## Versi lengkap: ujung potongan dahan di luar tepi kiri layar, muka papan nama
## (tulisan "Pengaturan") utuh di layar, tingginya ikut papan seperti di mockup
## (dijepit di layar pendek).
func _check_sign(popup: SettingsPopup, screen: Rect2, frame_pos: Vector2, where: String) -> void:
	var s := popup._sign
	if s == null:
		_fail("%s: papan gantung tidak ada di versi lengkap" % where)
		return
	var k := s.size / Vector2(s.texture.get_size())
	var opaque := Rect2(s.global_position + SIGN_OPAQUE.position * k, SIGN_OPAQUE.size * k)
	var face := Rect2(s.global_position + SettingsPopup.SIGN_FACE.position * k, SettingsPopup.SIGN_FACE.size * k)
	if opaque.position.x >= 0.0:
		_fail("%s: ujung dahan terlihat di x = %.1f (harus di luar layar)" % [where, opaque.position.x])
	_check_rect_inside(face, screen, "%s: muka papan nama" % where, 2.0)
	if opaque.position.y < 0.0 or opaque.end.y > screen.size.y:
		_fail("%s: papan gantung keluar atas/bawah layar (%s)" % [where, opaque])
	var want_y := maxf(
		frame_pos.y + SettingsPopup.screen_rect(SettingsPopup.SIGN_RECT).position.y,
		SettingsPopup.SIGN_TOP_MARGIN - SIGN_OPAQUE.position.y * SettingsPopup.MOCKUP_SCALE
	)
	var want := Vector2(SettingsPopup.SIGN_RECT.position.x * SettingsPopup.MOCKUP_SCALE, want_y)
	if s.global_position.distance_to(want) > 0.5 or not s.size.is_equal_approx(SettingsPopup.SIGN_RECT.size * SettingsPopup.MOCKUP_SCALE):
		_fail("%s: papan gantung di %s ukuran %s, harusnya %s" % [where, s.global_position, s.size, want])
	if popup._title_plank != null:
		_fail("%s: papan judul ringkas ikut tampil di versi lengkap" % where)
	print("[pengaturan] %s: ujung dahan x = %.1f, papan gantung y %.1f..%.1f, muka papan nama x %.1f..%.1f y %.1f..%.1f" % [
		where, opaque.position.x, opaque.position.y, opaque.end.y, face.position.x, face.end.x, face.position.y, face.end.y])


## Versi ringkas: tanpa dahan/semak; papan judul kecil di tengah tepi atas
## papan (tidak menutupi kertas dan tombol X).
func _check_plank(popup: SettingsPopup, screen: Rect2, board: Rect2, paper: Rect2, close_art: Rect2, where: String) -> void:
	if popup._sign != null or popup.find_child("Sign", true, false) != null:
		_fail("%s: papan gantung (dahan + semak) tampil di versi ringkas" % where)
	var plank := popup._title_plank
	if plank == null:
		_fail("%s: papan judul ringkas tidak ada" % where)
		return
	var r := plank.get_global_rect()
	_check_rect_inside(r, screen, "%s: papan judul" % where, 1.0)
	if absf(r.get_center().x - board.get_center().x) > 0.5:
		_fail("%s: papan judul tidak di tengah papan (%.1f vs %.1f)" % [where, r.get_center().x, board.get_center().x])
	if absf(r.get_center().y - (board.position.y + SettingsPopup.PLANK_CENTER_Y)) > 0.5:
		_fail("%s: papan judul tidak menempel di tepi atas papan" % where)
	if r.end.y > paper.position.y:
		_fail("%s: papan judul menutupi kertas papan (%.1f > %.1f)" % [where, r.end.y, paper.position.y])
	if r.intersects(close_art):
		_fail("%s: papan judul menimpa tombol X" % where)
	var title := popup._title
	var tw := _text_width(title, title.text)
	var label_r := title.get_global_rect()
	if tw > label_r.size.x + 0.5 or not r.encloses(label_r):
		_fail("%s: judul (%.0f px) tidak muat di papan judul (%.0f px)" % [where, tw, label_r.size.x])
	print("[pengaturan] %s: papan judul %s" % [where, r])


## Bagian papan padat (alpha >= 50%), koordinat layar.
func _board_visible(popup: SettingsPopup) -> Rect2:
	var b := popup._board
	if _board_solid.size == Vector2i.ZERO:
		var img := b.texture.get_image()
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		var data := img.get_data()
		var w := img.get_width()
		var x0 := w
		var y0 := img.get_height()
		var x1 := -1
		var y1 := -1
		for y in img.get_height():
			for x in w:
				if data[(y * w + x) * 4 + 3] >= 128:
					x0 = mini(x0, x)
					x1 = maxi(x1, x)
					y0 = mini(y0, y)
					y1 = maxi(y1, y)
		_board_solid = Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
		print("[pengaturan] papan padat (alpha >= 50%%) di piksel gambar: %s" % _board_solid)
	var k := b.size / Vector2(b.texture.get_size())
	return Rect2(b.global_position + Vector2(_board_solid.position) * k, Vector2(_board_solid.size) * k)


## Papan di tengah, diukur dari piksel: X / papan judul / papan gantung
## disembunyikan, peredupan diganti magenta lalu hijau pekat; piksel yang sama
## di kedua screenshot = papan padat (bayangan semi-transparan berubah warna).
## Jarak kiri = kanan dan atas = bawah (px jendela).
func _check_centered(popup: SettingsPopup, where: String) -> void:
	var dim := popup.get_node("Dim") as ColorRect
	var keep_dim := dim.color
	var hidden: Array[CanvasItem] = [popup._close_button]
	if popup._sign != null:
		hidden.append(popup._sign)
	if popup._title_plank != null:
		hidden.append(popup._title_plank)
	dim.color = MEASURE_DIM_A
	for n in hidden:
		n.visible = false
	await _mouse_move(Vector2(2, 2))
	await _settle()
	await _shot("%s_tengah" % where.replace(" ", "_"))
	var img := _last_image
	dim.color = MEASURE_DIM_B
	await _settle()
	await RenderingServer.frame_post_draw
	var img_b := get_viewport().get_texture().get_image()
	dim.color = keep_dim
	for n in hidden:
		n.visible = true
	await _settle()

	img.convert(Image.FORMAT_RGBA8)
	img_b.convert(Image.FORMAT_RGBA8)
	var xf := get_tree().root.get_final_transform()
	var screen := popup.get_viewport_rect()
	var s0 := xf * screen.position
	var s1 := xf * screen.end
	var expect := _board_visible(popup)
	var region := Rect2(xf * expect.position, xf.basis_xform(expect.size)).grow(30.0 * xf.get_scale().x)
	region = region.intersection(Rect2(s0, s1 - s0))
	var box := _solid_box(img, img_b, Rect2i(region))
	if box.size == Vector2i.ZERO:
		_fail("%s: papan tidak ditemukan di screenshot ukur" % where)
		return
	var left := box.position.x - s0.x
	var right := s1.x - box.end.x
	var top := box.position.y - s0.y
	var bottom := s1.y - box.end.y
	if absf(left - right) > CENTER_TOLERANCE or absf(top - bottom) > CENTER_TOLERANCE:
		_fail("%s: papan tidak di tengah layar (kiri %.0f, kanan %.0f, atas %.0f, bawah %.0f px)" % [
			where, left, right, top, bottom])
	print("[pengaturan] %s: jarak papan ke tepi layar kiri %.0f, kanan %.0f, atas %.0f, bawah %.0f px (jendela %dx%d)" % [
		where, left, right, top, bottom, roundi(s1.x - s0.x), roundi(s1.y - s0.y)])


## Kotak terkecil yang memuat semua piksel padat di `area`: hijau di atas
## latar magenta (g = 0) dan di atas latar hijau (g = 255) beda < 50%.
func _solid_box(img: Image, img_b: Image, area: Rect2i) -> Rect2i:
	var data := img.get_data()
	var data_b := img_b.get_data()
	var w := img.get_width()
	var x0 := area.end.x
	var y0 := area.end.y
	var x1 := area.position.x - 1
	var y1 := area.position.y - 1
	for y in range(area.position.y, area.end.y):
		var row := y * w * 4
		for x in range(area.position.x, area.end.x):
			var i := row + x * 4
			if data_b[i + 1] - data[i + 1] < 128:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
	if x1 < x0:
		return Rect2i()
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


## Bentuk slider dari piksel screenshot di nilai 10, 50, 100 (plus gambar zoom
## kedua ujung slider musik).
func _check_slider_shapes(popup: SettingsPopup, where: String) -> void:
	var keep := [AudioManager.get_volume("music"), AudioManager.get_volume("sfx")]
	for v in [10, 50, 100]:
		AudioManager.set_volume("music", v)
		AudioManager.set_volume("sfx", v)
		popup._refresh()
		await _mouse_move(Vector2(2, 2))
		await _settle()
		await _shot("%s_slider_%d" % [where, v])
		var img := _last_image
		for kind in ["music", "sfx"]:
			_measure_slider(img, popup._sliders[kind] as VolumeSlider, "%s: slider %s %d%%" % [where, kind, v])
		_save_slider_zoom(img, popup._sliders["music"] as VolumeSlider, "%s_slider_%d_zoom" % [where, v])
	AudioManager.set_volume("music", keep[0])
	AudioManager.set_volume("sfx", keep[1])
	popup._refresh()
	await _settle()


## Tebal coklat diukur lewat sinar dari dalam isi hijau ke bingkai putih:
## atas, bawah, kiri (kanan di 100%), dan diagonal di sudut ujung isi.
## Semua sisi sama; sudut sama dengan sisi lurus (lekuk isi ikut lekuk lubang);
## tidak ada piksel terang (celah) di dalam lubang dekat ujung.
func _measure_slider(img: Image, s: VolumeSlider, where: String) -> void:
	var xf := get_tree().root.get_final_transform()
	var k := xf.get_scale().x
	var a := s.asset_scale()
	var fill := s.fill_rect()
	var g := _render_origin(s)
	var r := VolumeSlider.FILL_RADIUS * a
	var gap_want := (VolumeSlider.FILL_INSET - VolumeSlider.TRACK_FRAME) * a * k
	var c := fill.get_center()
	var lc := fill.position.x + r
	var rc := fill.end.x - r
	var rays := {
		"atas": [Vector2(c.x, c.y), Vector2.UP],
		"bawah": [Vector2(c.x, c.y), Vector2.DOWN],
		"kiri": [Vector2(lc, c.y), Vector2.LEFT],
		"sudut kiri atas": [Vector2(lc, fill.position.y + r), Vector2(-1, -1)],
		"sudut kiri bawah": [Vector2(lc, fill.end.y - r), Vector2(-1, 1)],
	}
	if s.value >= 100:
		rays["kanan"] = [Vector2(rc, c.y), Vector2.RIGHT]
		rays["sudut kanan atas"] = [Vector2(rc, fill.position.y + r), Vector2(1, -1)]
		rays["sudut kanan bawah"] = [Vector2(rc, fill.end.y - r), Vector2(1, 1)]
	var got := {}
	var lo := INF
	var hi := -INF
	for part in rays:
		var ray: Array = rays[part]
		var d := _ray_gap(img, xf * (g + (ray[0] as Vector2)), (ray[1] as Vector2).normalized())
		if d < 0.0:
			_fail("%s: %s: urutan isi -> coklat -> bingkai putih tidak ditemukan (celah?)" % [where, part])
			return
		got[part] = d
		if not String(part).begins_with("sudut"):
			lo = minf(lo, d)
			hi = maxf(hi, d)
			if absf(d - gap_want) > GAP_TOLERANCE_ABS:
				_fail("%s: coklat %s %.1f px, harusnya %.1f px" % [where, part, d, gap_want])
	if hi - lo > GAP_TOLERANCE:
		_fail("%s: tebal coklat tidak sama (%s)" % [where, got])
	var straight := (lo + hi) / 2.0
	for part in got:
		if String(part).begins_with("sudut") and absf(float(got[part]) - straight) > CORNER_TOLERANCE:
			_fail("%s: %s coklat %.1f px, sisi lurus %.1f px (sudut tidak ikut lekuk lubang)" % [
				where, part, got[part], straight])
	var light := _light_in_hole(img, s)
	if light > 0:
		_fail("%s: %d piksel celah terang di dalam lubang dekat ujung" % [where, light])
	var parts := PackedStringArray()
	for part in got:
		parts.append("%s %.1f" % [part, got[part]])
	print("[pengaturan] %s: coklat (px jendela) %s; target %.1f, mockup %.1f; celah %d" % [
		where, ", ".join(parts), gap_want, MOCKUP_GAP * SettingsPopup.MOCKUP_SCALE * k, light])


## Jarak (px jendela) dari piksel hijau terakhir sampai piksel putih pertama di
## sepanjang sinar; -1 bila sinar tidak melewati hijau lalu putih.
func _ray_gap(img: Image, start: Vector2, dir: Vector2) -> float:
	var step := 0.25
	var last_green := -1.0
	var t := 0.0
	while t < 90.0:
		var p := start + dir * t
		var kind := _pixel_kind(img, Vector2i(floori(p.x), floori(p.y)))
		if kind == "G":
			last_green = t
		elif kind == "W":
			return t - last_green - step if last_green >= 0.0 else -1.0
		t += step
	return -1.0


## "G" hijau (isi), "W" putih (bingkai; campuran tepi lebih dari separuh putih
## ikut), "B" lainnya (coklat, campuran coklat-hijau).
func _pixel_kind(img: Image, p: Vector2i) -> String:
	if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height():
		return "W"
	var col := img.get_pixelv(p)
	if col.g > col.r + 0.06 and col.g > col.b + 0.16:
		return "G"
	if minf(col.r, minf(col.g, col.b)) > 0.7:
		return "W"
	return "B"


## Piksel terang (bukan coklat/hijau) di dalam lubang coklat dekat kedua ujung,
## 1,5 px jendela dari tepi lubang (lekuk ujung ikut diperhitungkan).
func _light_in_hole(img: Image, s: VolumeSlider) -> int:
	var xf := get_tree().root.get_final_transform()
	var k := xf.get_scale().x
	var hole := s.track_rect()
	var radius := (VolumeSlider.TRACK_RADIUS - VolumeSlider.TRACK_FRAME) * s.asset_scale()
	var shrink := 1.5 / k
	var inner := hole.grow(-shrink)
	var rad := radius - shrink
	var count := 0
	for end_x in [inner.position.x, inner.end.x - inner.size.y]:
		var area := Rect2(_render_origin(s) + Vector2(end_x, inner.position.y), Vector2(inner.size.y, inner.size.y))
		var a0 := xf * area.position
		var a1 := xf * area.end
		for py in range(ceili(a0.y), floori(a1.y)):
			for px in range(ceili(a0.x), floori(a1.x)):
				var local := xf.affine_inverse() * Vector2(px + 0.5, py + 0.5) - _render_origin(s)
				if not _in_round_rect(local, inner, rad):
					continue
				var col := img.get_pixel(px, py)
				if minf(col.r, minf(col.g, col.b)) > 0.6 or col.b > col.g + 0.1:
					count += 1
	return count


## Posisi gambar sebuah Control di layar seperti yang dirender: Godot membulatkan
## posisi lokal tiap Control ke piksel bulat (gui/common/snap_controls_to_pixels).
## Rantai induk di sini tanpa skala/rotasi.
func _render_origin(c: CanvasItem) -> Vector2:
	var p := Vector2.ZERO
	var n: Node = c
	while n is CanvasItem:
		if n is Control:
			p += ((n as Control).position + Vector2(0.5, 0.5)).floor()
		elif n is Node2D:
			p += (n as Node2D).position
		n = n.get_parent()
	return p


func _in_round_rect(p: Vector2, rect: Rect2, radius: float) -> bool:
	if not rect.has_point(p):
		return false
	var cx := clampf(p.x, rect.position.x + radius, rect.end.x - radius)
	var cy := clampf(p.y, rect.position.y + radius, rect.end.y - radius)
	return p.distance_to(Vector2(cx, cy)) <= radius


## Gambar zoom 4x kedua ujung slider (px jendela asli, filter terdekat).
func _save_slider_zoom(img: Image, s: VolumeSlider, shot_name: String) -> void:
	var xf := get_tree().root.get_final_transform()
	var r := Rect2(xf * s.global_position, xf.basis_xform(s.size)).grow(4.0)
	var w := roundi(r.size.y * 1.6)
	var h := roundi(r.size.y)
	var crops := [
		Rect2i(roundi(r.position.x), roundi(r.position.y), w, h),
		Rect2i(roundi(r.end.x) - w, roundi(r.position.y), w, h),
	]
	var z := 4
	var gap := 16
	var out := Image.create(w * z * 2 + gap, h * z, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.15, 0.15, 0.15))
	for i in crops.size():
		var part := img.get_region(crops[i])
		part.convert(Image.FORMAT_RGBA8)
		part.resize(w * z, h * z, Image.INTERPOLATE_NEAREST)
		out.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(i * (w * z + gap), 0))
	var path := "%s/settings_%s.png" % [OUT_DIR, shot_name]
	var err := out.save_png(ProjectSettings.globalize_path(path))
	print("[pengaturan] %s -> %s" % [path, error_string(err)])


## Popup info (Kredit / Cara Main): panel di layar, teks yang dicari ada.
func _check_info(popup: Control, where: String, must_have: String) -> void:
	var panel := _panel_of(popup)
	_check_inside(panel, where, 4.0)
	if _find_label(popup, must_have) == null:
		_fail("%s: teks \"%s\" tidak ada" % [where, must_have])
	for l in popup.find_children("*", "Label", true, false):
		var label := l as Label
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.size.x + 0.5 < label.get_minimum_size().x:
			_fail("%s: teks terpotong \"%s\"" % [where, label.text])
		if label.get_line_count() > label.get_visible_line_count():
			_fail("%s: baris tersembunyi \"%s\"" % [where, label.text])


func _check_inside(c: Control, where: String, margin: float) -> void:
	if c == null:
		_fail("%s: panel tidak ditemukan" % where)
		return
	_check_rect_inside(c.get_global_rect(), c.get_viewport_rect(), where, margin)


func _check_rect_inside(r: Rect2, area: Rect2, where: String, margin: float) -> void:
	if not area.grow(-margin).grow(0.01).encloses(r):
		_fail("%s keluar batas: %s (batas %s)" % [where, r, area.grow(-margin)])


func _panel_of(root: Node) -> Control:
	var found := root.find_children("*", "PanelContainer", true, false)
	return found[0] as Control if not found.is_empty() else null


func _text_width(c: Control, text: String) -> float:
	var font := c.get_theme_font("font")
	var size := c.get_theme_font_size("font_size")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


# --------------------------------------------------------------- harapan --

func _expect_volume(where: String, kind: String, want: int) -> void:
	var got := AudioManager.get_volume(kind)
	if got != want:
		_fail("%s: volume %s %d, harusnya %d" % [where, kind, got, want])


func _expect_saved(where: String, key: String, want: int) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GameState.SAVE_PATH))
	var got := int((parsed as Dictionary).get("settings", {}).get(key, -1)) if parsed is Dictionary else -1
	if got != want:
		_fail("%s: save %s = %d, harusnya %d" % [where, key, got, want])


func _expect_icon(popup: SettingsPopup, kind: String, muted: bool) -> void:
	var icon := popup._icons[kind] as TextureButton
	var want: String = SettingsPopup.SOUND_ICONS[kind][1 if muted else 0]
	if icon.texture_normal == null or icon.texture_normal.resource_path != want:
		_fail("ikon %s: %s, harusnya %s" % [kind, icon.texture_normal.resource_path if icon.texture_normal else "-", want.get_file()])


func _expect_bus(where: String, bus_name: String, muted: bool) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if AudioServer.is_bus_mute(idx) != muted:
		_fail("%s: bus %s bisu = %s, harusnya %s" % [where, bus_name, AudioServer.is_bus_mute(idx), muted])


func _expect_closed(how: String, want_count: int) -> void:
	if _closed_count != want_count:
		_fail("%s tidak menutup popup Pengaturan (closed %d kali, harusnya %d)" % [how, _closed_count, want_count])


func _on_closed() -> void:
	_closed_count += 1


func _sfx_playing(id: String) -> bool:
	for p in AudioManager._sfx:
		var player := p as AudioStreamPlayer
		if player.playing and player.stream != null and player.stream.resource_path.get_file().get_basename() == id:
			return true
	return false


func _fail(text: String) -> void:
	_problems.append(text)


# --------------------------------------------------------------- bantuan --

## Titik di ujung isi untuk nilai `percent` (klik di sini memilih nilai itu).
func _slider_point(s: VolumeSlider, percent: int) -> Vector2:
	return s.global_position + Vector2(s.end_x(percent), s.size.y / 2.0)


## Titik pada papan nama dalam piksel settings_sign.png (koordinat layar).
func _sign_point(popup: SettingsPopup, png_px: Vector2) -> Vector2:
	var s := popup._sign
	return s.global_position + png_px * s.size / Vector2(s.texture.get_size())


func _find_button(root: Node, text: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		if (n as Button).text == text:
			return n as Button
	return null


func _button(popup: SettingsPopup, text: String) -> Button:
	for b in popup._buttons:
		if b.text == text:
			return b
	return null


func _find_label(root: Node, text: String) -> Label:
	for n in root.find_children("*", "Label", true, false):
		if (n as Label).text.contains(text):
			return n as Label
	return null


func _mouse_move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev, true)
	await get_tree().process_frame


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev, true)
	await get_tree().process_frame


func _click_at(pos: Vector2) -> void:
	await _mouse_move(pos)
	await _mouse_button(pos, true)
	await _mouse_button(pos, false)
	await get_tree().process_frame


## Tekan di `from`, geser ke `to` (beberapa langkah), lalu lepas.
func _drag(from: Vector2, to: Vector2) -> void:
	await _mouse_move(from)
	await _mouse_button(from, true)
	for i in range(1, 6):
		var ev := InputEventMouseMotion.new()
		ev.position = from.lerp(to, i / 5.0)
		ev.global_position = ev.position
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(ev, true)
		await get_tree().process_frame
	await _mouse_button(to, false)


## Ketukan layar sentuh sungguhan (lewat Input, jadi Godot juga membuat klik
## tiruan seperti di perangkat sentuh). Posisi diubah ke koordinat jendela.
func _tap_at(pos: Vector2) -> void:
	var window_pos := get_tree().root.get_final_transform() * pos
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = pressed
		ev.position = window_pos
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame


func _backup_save() -> Variant:
	if not FileAccess.file_exists(GameState.SAVE_PATH):
		return null
	return FileAccess.get_file_as_bytes(GameState.SAVE_PATH)


func _restore_save(backup: Variant) -> void:
	if backup == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	else:
		var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	GameState.load_game()
	AudioManager.apply_settings()
	print("[pengaturan] save dikembalikan seperti sebelum tes")


func _settle() -> void:
	for i in WAIT_FRAMES:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/settings_%s.png" % [OUT_DIR, shot_name]
	_last_image = get_viewport().get_texture().get_image()
	var err := _last_image.save_png(ProjectSettings.globalize_path(path))
	print("[pengaturan] %s -> %s" % [path, error_string(err)])
