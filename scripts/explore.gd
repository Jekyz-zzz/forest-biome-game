extends Node2D
## Eksplorasi side-scroller per bioma.
## Berjalan kiri/kanan, 3 activation box berisi dialog edukasi,
## lalu gerbang di ujung kanan -> briefing -> mini-game.
##
## Semua latar, dekorasi, objek, dan gerbang adalah node di
## scenes/explore.tscn (di bawah "Placeholders") sehingga bisa
## digeser, diubah ukurannya, dan diganti gambarnya di editor Godot.
## Objek tiap bioma ada di Placeholders/Props/Hujan, Sabana, dan Mangrove;
## saat bermain hanya grup bioma aktif yang ditampilkan.
## Gerbang = Placeholders/Gate: gapura batu (ArtSprite) dengan cahaya (Glow)
## di belakangnya; titik node = tengah lubang di permukaan tanah.

const LEVEL_LENGTH := 3400.0
const GROUND_TOP := 324.0
const GATE_X := 3120.0

## Warna (modulate) gambar gapura per biome. Putih = warna asli gambar.
## Sabana sementara memakai gapura yang sama dengan warna lebih hangat dan
## kering; kalau nanti ada aset gapura Sabana sendiri, ganti jadi Color.WHITE.
const GATE_TINTS := {
	"hujan": Color.WHITE,
	"sabana": Color("#E8D9A8"),
	"mangrove": Color.WHITE,
}
## Denyut cahaya di lubang gapura: alpha naik-turun di antara dua nilai ini,
## tiap arah GATE_GLOW_PULSE_SEC detik.
const GATE_GLOW_ALPHA_MIN := 0.45
const GATE_GLOW_ALPHA_MAX := 1.0
const GATE_GLOW_PULSE_SEC := 1.6

## Jarak (px dunia) yang dipotong dari ujung kiri dan kanan level untuk batas
## kamera, per biome: [kiri, kanan]. Tanah Hutan Hujan punya sisi hitam di dalam
## gambarnya sendiri (ground_hujan_left.png 63 kolom pertama, ground_hujan_right.png
## 64 kolom terakhir; x skala node GroundArt/Hujan 0.110279 = ±7 px), jadi kamera
## berhenti sebelum sisi itu. Tembok kiri (LeftWall) ikut digeser sejauh batas
## kiri supaya Binar tidak terpotong tepi layar. Biome lain: [0, 0].
const CAMERA_EDGE_INSET := {
	"hujan": [7, 8],
}

## Posisi awal Binar (x dunia), untuk semua pemain. PlayerStart di
## explore.tscn tetap x 100; di sana Binar tertutup tombol sentuh kiri bawah
## (scripts/touch_controls.gd), jadi titik mulai digeser ke kanan lewat kode.
## Objek pertama (x 620) baru terpicu saat Binar di x ±528.
const PLAYER_START_X := 200.0

## Teks petunjuk atas layar versi sentuh (versi keyboard/mouse: data["hint"]).
const HINT_TOUCH := "Tahan tombol panah kanan untuk menjelajah. Dekati objek untuk mengenalnya."

## Tanda tanya di atas objek yang bisa diperiksa. Ganti file ini untuk memakai
## ikon lain; gambar otomatis dipusatkan dan diskalakan ke QUESTION_MARK_SIZE.
const QUESTION_MARK_PATH := "res://assets/ui/icons/question_mark.png"
const QUESTION_MARK_SIZE := 30.0

## Jarak ujung ekor gelembung bicara di atas sisi atas objek.
const BUBBLE_TIP_GAP := 4.0
## Jarak minimal sisi bawah gelembung di atas kepala Binar (saat berdiri).
const BUBBLE_HEAD_GAP := 6.0

## Kecepatan gulir tiap lapisan latar Sabana (01 paling belakang, 05 paling depan).
## Nilai = pecahan gerak kamera. Dibatasi <= 0.20 supaya dua salinan lapisan
## selalu cukup menutup layar tanpa sambungan terlihat.
const PARALLAX_FACTORS := {
	"01": 0.03,
	"02": 0.06,
	"03": 0.10,
	"04": 0.15,
	"05": 0.20,
}

## Kecepatan gulir lapisan latar Hutan Hujan (belakang -> depan).
const HUJAN_PARALLAX_FACTORS := {
	"BG_Decor": 0.03,
	"Middle_Decor": 0.08,
	"Foreground": 0.15,
}

## HUD atas: kapsul koin (kiri), banner nama biome (tengah, sementara), Jeda (kanan).
const HUD_TOP := 6.0
## Tinggi kapsul koin dan tombol Jeda. Kalau teks Jeda butuh lebih tinggi,
## kapsul koin mengikuti tinggi Jeda.
const HUD_HEIGHT := 32.0
## Kapsul koin: latar gelap lebih pekat + garis tepi krem tipis, supaya tetap
## jelas di latar gelap (Hutan Hujan) maupun terang (Sabana).
const HUD_CAPSULE_BG := Color(0.03, 0.06, 0.04, 0.72)
const HUD_CAPSULE_BORDER := Color(0.949, 0.918, 0.847, 0.55)
## Banner nama biome: tampil saat masuk, lalu memudar.
const NAME_BANNER_HOLD := 2.5
const NAME_BANNER_FADE := 0.6
## Warna papan kayu, sama dengan tombol papan kayu (assets/ui_theme.tres).
const WOOD_BG := Color(0.8627, 0.7216, 0.4667, 1)
const WOOD_BORDER := Color(0.4314, 0.2706, 0.1255, 1)
const WOOD_TEXT := Color(0.2902, 0.1647, 0.0627, 1)

var biome_id := "hujan"
var data: Dictionary

