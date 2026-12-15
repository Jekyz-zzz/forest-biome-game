extends Node
## Autoload "GameState".
## Menyimpan koin, kartu power-up, progres bioma, pengaturan,
## dan menangani perpindahan scene dengan efek fade + tips loading.

const SAVE_PATH := "user://kebangkitan_save.json"
const UI_THEME_PATH := "res://assets/ui_theme.tres"
const WINDOWED_SIZE := Vector2i(1440, 810)

## Semua layar, termasuk menu utama, memakai area desain 640x360 (16:9) dan
## jendela 1440x810. Latar menu utama (45:32) diskalakan "cover" di main_menu.tscn.
const GAME_CONTENT_SIZE := Vector2i(640, 360)

## Font drop-in: taruh file dengan salah satu nama ini di assets/fonts/
## dan font otomatis dipakai untuk seluruh UI.
const CUSTOM_FONT_PATHS: Array[String] = [
	"res://assets/fonts/ui_font.ttf",
	"res://assets/fonts/ui_font.otf",
	"res://assets/fonts/UI_Font.ttf",
	"res://assets/fonts/UI_Font.otf",
]

signal coins_changed(total_coins: int)

const LOADING_TIPS: Array[String] = [
	"Menumbuhkan tunas.",
	"Mengumpulkan embun.",
	"Menyusuri rimba.",
]

## Definisi semua kartu power-up.
const CARDS := {
	"freeze5": {
		"name": "Kartu Freeze 5 Detik",
		"desc": "Waktu berhenti 5 detik di awal permainan.",
		"color": Color("4fc3f7"),
		"image": "res://assets/ui/cards/freeze5.png",
	},
	"freeze10": {
		"name": "Kartu Freeze 7 Detik",
		"desc": "Waktu berhenti 7 detik di awal permainan.",
		"color": Color("0277bd"),
		"image": "res://assets/ui/cards/freeze10.png",
	},
	"protect1": {
		"name": "Kartu Perlindungan 1x Hit",
		"desc": "Menahan satu serangan.",
		"color": Color("ffb74d"),
		"image": "res://assets/ui/cards/protect1.png",
	},
	"invincible": {
		"name": "Kartu Tameng 2x",
		"desc": "Menahan dua serangan pertama.",
		"color": Color("f06292"),
		"image": "res://assets/ui/cards/invincible.png",
	},
	"coin2x": {
		"name": "Kartu Double Koin",
		"desc": "Koin yang didapat berlipat dua.",
		"color": Color("ffd54f"),
		"image": "res://assets/ui/cards/coin2x.png",
	},
	"coin15": {
		"name": "Kartu Koin 1,5x",
		"desc": "Koin yang didapat naik 1,5 kali.",
		"color": Color("ffca28"),
		"image": "res://assets/ui/cards/coin15.png",
	},
}

var coins := 0
var equipped_card := ""
var owned_cards: Dictionary = {}
## Pengaturan suara (popup Pengaturan, lihat AudioManager.set_volume):
## "<jenis>_volume" = volume 0-100 kelipatan 10 (0 = bisu), "<jenis>_last" =
## volume terakhir di atas 0, dipakai ikon untuk membunyikan lagi setelah bisu.
## Jenis: "music" (bus Music) dan "sfx" (bus SFX + Voice).
var settings := {"music_volume": 100, "sfx_volume": 100, "music_last": 100, "sfx_last": 100}
## Tutorial "Tekan E atau klik gelembung untuk lanjut" di gelembung bicara
## explore sudah dilihat. Save lama tanpa key ini = belum pernah.
var bubble_tutorial_seen := false
## Popup Cara Main otomatis di explore pertama setelah New Game.
var howto_seen := false
var biome_progress: Dictionary = {}
var current_biome := "hujan"
var last_run: Dictionary = {}

## Satu jenis bibit dipakai untuk semua area peta.
const SEED_ID := "meranti"
const FERTILIZER_IDS: Array[String] = ["kompos", "super"]