var _player: BinarPlayer
var _hud: CanvasLayer
## Gelembung bicara info objek (scripts/speech_bubble.gd).
var _bubble: SpeechBubble
var _dialog_voice := &""
var _dialog_open := false
var _active_object := -1
## Objek yang ditunjuk gelembung (tetap diisi selama gelembung memudar).
var _bubble_object := -1
## Per objek (urutan sama dengan data["objects"]): titik atas objek di dunia
## untuk ujung ekor gelembung, dan gambar objek (null = placeholder).
var _object_tips: Array[Vector2] = []
var _object_textures: Array[Texture2D] = []
var _objects_inside: Array[int] = []
var _gate_popup: Control
var _briefing: Control
var _slot_label: Label
var _slot_card_art: TextureRect
var _hint_label: Label
var _coin_label: Label
var _name_banner: PanelContainer
var _hint_hidden := false
var _pause_menu: Control
## Popup Pengaturan yang dibuka dari menu Jeda (null bila tertutup).
var _settings_popup: SettingsPopup
var _paused := false
var _confirm_popup: Control
## Ikon Ulangi di HUD (kiri tombol Jeda).
var _retry_button: TextureButton
## true setelah pemain memilih keluar: jeda tidak bisa dibuka/tutup lagi
## selama fade pindah scene.
var _leaving := false
var _gate_armed := true
var _question_bubbles: Array[Node2D] = []
## Tombol sentuh (jalan, lompat, lanjut gelembung), hanya tampil di mode sentuh.
var _touch: TouchControls


func _ready() -> void:
	biome_id = GameState.current_biome
	if not GameState.is_biome_unlocked(biome_id):
		# Pengaman: jangan biarkan scene mangrove terbuka lewat jalan mana pun.
		GameState.pending_map_toast = "Hutan Mangrove masih terkunci."
		GameState.current_biome = "hujan"
		get_tree().call_deferred("change_scene_to_file", "res://scenes/map.tscn")
		return
	data = BiomeData.get_biome(biome_id)
	_build_world()
	_build_objects()
	_build_gate()
	_build_hud()
	AudioManager.play_voice(&"petunjuk_awal")
	_show_howto_once()


## Pertama kali masuk explore setelah New Game: popup Cara Main, game jeda
## sampai ditutup (sebelum tutorial gelembung, yang baru muncul di objek).
func _show_howto_once() -> void:
	if GameState.howto_seen:
		return
	GameState.mark_howto_seen()
	_hold_game(true)
	var popup := SettingsPopup.open_howto(_hud)
	popup.closed.connect(func() -> void:
		if not _leaving and is_inside_tree():
			_hold_game(false))


func _process(_delta: float) -> void:
	_update_parallax()
	_update_bubble_position()
	_update_touch_controls()


## Menggeser lapisan latar lebih lambat dari kamera sehingga tampak berlapis.
## Berlaku untuk Sabana (5 lapis) dan Hutan Hujan (3 lapis). Tiap lapisan punya
## dua salinan (A normal, B dicerminkan) agar sambungan tetap mulus.
func _update_parallax() -> void:
	var root: Node2D = null
	var factors: Dictionary = {}
	match biome_id:
		"sabana":
			root = get_node_or_null("Backdrop/Sabana") as Node2D
			factors = PARALLAX_FACTORS
		"hujan":
			root = get_node_or_null("Backdrop/Hujan") as Node2D
			factors = HUJAN_PARALLAX_FACTORS
		_:
			return
	if root == null:
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var view_w := get_viewport_rect().size.x
	var scroll := maxf(0.0, cam.get_screen_center_position().x - view_w * 0.5)
	for layer in root.get_children():
		if layer is not Node2D:
			continue
		var key := str(layer.name)
		# Sabana memakai nama "01".."05", Hujan memakai nama lapisan penuh.
		var factor: float = float(factors.get(key, factors.get(key.substr(0, 2), 0.0)))
		(layer as Node2D).position.x = -scroll * factor


# ------------------------------------------------------------------ dunia --

func _ph(path: String) -> Node:
	return get_node_or_null("Placeholders/" + path)


func _build_world() -> void:
	_apply_biome_colors()

	# Pemain + kamera.
	_player = preload("res://scenes/player.tscn").instantiate()
	var start := get_node_or_null("PlayerStart") as Node2D
	_player.position = start.position if start != null else Vector2(100, GROUND_TOP - 40)
	_player.position.x = maxf(_player.position.x, PLAYER_START_X)
	add_child(_player)

	var inset: Array = CAMERA_EDGE_INSET.get(biome_id, [0, 0])
	var cam := Camera2D.new()
	cam.limit_left = int(inset[0])
	cam.limit_right = int(LEVEL_LENGTH) - int(inset[1])
	cam.limit_top = 0
	cam.limit_bottom = 360
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	_player.add_child(cam)
	cam.make_current()
	var wall := get_node_or_null("LeftWall") as Node2D
	if wall != null:
		wall.position.x += float(inset[0])

	# Hujan untuk hutan hujan (mengikuti layar).
	if biome_id == "hujan":
		var rain_layer := CanvasLayer.new()
		rain_layer.layer = 5
		var rain := RainEffect.new()
		rain_layer.add_child(rain)
		add_child(rain_layer)


func _apply_biome_colors() -> void:
	var sky := _ph("Sky") as ColorRect
	if sky != null:
		sky.color = data["sky"]

	var horizon := _ph("Horizon") as ColorRect
	if horizon != null:
		horizon.color = Color(data["far"]).darkened(0.18)

	var hills := _ph("Hills") as Node2D
	if hills != null:
		for hill in hills.get_children():
			if hill is ColorRect:
				hill.color = data["far"]

	var soil := _ph("Soil") as ColorRect
	if soil != null:
		soil.color = data["ground"]

	var top := _ph("GroundTop") as ColorRect
	if top != null:
		top.color = data["ground_top"]

	var water := _ph("Water") as CanvasItem
	if water != null:
		water.visible = biome_id == "mangrove"

	var mist := _ph("Mist") as CanvasItem
	if mist != null:
		mist.visible = biome_id == "hujan"

	_apply_decor()
	_show_props()
	_apply_backdrop()
	_apply_ground_art()


## Tanah bertekstur per bioma (node Placeholders/GroundArt/<Bioma>), diulang
## sepanjang level dan ikut bergulir sehingga gerak pemain terasa.
## Kalau ada, garis rumput polos (GroundTop) disembunyikan; Soil tetap jadi dasar.
func _apply_ground_art() -> void:
	var ground_art := _ph("GroundArt")
	if ground_art == null:
		return
	var active := biome_id.capitalize()
	var has_art := false
	for child in ground_art.get_children():
		if child is CanvasItem:
			var on: bool = child.name == active
			(child as CanvasItem).visible = on
			has_art = has_art or on
	if has_art:
		var top := _ph("GroundTop") as CanvasItem
		if top != null:
			top.visible = false


## Warna tanah [GroundTop, Soil] untuk bioma yang memakai gambar latar.
const BACKDROP_GROUND := {
	# Soil hujan = warna tanah ground_hujan_*.png, supaya sambungan potongan
	# tidak memperlihatkan warna lain di belakangnya.
	"hujan": [Color("3f6b26"), Color("705c2d")],
	"sabana": [Color("c49a48"), Color("8e6a34")],  # cokelat keemasan
}


## Latar diam (node Backdrop, CanvasLayer di belakang dunia) per bioma.
## Kalau bioma punya gambar latar, langit & bukit placeholder disembunyikan.
func _apply_backdrop() -> void:
	var backdrop := get_node_or_null("Backdrop")
	if backdrop == null:
		return
	var active := biome_id.capitalize()
	var has_art := false
	for child in backdrop.get_children():
		if child is CanvasItem:
			var on: bool = child.name == active
			(child as CanvasItem).visible = on
			has_art = has_art or on
	if not has_art:
		return
	# Latar diam sudah memuat langit, pohon, dan kabut: sembunyikan placeholder
	# latar (termasuk pohon/rumput blok di Decor). Objek dialog (Props) tetap.
	for path in ["Sky", "Hills", "Horizon", "Decor", "Mist"]:
		var node := _ph(path) as CanvasItem
		if node != null:
			node.visible = false
	# Tanah tetap tampil dan ikut bergulir (penanda gerak pemain), warnanya
	# disesuaikan dengan gambar latar.
	var colors: Array = BACKDROP_GROUND.get(biome_id, [])
	if colors.size() == 2:
		var top := _ph("GroundTop") as ColorRect
		if top != null:
			top.color = colors[0]
		var soil := _ph("Soil") as ColorRect
		if soil != null:
			soil.color = colors[1]


func _show_props() -> void:
	var props := _ph("Props") as Node2D
	if props == null:
		return
	var active := biome_id.capitalize()
	for group in props.get_children():
		group.visible = group.name == active


func _apply_decor() -> void:
	var decor := _ph("Decor") as Node2D
	if decor == null:
		return

	var i := 0
	for slot in decor.get_children():
		if not (slot is Node2D):
			continue
		var trunk := slot.get_node_or_null("Trunk") as ColorRect
		var canopy := slot.get_node_or_null("Canopy") as ColorRect
		var grass := slot.get_node_or_null("Grass") as ColorRect

		match biome_id:
			"sabana":
				if trunk != null:
					trunk.visible = false
				if canopy != null:
					canopy.visible = false
				if grass != null:
					grass.visible = true
					grass.color = Color("b8a94e") if i % 2 == 0 else Color("9aa84e")
			"mangrove":
				if trunk != null:
					trunk.visible = true
					trunk.color = Color("5d4027")
				if canopy != null:
					canopy.visible = true
					canopy.color = Color("4f7a42")
				if grass != null:
					grass.visible = false
			_:
				if trunk != null:
					trunk.visible = true
					trunk.color = Color("3d2a17")
				if canopy != null:
					canopy.visible = true
					canopy.color = Color("1f4a37") if i % 2 == 0 else Color("25593f")
				if grass != null:
					grass.visible = false
		i += 1


# ---------------------------------------------------------------- objek 3x --

## Muat ikon tanda tanya kalau file-nya ada; kalau tidak, kembalikan null
## supaya pemanggil memakai gambar cadangan (lingkaran + "?").
func _question_mark_texture() -> Texture2D:
	if not ResourceLoader.exists(QUESTION_MARK_PATH):
		return null
	return load(QUESTION_MARK_PATH) as Texture2D


func _build_objects() -> void:
	var props := _ph("Props") as Node2D
	if props == null:
		return
	var group := props.get_node_or_null(biome_id.capitalize()) as Node2D
	if group == null:
		return

	var badge_tex := _question_mark_texture()
	var index := 0
	for obj in group.get_children():
		if not (obj is Node2D):
			continue
		var pos: Vector2 = obj.position
		_object_tips.append(_object_top(obj as Node2D) - Vector2(0, BUBBLE_TIP_GAP))
		_object_textures.append(_object_texture(obj as Node2D))

		# Tanda tanya kecil di atas objek.
		var bubble := Node2D.new()
		bubble.position = Vector2(pos.x, pos.y - 175)
		if badge_tex != null:
			var icon := Sprite2D.new()
			icon.texture = badge_tex
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var longest := maxf(maxf(badge_tex.get_width(), badge_tex.get_height()), 1.0)
			var s := QUESTION_MARK_SIZE / longest
			icon.scale = Vector2(s, s)
			bubble.add_child(icon)
		else:
			bubble.add_child(UI.circle(11, Color("f4c542")))
			var q := UI.label("?", 15, Color("5a4210"), HORIZONTAL_ALIGNMENT_CENTER)
			q.position = Vector2(-6, -9)
			bubble.add_child(q)
		add_child(bubble)
		_question_bubbles.append(bubble)

		var tw := create_tween().set_loops()
		tw.set_trans(Tween.TRANS_SINE)
		tw.tween_property(bubble, "position:y", bubble.position.y - 8.0, 1.2)
		tw.tween_property(bubble, "position:y", bubble.position.y, 1.2)

		# Activation box.
		var area := Area2D.new()
		area.position = Vector2(pos.x, pos.y - 90)
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(130, 200)
		cs.shape = rs
		area.add_child(cs)
		area.body_entered.connect(_on_object_entered.bind(index))
		area.body_exited.connect(_on_object_exited.bind(index))
		add_child(area)
		index += 1