## Batas pembelian per item toko:
## "min" = jumlah minimal sekali beli, "max" = total maksimal yang boleh dibeli.
const PURCHASE_LIMITS := {
	"meranti": {"min": 1, "max": 24},
	"kompos": {"min": 1, "max": 4},
	"super": {"min": 1, "max": 2},
}

## Jumlah pembelian tiap item. Ini sumber data untuk batas toko sekaligus
## pertumbuhan peta.
var purchase_counts: Dictionary = {"meranti": 0, "kompos": 0, "super": 0}
## Jumlah pupuk yang sudah dibeli. Peta baru mulai menghijau setelah pemain
## membeli bibit DAN pupuk, bukan salah satunya.
var fertilizer_used := 0
## Kesuburan peta. Naik setiap beli bibit/pupuk, menentukan tahap hijau peta.
var fertility := 0

## Ambang fertility untuk tahap peta 1, 2, 3. Tahap 0 (gersang) bertahan
## sampai pemain membeli bibit DAN pupuk. Ubah angkanya kalau perlu.
const MAP_STAGE_THRESHOLDS: Array[int] = [0, 3, 6, 10]

## Efek tiap item toko: "seed" = menambah bibit peta,
## "fertility" = tambahan kesuburan.
const PURCHASE_EFFECTS := {
	"meranti": {"seed": true, "fertility": 1},
	"kompos": {"seed": false, "fertility": 1},
	"super": {"seed": false, "fertility": 3},
}

## Notifikasi kecil yang ditampilkan peta saat kembali dari bioma.
var pending_map_toast := ""
## Diset splash sebelum pindah ke menu utama, lalu dikosongkan menu utama
## setelah memutar intro pembuka. Tidak disimpan: kembali ke menu dari
## mini-game/peta tidak memutar ulang intro.
var play_menu_intro := false
## Agar popup "semua bioma selesai" tidak muncul berulang-ulang tiap frame.
var ending_shown := false
## Kemajuan peta yang sudah "diumumkan" dengan suara (lihat take_map_news).
var announced_map_stage := 0
var announced_completed: Array[String] = []

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _tip_label: Label
var _switching := false
var _windowed_size := WINDOWED_SIZE


func _ready() -> void:
	_ensure_input_actions()
	load_game()
	_apply_ui_theme()
	_build_fade_layer()
	_center_window.call_deferred()


# ------------------------------------------------------------------ input --

func _ensure_input_actions() -> void:
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("jump", [KEY_W, KEY_UP, KEY_SPACE])
	_add_key_action("pause", [KEY_ESCAPE, KEY_P])
	_add_key_action("toggle_fullscreen", [KEY_F11])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()


## Layar penuh nyala/mati (F11, dan papan ketiga menu utama di versi web).
func toggle_fullscreen() -> void:
	_toggle_fullscreen()


## True saat berjalan di browser (export Web / itch.io).
func is_web() -> bool:
	return OS.has_feature("web")


func _toggle_fullscreen() -> void:
	var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		_apply_window_size(_windowed_size)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _apply_window_size(target: Vector2i) -> void:
	# Di browser ukuran canvas diatur halaman (canvas resize policy adaptive),
	# jadi jendela tidak diubah ukurannya.
	if is_web():
		return
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var size := target
	if size.x > usable.size.x or size.y > usable.size.y:
		var fit := minf(
			float(usable.size.x) / float(size.x),
			float(usable.size.y) / float(size.y)
		)
		size = Vector2i(int(float(size.x) * fit), int(float(size.y) * fit))
	DisplayServer.window_set_size(size)
	_center_window()


## Panggil saat masuk menu utama. Dulu menu memakai jendela 1350x960 (area
## 640x455); kini sama persis dengan gameplay (16:9), jadi ukuran tampil tidak
## berubah saat pindah menu utama <-> intro / peta. Nama fungsi dipertahankan
## untuk pemanggil lama (main_menu.gd, tools/screenshot_settings.gd).
func apply_menu_window() -> void:
	apply_game_window()


## Panggil saat masuk scene gameplay: area desain 640x360 (16:9).
func apply_game_window() -> void:
	_windowed_size = WINDOWED_SIZE
	var w := get_window()
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_size = GAME_CONTENT_SIZE
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	w.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
		_apply_window_size(WINDOWED_SIZE)


func _center_window() -> void:
	if is_web():
		return
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var size := DisplayServer.window_get_size()
	size.x = mini(size.x, usable.size.x)
	size.y = mini(size.y, usable.size.y)
	if size != DisplayServer.window_get_size():
		DisplayServer.window_set_size(size)
	var pos := usable.position + (usable.size - size) / 2
	DisplayServer.window_set_position(pos)


# ------------------------------------------------------------------- font --

func _apply_ui_theme() -> void:
	var theme: Theme = load(UI_THEME_PATH) as Theme
	if theme == null:
		return
	for path in CUSTOM_FONT_PATHS:
		if not ResourceLoader.exists(path):
			continue
		var font := load(path) as Font
		if font != null:
			theme.default_font = font
			# Tombol berteks panjang ("ButtonLong") ikut font teks, sama
			# seperti di ui_theme.tres.
			theme.set_font("font", "ButtonLong", font)
			break
	get_tree().root.theme = theme


func _add_key_action(action_name: String, keys: Array) -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action_name, ev)


# ------------------------------------------------------------------- fade --

func _build_fade_layer() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 1.0)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.modulate.a = 0.0
	_fade_layer.add_child(_fade_rect)

	_tip_label = Label.new()
	_tip_label.text = ""
	_tip_label.add_theme_font_size_override("font_size", 14)
	_tip_label.add_theme_color_override("font_color", Color("cfe3ba"))
	# Label menutup seluruh layar dan teksnya rata tengah dua arah, jadi
	# tulisan selalu tepat di tengah area 640x360 apa pun panjangnya. (Dulu
	# PRESET_CENTER_BOTTOM dipasang saat teks masih kosong: tepi KIRI label
	# jatuh di tengah layar, tulisan melebar ke kanan dan jatuh 130 px di bawah.)
	_tip_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_label.modulate.a = 0.0
	_fade_layer.add_child(_tip_label)


func change_scene(scene_path: String) -> void:
	## Pindah scene dengan fade hitam + tips loading acak.
	if _switching:
		return
	_switching = true
	_tip_label.text = LOADING_TIPS.pick_random()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_fade_rect, "modulate:a", 1.0, 0.3)
	tw.tween_property(_tip_label, "modulate:a", 1.0, 0.3)
	await tw.finished
	if scene_path.contains("main_menu"):
		apply_menu_window()
	else:
		apply_game_window()
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(_fade_rect, "modulate:a", 0.0, 0.3)
	tw2.tween_property(_tip_label, "modulate:a", 0.0, 0.3)
	await tw2.finished
	_switching = false


## Kembali ke menu utama (mis. dari menu Jeda). Tree dipastikan tidak
## ter-pause; change_scene() mengembalikan jendela ke ukuran menu.
func go_to_main_menu() -> void:
	get_tree().paused = false
	change_scene("res://scenes/main_menu.tscn")


# ------------------------------------------------------------------- save --

## True kalau pemain sudah punya progres yang layak dilanjutkan.
## Pengaturan suara saja tidak dihitung sebagai progres.
func has_progress() -> bool:
	if coins > 0 or not owned_cards.is_empty():
		return true
	if fertilizer_used > 0 or fertility > 0:
		return true
	for item_id in purchase_counts:
		if int(purchase_counts[item_id]) > 0:
			return true
	for biome_id in biome_progress:
		var p: Dictionary = biome_progress[biome_id]
		if bool(p.get("saved", false)) or bool(p.get("quiz_done", false)):
			return true
	return false


## Mulai permainan baru: hapus semua progres, tapi pertahankan pengaturan suara.
func new_game() -> void:
	coins = 0
	equipped_card = ""
	owned_cards.clear()
	biome_progress.clear()
	current_biome = "hujan"
	last_run = {}
	purchase_counts = {"meranti": 0, "kompos": 0, "super": 0}
	fertilizer_used = 0
	fertility = 0
	pending_map_toast = ""
	ending_shown = false
	announced_map_stage = 0
	announced_completed.clear()
	bubble_tutorial_seen = false  # perangkat bisa dipakai bergantian
	howto_seen = false
	save_game()
	coins_changed.emit(coins)