## Titik tengah-atas objek (koordinat dunia): sisi atas ArtSprite, atau sisi
## atas potongan ColorRect yang tampil bila objek belum punya gambar.
func _object_top(obj: Node2D) -> Vector2:
	var art := obj.get_node_or_null("ArtSprite") as Sprite2D
	if art != null and art.texture != null:
		var r := art.get_global_transform() * art.get_rect()
		return Vector2(r.get_center().x, r.position.y)
	var top := INF
	for c in obj.get_children():
		if c is Control and (c as Control).visible:
			top = minf(top, (c as Control).get_global_rect().position.y)
	if top == INF:
		top = obj.global_position.y - 60.0
	return Vector2(obj.global_position.x, top)


## Gambar objek untuk gelembung bicara: tekstur ArtSprite, null bila belum ada.
func _object_texture(obj: Node2D) -> Texture2D:
	var art := obj.get_node_or_null("ArtSprite") as Sprite2D
	return art.texture if art != null else null


# ----------------------------------------------------------------- gerbang --

func _build_gate() -> void:
	var gate := _ph("Gate") as Node2D
	var gate_pos := Vector2(GATE_X, GROUND_TOP)
	if gate != null:
		gate_pos = gate.position

	# Warna gapura per biome (hanya gambar batu, bukan cahayanya).
	var art: CanvasItem = null
	var glow: CanvasItem = null
	if gate != null:
		art = gate.get_node_or_null("ArtSprite") as CanvasItem
		glow = gate.get_node_or_null("Glow") as CanvasItem
	if art != null:
		art.modulate = GATE_TINTS.get(biome_id, Color.WHITE)

	# Cahaya hangat di dalam lubang gapura, berdenyut pelan.
	if glow != null:
		glow.modulate.a = GATE_GLOW_ALPHA_MAX
		var tw := create_tween().set_loops()
		tw.set_trans(Tween.TRANS_SINE)
		tw.tween_property(glow, "modulate:a", GATE_GLOW_ALPHA_MIN, GATE_GLOW_PULSE_SEC)
		tw.tween_property(glow, "modulate:a", GATE_GLOW_ALPHA_MAX, GATE_GLOW_PULSE_SEC)

	var area := Area2D.new()
	area.position = Vector2(gate_pos.x - 20, gate_pos.y - 90)
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(70, 200)
	cs.shape = rs
	area.add_child(cs)
	area.body_entered.connect(_on_gate_entered)
	area.body_exited.connect(_on_gate_exited)
	add_child(area)


# -------------------------------------------------------------------- HUD --

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 10
	add_child(_hud)

	# Tombol Jeda di kanan atas (tepi kanan x=630). Dibuat dulu supaya tinggi
	# kapsul koin bisa mengikuti tingginya.
	var pause_btn := UI.button("Jeda", 14, Vector2(70, HUD_HEIGHT))
	pause_btn.pressed.connect(_set_paused.bind(true))
	_hud.add_child(pause_btn)
	_slim_wood_button(pause_btn)
	pause_btn.reset_size()
	var hud_h := maxf(HUD_HEIGHT, pause_btn.size.y)
	pause_btn.size.y = hud_h
	pause_btn.position = Vector2(630.0 - pause_btn.size.x, HUD_TOP)
	pause_btn.pivot_offset = pause_btn.size / 2.0
	# Ikon Ulangi di kiri Jeda, setinggi dan sejajar (scripts/retry_button.gd).
	_retry_button = RetryButton.add_beside(_hud, pause_btn, _confirm_retry)

	_hud.add_child(_build_coin_capsule(hud_h))
	_build_name_banner(hud_h)

	# Petunjuk di bawah baris HUD, jadi tidak bertabrakan dengan banner nama.
	_hint_label = UI.label(String(data["hint"]), 14, Color("eef2e6"), HORIZONTAL_ALIGNMENT_CENTER, 520)
	_hint_label.position = Vector2(60, HUD_TOP + hud_h + 6.0)
	_hint_label.size = Vector2(520, 30)
	_hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_hint_label.add_theme_constant_override("outline_size", 5)
	_hud.add_child(_hint_label)
	_refresh_hint_text()
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(_hint_label, "modulate:a", 0.0, 1.0)

	# Tombol sentuh di bawah gelembung dan menu Jeda (dibuat sebelum keduanya).
	_touch = TouchControls.new()
	_touch.interact_pressed.connect(_on_touch_interact)
	_hud.add_child(_touch)

	_build_dialog()


## Tombol papan kayu versi pipih untuk baris HUD: padding atas-bawah theme
## dikurangi (khusus tombol ini) supaya setinggi kapsul koin.
func _slim_wood_button(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := b.get_theme_stylebox(state)
		if sb == null:
			continue
		var slim := sb.duplicate() as StyleBox
		slim.content_margin_top = 2.0
		slim.content_margin_bottom = 2.0
		b.add_theme_stylebox_override(state, slim)


## Kapsul koin kiri atas: latar gelap semi-transparan, ikon koin + angka
## (gaya sama dengan koin di peta). Angka ikut berubah saat koin berubah.
func _build_coin_capsule(height: float) -> PanelContainer:
	var capsule := PanelContainer.new()
	capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = HUD_CAPSULE_BG
	sb.border_color = HUD_CAPSULE_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(height / 2.0))
	sb.content_margin_left = 6.0
	sb.content_margin_right = 12.0
	capsule.add_theme_stylebox_override("panel", sb)
	capsule.position = Vector2(8, HUD_TOP)
	capsule.custom_minimum_size = Vector2(0, height)

	var row := UI.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capsule.add_child(row)
	var icon := CoinIcon.new()
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)

	_coin_label = UI.label("%d" % GameState.coins, 16, Color.WHITE)
	_coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coin_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_coin_label.add_theme_color_override("font_outline_color", Color(0.1176, 0.2392, 0.1608, 1))
	_coin_label.add_theme_constant_override("outline_size", 5)
	row.add_child(_coin_label)
	GameState.coins_changed.connect(_on_coins_changed)
	return capsule