## Save lama menyimpan toggle nyala/mati ("music"/"sfx" = true/false); kini
## volume 0-100: nyala = 100, mati = 0. Angka dari JSON (float) dirapikan ke
## kelipatan 10.
func _migrate_settings(loaded: Dictionary) -> void:
	for kind in ["music", "sfx"]:
		if loaded.has(kind) and not loaded.has(kind + "_volume"):
			settings[kind + "_volume"] = 100 if bool(loaded[kind]) else 0
			settings[kind + "_last"] = 100
		settings.erase(kind)
		var volume := clampi(snappedi(int(settings.get(kind + "_volume", 100)), 10), 0, 100)
		var last := clampi(snappedi(int(settings.get(kind + "_last", 100)), 10), 10, 100)
		settings[kind + "_volume"] = volume
		settings[kind + "_last"] = volume if volume > 0 else last


## Dipanggil gelembung bicara explore setelah tekan pertama saat tutorial tampil.
func mark_bubble_tutorial_seen() -> void:
	if bubble_tutorial_seen:
		return
	bubble_tutorial_seen = true
	save_game()


## Dipanggil explore saat popup Cara Main (tutorial pertama) ditampilkan.
func mark_howto_seen() -> void:
	if howto_seen:
		return
	howto_seen = true
	save_game()


func save_game() -> void:
	var data := {
		"coins": coins,
		"equipped_card": equipped_card,
		"owned_cards": owned_cards,
		"settings": settings,
		"biome_progress": biome_progress,
		"purchase_counts": purchase_counts,
		"fertilizer_used": fertilizer_used,
		"fertility": fertility,
		"announced_map_stage": announced_map_stage,
		"announced_completed": announced_completed,
		"bubble_tutorial_seen": bubble_tutorial_seen,
		"howto_seen": howto_seen,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	coins = int(data.get("coins", 0))
	equipped_card = String(data.get("equipped_card", ""))

	var loaded_cards: Dictionary = data.get("owned_cards", {})
	owned_cards.clear()
	for card_id in loaded_cards:
		owned_cards[card_id] = int(loaded_cards[card_id])

	var loaded_settings: Dictionary = data.get("settings", {})
	settings.merge(loaded_settings, true)
	_migrate_settings(loaded_settings)
	bubble_tutorial_seen = bool(data.get("bubble_tutorial_seen", false))
	howto_seen = bool(data.get("howto_seen", true))  # save lama = sudah pernah lihat

	var loaded_progress: Dictionary = data.get("biome_progress", {})
	biome_progress.clear()
	for biome_id in loaded_progress:
		var p: Dictionary = loaded_progress[biome_id]
		biome_progress[biome_id] = {
			"saved": bool(p.get("saved", false)),
			"quiz_done": bool(p.get("quiz_done", false)),
			"quiz_best": float(p.get("quiz_best", 0.0)),
		}

	## Hitungan pembelian menjadi sumber data batas toko dan pertumbuhan peta.
	if data.has("purchase_counts"):
		var loaded_counts: Dictionary = data.get("purchase_counts", {})
		for item_id in purchase_counts:
			purchase_counts[item_id] = clampi(
				int(loaded_counts.get(item_id, 0)),
				0,
				purchase_max(String(item_id))
			)
	else:
		## Save lama: jumlahkan bibit lama (meranti/akasia/bakau) jadi satu jenis.
		var loaded_planted: Variant = data.get("planted", {})
		var old_seeds := 0
		if typeof(loaded_planted) == TYPE_DICTIONARY:
			for tree_id in loaded_planted:
				old_seeds += maxi(int(loaded_planted[tree_id]), 0)
		purchase_counts["meranti"] = mini(old_seeds, purchase_max("meranti"))
		## Jenis pupuk lama tidak tercatat; bagi ke kompos lalu super.
		var old_fertilizer := maxi(int(data.get("fertilizer_used", 0)), 0)
		var kompos_count := mini(old_fertilizer, purchase_max("kompos"))
		var super_count := mini(old_fertilizer - kompos_count, purchase_max("super"))
		purchase_counts["kompos"] = kompos_count
		purchase_counts["super"] = super_count
	recompute_growth_totals()

	## Save lama belum mencatat kemajuan yang sudah diumumkan: anggap semua
	## kemajuan yang ada sudah diumumkan supaya suara tidak muncul tiba-tiba.
	announced_map_stage = int(data.get("announced_map_stage", get_map_stage()))
	announced_completed.clear()
	if data.has("announced_completed"):
		for biome_id in data.get("announced_completed", []):
			announced_completed.append(String(biome_id))
	else:
		for biome_id in BiomeData.BIOMES:
			if is_biome_completed(biome_id):
				announced_completed.append(String(biome_id))


# ---------------------------------------------------------------- progres --

func get_progress(biome_id: String) -> Dictionary:
	if not biome_progress.has(biome_id):
		biome_progress[biome_id] = {
			"saved": false,
			"quiz_done": false,
			"quiz_best": 0.0,
		}
	return biome_progress[biome_id]


func is_biome_saved(biome_id: String) -> bool:
	return bool(get_progress(biome_id)["saved"])


func is_biome_completed(biome_id: String) -> bool:
	var p := get_progress(biome_id)
	return bool(p["saved"]) and bool(p["quiz_done"])


## Bioma yang selalu terbuka sejak awal.
const STARTER_BIOMES: Array[String] = ["hujan", "sabana"]

## Kunci keras Hutan Mangrove. Selama true, mangrove TIDAK AKAN PERNAH
## terbuka, walaupun Hutan Hujan dan Hutan Sabana sudah selesai.
## Ubah ke false kalau konten mangrove sudah siap dirilis.
const MANGROVE_ALWAYS_LOCKED := true


func is_biome_unlocked(biome_id: String) -> bool:
	if biome_id in STARTER_BIOMES:
		return true
	if biome_id == "mangrove" and MANGROVE_ALWAYS_LOCKED:
		return false
	return is_biome_completed("hujan") and is_biome_completed("sabana")


func all_biomes_completed() -> bool:
	for biome_id in BiomeData.BIOMES:
		if not is_biome_completed(biome_id):
			return false
	return true


func mark_biome_saved(biome_id: String) -> void:
	get_progress(biome_id)["saved"] = true
	save_game()


## Catat hasil kuis. Skor terbaik selalu dicatat; kuis baru dihitung selesai
## kalau `passed` (minimal 1 bintang, aturan di quiz.gd). quiz_done hanya
## pernah dinyalakan, tidak pernah dimatikan, jadi progres lama tidak dicabut.
func mark_quiz_done(biome_id: String, score_percent: float, passed := true) -> void:
	var p := get_progress(biome_id)
	if passed:
		p["quiz_done"] = true
	p["quiz_best"] = maxf(float(p["quiz_best"]), score_percent)
	save_game()
	# Toast hanya kalau biome benar-benar pulih (mini-game menang + kuis lulus);
	# pemain yang gagal mini-game tetap boleh ikut kuis.
	if passed and is_biome_completed(biome_id) and not all_biomes_completed():
		pending_map_toast = "Satu hutan telah pulih. Hutan lain menunggu uluran tanganmu."


# ------------------------------------------------------------------- koin --

func add_coins(amount: int) -> void:
	coins += maxi(amount, 0)
	coins_changed.emit(coins)
	save_game()


func spend_coins(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	save_game()
	return true


# ----------------------------------------------------------------- tanam --

## Jumlah pembelian item tertentu (dibatasi 0..maks).
func purchase_count(item_id: String) -> int:
	return maxi(int(purchase_counts.get(item_id, 0)), 0)


func purchase_limit(item_id: String) -> Dictionary:
	return PURCHASE_LIMITS.get(item_id, {"min": 1, "max": 0})


func purchase_min(item_id: String) -> int:
	return maxi(int(purchase_limit(item_id).get("min", 1)), 1)


func purchase_max(item_id: String) -> int:
	return maxi(int(purchase_limit(item_id).get("max", 0)), 0)


## Apakah item masih boleh dibeli sebanyak `quantity`?
func can_purchase(item_id: String, quantity := 1) -> bool:
	if not PURCHASE_EFFECTS.has(item_id):
		return false
	var qty := maxi(quantity, 0)
	if qty < purchase_min(item_id):
		return false
	return purchase_count(item_id) + qty <= purchase_max(item_id)


## Jumlah bibit yang sudah dibeli (satu jenis untuk semua area peta).
func seed_count() -> int:
	return purchase_count(SEED_ID)


## Hitung ulang total pupuk + kesuburan dari jumlah pembelian.
func recompute_growth_totals() -> void:
	fertilizer_used = 0
	fertility = 0
	for item_id in purchase_counts:
		var count := purchase_count(String(item_id))
		if String(item_id) in FERTILIZER_IDS:
			fertilizer_used += count
		var effect: Dictionary = PURCHASE_EFFECTS.get(String(item_id), {})
		fertility += count * int(effect.get("fertility", 0))


## Catat pembelian item toko. Mengembalikan false kalau batas pembelian sudah
## tercapai, supaya koin tidak terlanjur terpakai.
func record_purchase(item_id: String) -> bool:
	if not PURCHASE_EFFECTS.has(item_id):
		push_warning("record_purchase: item tidak dikenal '%s'" % item_id)
		return false
	if not can_purchase(item_id, 1):
		return false
	purchase_counts[item_id] = purchase_count(item_id) + 1
	recompute_growth_totals()
	save_game()
	return true


## Peta baru menghijau kalau pemain sudah membeli bibit DAN pupuk.
func map_has_greened() -> bool:
	return seed_count() > 0 and fertilizer_used > 0


## Tahap kehijauan peta (0-3).
## Tahap 0 = gersang. Setelah bibit + pupuk dibeli, tahap langsung naik ke 1,
## lalu bertambah seiring kesuburan. Pohon mati tetap tampil sampai digantikan
## satu per satu oleh bibit yang dibeli (lihat map.gd).
## True kalau sejak peta terakhir dibuka tahap peta naik atau ada zona yang
## baru berstatus "Terselamatkan". Kemajuan langsung dicatat (dan disimpan),
## jadi peta hanya memutar suara Activation sekali untuk tiap kemajuan.
func take_map_news() -> bool:
	var news := false
	var stage := get_map_stage()
	if stage > announced_map_stage:
		announced_map_stage = stage
		news = true
	for biome_id in BiomeData.BIOMES:
		if is_biome_completed(biome_id) and not announced_completed.has(biome_id):
			announced_completed.append(String(biome_id))
			news = true
	if news:
		save_game()
	return news


func get_map_stage() -> int:
	if not map_has_greened():
		return 0
	var stage := 1
	for i in range(1, MAP_STAGE_THRESHOLDS.size()):
		if fertility >= MAP_STAGE_THRESHOLDS[i]:
			stage = i
	return stage


# ------------------------------------------------------------------ kartu --

func add_card(card_id: String) -> void:
	owned_cards[card_id] = int(owned_cards.get(card_id, 0)) + 1
	save_game()


func equip_card(card_id: String) -> void:
	equipped_card = card_id
	save_game()


func coin_multiplier() -> float:
	if equipped_card == "coin2x":
		return 2.0
	if equipped_card == "coin15":
		return 1.5
	return 1.0


func multiplier_note() -> String:
	if equipped_card == "coin2x":
		return "Bonus x2 dari kartu aktif!"
	if equipped_card == "coin15":
		return "Bonus x1,5 dari kartu aktif!"
	return ""


func random_card_id() -> String:
	## Kartu acak dengan bobot (semakin langka bobotnya kecil).
	var weighted := {
		"freeze5": 22,
		"freeze10": 14,
		"protect1": 20,
		"coin15": 20,
		"coin2x": 14,
		"invincible": 10,
	}
	var total := 0
	for card_id in weighted:
		total += int(weighted[card_id])
	var roll := randi_range(1, total)
	for card_id in weighted:
		roll -= int(weighted[card_id])
		if roll <= 0:
			return card_id
	return "freeze5"