func _on_coins_changed(total: int) -> void:
	if _coin_label != null:
		_coin_label.text = "%d" % total


## Banner kayu kecil berisi nama biome di tengah atas: turun dan muncul saat
## masuk biome, tampil NAME_BANNER_HOLD detik, lalu memudar dan disembunyikan.
func _build_name_banner(height: float) -> void:
	_name_banner = PanelContainer.new()
	_name_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = WOOD_BG
	sb.border_color = WOOD_BORDER
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	_name_banner.add_theme_stylebox_override("panel", sb)

	var name_l := UI.label(String(data["name"]), 14, WOOD_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	name_l.theme_type_variation = &"TitleLabel"  # font judul (Hey Comic)
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_banner.add_child(name_l)
	_name_banner.custom_minimum_size = Vector2(0, height)
	_hud.add_child(_name_banner)
	_name_banner.reset_size()
	_name_banner.position = Vector2((640.0 - _name_banner.size.x) / 2.0, HUD_TOP - 10.0)
	_name_banner.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(_name_banner, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(_name_banner, "position:y", HUD_TOP, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(NAME_BANNER_HOLD)
	tw.tween_property(_name_banner, "modulate:a", 0.0, NAME_BANNER_FADE)
	tw.tween_callback(_name_banner.hide)


## Gelembung bicara info objek (scripts/speech_bubble.gd). Muncul dan hilang
## mengikuti area objek; posisinya diperbarui tiap frame di _process.
func _build_dialog() -> void:
	_bubble = SpeechBubble.new()
	_hud.add_child(_bubble)
	# Sisi atas gelembung tidak boleh menimpa baris HUD (koin, banner, Jeda).
	var hud_bottom := HUD_TOP + HUD_HEIGHT
	for c in _hud.get_children():
		if c is Control and c != _bubble and c != _hint_label and c != _touch:
			hud_bottom = maxf(hud_bottom, (c as Control).get_global_rect().end.y)
	_bubble.min_top = hud_bottom + 6.0
	_bubble.replay_requested.connect(_replay_dialog_voice)


## Petunjuk atas layar mengikuti cara input terakhir (sentuh / keyboard).
func _refresh_hint_text() -> void:
	if _hint_label == null:
		return
	var t := HINT_TOUCH if SpeechBubble.touch_mode else String(data["hint"])
	if _hint_label.text != t:
		_hint_label.text = t


## Tombol sentuh tampil hanya saat Binar bisa dikendalikan (tidak ada menu Jeda,
## konfirmasi, popup gerbang, atau briefing). Tombol yang menimpa Binar dibuat
## transparan; tombol Lanjut mengikuti petunjuk gelembung.
func _update_touch_controls() -> void:
	_refresh_hint_text()
	if _touch == null or _player == null:
		return
	_touch.set_enabled(
		not _paused and not _leaving
		and _player.control_mode == BinarPlayer.ControlMode.PLAYER
	)
	var action := SpeechBubble.NextAction.NONE
	if _dialog_open and _bubble != null:
		action = _bubble.next_action()
	_touch.set_next_action(action)
	_touch.set_avoid_rect(player_screen_rect())


## Kotak badan Binar di layar (dipakai tombol sentuh dan alat tes).
func player_screen_rect() -> Rect2:
	var body := _player.body_size()
	var r := Rect2(
		_player.global_position + Vector2(-body.x * 0.5, BinarPlayer.FOOT_Y - body.y), body)
	var xf := get_viewport().get_canvas_transform()
	return Rect2(xf * r.position, xf.basis_xform(r.size))


func _on_touch_interact() -> void:
	if _dialog_open and not _paused and _bubble != null:
		_bubble.advance()


func _replay_dialog_voice() -> void:
	if _dialog_open and _dialog_voice != &"":
		AudioManager.play_voice(_dialog_voice)
		_bubble.restart_voice()


func _open_dialog(index: int) -> void:
	if _paused or _bubble == null:
		return
	if index < 0 or index >= data["objects"].size():
		return
	if index == _active_object and _dialog_open:
		return
	var obj: Dictionary = data["objects"][index]
	# Voice over otomatis hanya saat popup objek ini muncul pertama kali di
	# sesi ini; setelahnya lewat ikon suara.
	var voice_started := false
	if index != _active_object:
		AudioManager.stop_voice()
		_dialog_voice = StringName(obj.get("voice", ""))
		if AudioManager.has_voice(_dialog_voice):
			AudioManager.play_voice_once(_dialog_voice)
			voice_started = AudioManager.is_voice_playing()
	_active_object = index
	_bubble_object = index
	_dialog_open = true
	_refresh_bubbles()
	_hide_hint()
	var tex: Texture2D = _object_textures[index] if index < _object_textures.size() else null
	_bubble.open(String(obj["name"]), String(obj["text"]), tex, _dialog_voice, voice_started)
	_update_bubble_position()


func _close_dialog() -> void:
	_active_object = -1
	AudioManager.stop_voice()
	_dialog_open = false
	_refresh_bubbles()
	if _bubble != null:
		_bubble.close()


## Ujung ekor gelembung = titik atas objek, diubah ke koordinat layar
## (mengikuti kamera).
func _update_bubble_position() -> void:
	if _bubble == null or not _bubble.visible:
		return
	if _bubble_object < 0 or _bubble_object >= _object_tips.size():
		return
	# Gelembung tidak boleh menutupi kepala Binar (objek pendek seperti
	# Rafflesia lebih rendah dari Binar 1.5x). Dipakai tinggi kepala saat
	# berdiri, jadi gelembung tidak ikut naik-turun saat Binar melompat.
	var xf := get_viewport().get_canvas_transform()
	var head_y := GROUND_TOP - _player.body_size().y - BUBBLE_HEAD_GAP
	var max_bottom := (xf * Vector2(0.0, head_y)).y
	_bubble.point_at(xf * _object_tips[_bubble_object], max_bottom)


func _refresh_bubbles() -> void:
	for i in _question_bubbles.size():
		_question_bubbles[i].visible = i != _active_object


func _hide_hint() -> void:
	if _hint_hidden:
		return
	_hint_hidden = true
	var tw := create_tween()
	tw.tween_property(_hint_label, "modulate:a", 0.0, 0.6)


func _on_object_entered(body: Node2D, index: int) -> void:
	if body != _player:
		return
	_objects_inside.erase(index)
	_objects_inside.append(index)
	_open_dialog(index)


func _on_object_exited(body: Node2D, index: int) -> void:
	if body != _player:
		return
	_objects_inside.erase(index)
	if _active_object != index:
		return
	if not _objects_inside.is_empty():
		_open_dialog(_objects_inside.back())
	else:
		_close_dialog()


func _on_gate_entered(body: Node2D) -> void:
	if body != _player or not _gate_armed or _paused:
		return
	_gate_armed = false
	_open_gate_popup()


func _on_gate_exited(body: Node2D) -> void:
	if body == _player:
		_gate_armed = true


# ----------------------------------------------------------- popup gerbang --

func _open_gate_popup() -> void:
	if _gate_popup != null and is_instance_valid(_gate_popup):
		return
	_player.control_mode = BinarPlayer.ControlMode.LOCKED

	var dim := UI.dim()
	_hud.add_child(dim)
	var box := UI.panel_box(Vector2(430, 0))
	UI.center_control(box)
	_hud.add_child(box)
	_gate_popup = box
	AudioManager.play_voice(StringName(biome_id + "_gerbang"))

	var v := UI.vbox(14)
	box.add_child(v)
	v.add_child(UI.label(String(data["gate_text"]), 16, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 390))

	var ready_btn := UI.button("Siap, ayo!", 16)
	ready_btn.pressed.connect(_on_ready_pressed.bind(dim, box))
	v.add_child(ready_btn)

	var again := UI.button("Jelajahi lagi", 16)
	again.pressed.connect(_close_gate_popup.bind(dim, box))
	v.add_child(again)


func _on_ready_pressed(dim: CanvasItem, box: CanvasItem) -> void:
	dim.queue_free()
	box.queue_free()
	_gate_popup = null
	_open_briefing()


func _close_gate_popup(dim: CanvasItem, box: CanvasItem) -> void:
	AudioManager.stop_voice()
	dim.queue_free()
	box.queue_free()
	_gate_popup = null
	if not _dialog_open and not _paused:
		_player.control_mode = BinarPlayer.ControlMode.PLAYER


# --------------------------------------------------------------- briefing --

## Tombol briefing (Ganti Kartu, Mulai, Kembali): font dan ukuran minimum sama.
const BRIEFING_BUTTON_FONT := 14
const BRIEFING_BUTTON_SIZE := Vector2(150, 34)


func _open_briefing() -> void:
	var dim := UI.dim(Color(0, 0, 0, 0.78))
	_hud.add_child(dim)
	var box := UI.panel_box(Vector2(470, 0))
	UI.center_control(box)
	_hud.add_child(box)
	_briefing = box
	AudioManager.play_voice(StringName(biome_id + "_briefing"))

	var v := UI.vbox(8)
	box.add_child(v)
	v.add_child(UI.label("Briefing", 13, Color("bdf2a0"), HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(String(data["briefing"]), 18, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 420))

	_slot_label = UI.label(_slot_text(), 14, Color("ffe9a8"), HORIZONTAL_ALIGNMENT_CENTER, 420)
	v.add_child(_slot_label)

	_slot_card_art = TextureRect.new()
	_slot_card_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_slot_card_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_slot_card_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Tinggi dibatasi supaya seluruh briefing muat di layar 640x360 tanpa
	# terpotong (judul di atas dan tombol Kembali di bawah tetap terlihat).
	_slot_card_art.custom_minimum_size = Vector2(80, 106)
	_slot_card_art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_slot_card_art)
	_refresh_slot_card_art()

	# Ketiga tombol briefing setara: font dan tinggi sama (BRIEFING_BUTTON_*),
	# lebar mengisi panel; gaya papan kayu + Hey Comic + hover/tekan dari theme.
	var card_btn := UI.button("Ganti Kartu", BRIEFING_BUTTON_FONT, BRIEFING_BUTTON_SIZE)
	card_btn.pressed.connect(_open_card_picker)
	v.add_child(card_btn)

	var start := UI.button("Mulai", BRIEFING_BUTTON_FONT, BRIEFING_BUTTON_SIZE)
	start.pressed.connect(_start_minigame)
	v.add_child(start)

	var back := UI.button("Kembali", BRIEFING_BUTTON_FONT, BRIEFING_BUTTON_SIZE)
	back.pressed.connect(_close_briefing.bind(dim, box))
	v.add_child(back)


func _slot_text() -> String:
	if GameState.equipped_card == "":
		return "Slot Power Up: 1/1 - kosong"
	var card: Dictionary = GameState.CARDS.get(GameState.equipped_card, {})
	return "Slot Power Up: 1/1 - %s" % String(card.get("name", GameState.equipped_card))


func _refresh_slot() -> void:
	if _slot_label != null and is_instance_valid(_slot_label):
		_slot_label.text = _slot_text()
	_refresh_slot_card_art()


func _refresh_slot_card_art() -> void:
	if _slot_card_art == null or not is_instance_valid(_slot_card_art):
		return
	var tex := _card_texture(GameState.equipped_card)
	_slot_card_art.texture = tex
	_slot_card_art.visible = tex != null


func _start_minigame() -> void:
	GameState.change_scene(String(data["minigame_scene"]))


func _close_briefing(dim: CanvasItem, box: CanvasItem) -> void:
	AudioManager.stop_voice()
	dim.queue_free()
	box.queue_free()
	_briefing = null
	if not _paused:
		_player.control_mode = BinarPlayer.ControlMode.PLAYER


# ------------------------------------------------------------ kartu power up --

## Tinggi maksimum daftar kartu di popup (sisanya di-scroll).
const CARD_LIST_MAX_H := 184.0

## Scroll daftar kartu yang sedang terbuka (dipakai script screenshot).
var _card_scroll: ScrollContainer


func _open_card_picker() -> void:
	var dim := UI.dim(Color(0, 0, 0, 0.7))
	_hud.add_child(dim)
	var box := UI.panel_box(Vector2(470, 0))
	UI.center_control(box)
	_hud.add_child(box)

	var v := UI.vbox(8)
	box.add_child(v)
	v.add_child(UI.label("Pilih satu kartu untuk dipakai", 16, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 420))

	if GameState.owned_cards.is_empty():
		v.add_child(UI.label(
			"Kamu belum punya kartu. Kunjungi Toko untuk mendapatkannya!",
			14, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 400
		))
	else:
		# Daftar kartu bisa di-scroll supaya popup tetap muat di layar 360 px.
		# Dibingkai agar batas area daftar jelas dan tidak terlihat
		# "tertutup" tombol di bawahnya.
		var frame := PanelContainer.new()
		var frame_sb := UI.flat(Color(1, 1, 1, 0.05), 8)
		frame_sb.set_content_margin_all(6)
		frame.add_theme_stylebox_override("panel", frame_sb)
		v.add_child(frame)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		frame.add_child(scroll)
		_card_scroll = scroll
		var list := UI.vbox(6)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		for card_id in GameState.owned_cards:
			list.add_child(_make_card_row(String(card_id), dim, box))
		scroll.custom_minimum_size.y = minf(list.get_combined_minimum_size().y, CARD_LIST_MAX_H)

	# Jarak ekstra antara daftar dan tombol.
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)

	# Tombol bawah berdampingan agar hemat tempat.
	var buttons := UI.hbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(buttons)
	if not GameState.owned_cards.is_empty() and GameState.equipped_card != "":
		var unequip := UI.button("Lepas kartu", 13, Vector2(140, 30))
		unequip.set_meta(&"sfx", &"")  # bunyi card_unequip di _on_unequip
		unequip.pressed.connect(_on_unequip.bind(dim, box))
		buttons.add_child(unequip)

	var close := UI.button("Tutup", 14, Vector2(100, 32))
	close.pressed.connect(_close_popup.bind(dim, box))
	buttons.add_child(close)


func _card_texture(card_id: String) -> Texture2D:
	var card: Dictionary = GameState.CARDS.get(card_id, {})
	var path := String(card.get("image", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _make_card_row(card_id: String, picker_dim: CanvasItem, picker_box: CanvasItem) -> Control:
	var card: Dictionary = GameState.CARDS.get(card_id, {})
	var row := UI.hbox(8)

	var tex := _card_texture(card_id)
	if tex != null:
		var thumb := TextureRect.new()
		thumb.texture = tex
		thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.custom_minimum_size = Vector2(36, 48)
		thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(thumb)
	else:
		var chip := ColorRect.new()
		chip.color = card.get("color", Color.WHITE)
		chip.custom_minimum_size = Vector2(18, 18)
		row.add_child(chip)

	var name_l := UI.label(String(card.get("name", card_id)), 13)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_l)
	row.add_child(UI.label("x%d" % int(GameState.owned_cards.get(card_id, 0)), 13, UI.GOLD))

	var equipped := GameState.equipped_card == card_id
	var btn := UI.button("Terpasang" if equipped else "Pasang", 12, Vector2(90, 28))
	btn.disabled = equipped
	btn.set_meta(&"sfx", &"")  # bunyi diputar di _on_card_equip
	btn.pressed.connect(_on_card_equip.bind(card_id, picker_dim, picker_box))
	row.add_child(btn)
	return row


func _on_card_equip(card_id: String, picker_dim: CanvasItem, picker_box: CanvasItem) -> void:
	if GameState.equipped_card != "" and GameState.equipped_card != card_id:
		AudioManager.play_sfx(&"ui_click")  # baru membuka konfirmasi ganti
		_confirm_replace_card(card_id, picker_dim, picker_box)
		return
	GameState.equip_card(card_id)
	AudioManager.play_sfx(&"card_equip")
	_refresh_slot()
	_close_popup(picker_dim, picker_box)


func _on_unequip(picker_dim: CanvasItem, picker_box: CanvasItem) -> void:
	GameState.equip_card("")
	AudioManager.play_sfx(&"card_unequip")
	_refresh_slot()
	_close_popup(picker_dim, picker_box)


func _confirm_replace_card(card_id: String, picker_dim: CanvasItem, picker_box: CanvasItem) -> void:
	var dim := UI.dim(Color(0, 0, 0, 0.8))
	_hud.add_child(dim)
	var box := UI.panel_box(Vector2(370, 0))
	UI.center_control(box)
	_hud.add_child(box)

	var v := UI.vbox(12)
	box.add_child(v)
	v.add_child(UI.label(
		"Slot sudah terisi. Ganti kartu yang terpasang?",
		15, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 330
	))
	var yes := UI.button("Ganti", 14)
	yes.set_meta(&"sfx", &"")  # bunyi card_equip di _do_replace_card
	yes.pressed.connect(_do_replace_card.bind(card_id, dim, box, picker_dim, picker_box))
	v.add_child(yes)
	var no := UI.button("Batal", 14)
	no.pressed.connect(_close_popup.bind(dim, box))
	v.add_child(no)


func _do_replace_card(
	card_id: String,
	dim: CanvasItem,
	box: CanvasItem,
	picker_dim: CanvasItem,
	picker_box: CanvasItem
) -> void:
	GameState.equip_card(card_id)
	AudioManager.play_sfx(&"card_equip")
	_refresh_slot()
	_close_popup(dim, box)
	_close_popup(picker_dim, picker_box)


func _close_popup(a: CanvasItem, b: CanvasItem) -> void:
	a.queue_free()
	b.queue_free()


# ------------------------------------------------------------------- pause --

func _set_paused(paused: bool) -> void:
	if _leaving:
		return
	if paused and (
		(_gate_popup != null and is_instance_valid(_gate_popup))
		or (_briefing != null and is_instance_valid(_briefing))
	):
		return
	if paused and not _paused:
		AudioManager.play_sfx(&"ui_popup")
	_hold_game(paused)
	if _pause_menu == null:
		_pause_menu = _build_pause_menu()
		_hud.add_child(_pause_menu)
	_pause_menu.visible = paused


## Hentikan / lanjutkan permainan tanpa menyentuh menu Jeda (dipakai menu Jeda
## dan konfirmasi Ulangi). Voice over (objek, petunjuk, gerbang) dan ketikan
## gelembung berhenti di posisinya, lalu lanjut dari titik yang sama.
func _hold_game(paused: bool) -> void:
	if paused != _paused:
		if paused:
			AudioManager.pause_voice()
		else:
			AudioManager.resume_voice()
		if _bubble != null:
			_bubble.set_paused(paused)
	_paused = paused
	if _player != null:
		_player.control_mode = (
			BinarPlayer.ControlMode.LOCKED if paused else BinarPlayer.ControlMode.PLAYER
		)


func _build_pause_menu() -> Control:
	var root := Control.new()
	UI.full_rect(root)
	root.add_child(UI.dim(Color(0, 0, 0, 0.6)))

	var box := UI.panel_box(Vector2(320, 0))
	UI.center_control(box)
	root.add_child(box)

	var v := UI.vbox(10)
	box.add_child(v)
	# Judul menu Jeda: nama biome (font judul), lalu keterangan kecil.
	v.add_child(UI.title(String(data["name"]), 18))
	v.add_child(UI.label("Istirahat sejenak", 14, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER))

	var resume := UI.button("Lanjutkan", 16)
	resume.pressed.connect(_set_paused.bind(false))
	v.add_child(resume)

	# Ulangi tidak lagi di sini: ikon di HUD (kiri Jeda), lihat _confirm_retry().
	var settings_btn := UI.button("Pengaturan", 16)
	settings_btn.pressed.connect(_open_settings)
	v.add_child(settings_btn)

	var exit_btn := UI.button("Keluar ke Peta", 16)
	exit_btn.pressed.connect(_confirm_leave.bind(_leave_to_map))
	v.add_child(exit_btn)

	var menu_btn := UI.button("Menu Utama", 16)
	menu_btn.pressed.connect(_confirm_leave.bind(_leave_to_main_menu))
	v.add_child(menu_btn)

	root.visible = false
	return root


func _on_restart() -> void:
	AudioManager.stop_voice()
	get_tree().reload_current_scene()


## Ikon Ulangi di HUD: game dijeda (tanpa menu Jeda) selama konfirmasi
## "Ulangi level ini?". Ya = _on_restart() (sama dengan tombol Ulangi lama),
## Batal / Esc = lanjut main.
func _confirm_retry() -> void:
	if _leaving or _paused or _confirm_open():
		return
	if (_gate_popup != null and is_instance_valid(_gate_popup)) \
			or (_briefing != null and is_instance_valid(_briefing)):
		return
	_hold_game(true)
	_confirm_popup = ConfirmPopup.open(_hud, RetryButton.CONFIRM_MESSAGE, _retry_level)
	_confirm_popup.tree_exited.connect(_on_retry_confirm_closed)


func _retry_level() -> void:
	_leaving = true
	_on_restart()


func _on_retry_confirm_closed() -> void:
	if _leaving or not is_inside_tree():
		return
	_hold_game(false)


## Pengaturan dari menu Jeda: game tetap jeda, menu Jeda disembunyikan selama
## popup terbuka lalu tampil lagi saat popup ditutup (X, Esc, klik di luar).
func _open_settings() -> void:
	if _settings_open():
		return
	_pause_menu.visible = false
	_settings_popup = SettingsPopup.open(_hud)
	_settings_popup.closed.connect(func() -> void:
		if _paused and _pause_menu != null:
			_pause_menu.visible = true)


func _settings_open() -> bool:
	return _settings_popup != null and is_instance_valid(_settings_popup)


## Konfirmasi keluar (Ya / Batal), sama untuk "Keluar ke Peta" dan "Menu Utama".
func _confirm_leave(on_yes: Callable) -> void:
	if _confirm_open():
		return
	_confirm_popup = ConfirmPopup.open(_hud, ConfirmPopup.LEAVE_MESSAGE, on_yes)


func _confirm_open() -> bool:
	return _confirm_popup != null and is_instance_valid(_confirm_popup)


func _leave_to_map() -> void:
	_leaving = true
	AudioManager.stop_voice()
	GameState.change_scene("res://scenes/map.tscn")


func _leave_to_main_menu() -> void:
	_leaving = true
	AudioManager.stop_voice()
	GameState.go_to_main_menu()


## Tombol lanjut gelembung bicara (spasi/panah sudah dipakai lompat dan jalan).
const BUBBLE_NEXT_KEYS: Array[Key] = [KEY_ENTER, KEY_KP_ENTER, KEY_E]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode in BUBBLE_NEXT_KEYS:
		if _dialog_open and not _paused and _bubble.advance():
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		# Popup Pengaturan menutup dirinya sendiri (kembali ke menu Jeda).
		if _settings_open():
			return
		# Esc/P saat konfirmasi terbuka = Batal, menu Jeda tetap tampil.
		if _confirm_open() and not _leaving:
			_confirm_popup.queue_free()
			return
		_set_paused(not _paused)
