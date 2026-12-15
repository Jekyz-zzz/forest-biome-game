@tool
extends Control
## Peta utama.
## Latar & zona sudah tersusun sebagai node di map.tscn supaya bisa
## digeser / diganti asetnya langsung di editor Godot.
## Isi properti "background" di Inspector untuk memakai gambar peta sendiri.

@export var background: Texture2D:
	set(value):
		background = value
		_apply_background()

@export_group("Pohon")
## Gambar slot kosong (pohon mati).
@export var dead_tree_texture: Texture2D:
	set(value):
		dead_tree_texture = value
		_apply_tree_textures()
## Variasi pohon hidup. Satu set tekstur dipakai untuk semua area peta.
## Slot ke-1, 3, 5, ... memakai variasi 1, slot ke-2, 4, 6, ... memakai
## variasi 2, dan seterusnya (tidak acak).
@export var tree_textures: Array[Texture2D] = []:
	set(value):
		tree_textures = value
		_apply_tree_textures()
@export_group("")

@onready var _coin_label: Label = $TopBar/CoinLabel
@onready var _shop_button: Button = $TopBar/ShopButton
## Ikon gear digambar oleh child GearIcon (otomatis memakai
## assets/ui/buttons/btn_setting.png kalau file itu ada).
@onready var _setting_button: Button = $TopBar/SettingButton
## Tombol ikon rumah "Menu Utama" di pojok kiri atas: cermin tombol gerigi
## (ukuran, jarak tepi, dan gaya sama; ikon digambar child HomeIcon, script
## GearIcon dengan symbol = HOME). Konfirmasi Ya / Batal lewat ConfirmPopup.
@onready var _main_menu_button: Button = $TopBar/MainMenuButton
@onready var _zones_root: Control = $Zones
@onready var _overlay: Control = $Overlay

var _zone_nodes: Dictionary = {}
## Popup konfirmasi "Menu Utama" (null bila tertutup).
var _confirm_popup: Control

## Pesan konfirmasi kembali ke menu utama. Progres peta selalu tersimpan
## (GameState menyimpan tiap ada perubahan), jadi berbeda dengan
## ConfirmPopup.LEAVE_MESSAGE di menu Jeda.
const MAIN_MENU_MESSAGE := "Kembali ke menu utama? Progresmu sudah tersimpan."

## Alpha island_hijau untuk tahap peta 0, 1, 2, 3.
## Tahap 0 = gersang. Tahap 1 baru aktif setelah pemain membeli bibit DAN
## pupuk (lihat GameState.map_has_greened()).
const GREEN_ALPHA_BY_STAGE: Array[float] = [0.0, 0.55, 0.78, 1.0]
## Semua grup slot pohon di peta. Bibit yang dibeli mengisi slot secara
## bergiliran supaya ketiga area tumbuh bersamaan.
const SLOT_GROUPS: Array[String] = [
	"MapDecor/SlotsHujan",
	"MapDecor/SlotsSabana",
	"MapDecor/SlotsMangrove",
]


func _ready() -> void:
	_apply_background()
	_apply_tree_textures()
	if Engine.is_editor_hint():
		return

	_style_icon_button(_shop_button)
	_shop_button.pressed.connect(_on_shop_pressed)
	_style_icon_button(_setting_button)
	_setting_button.pressed.connect(_open_settings)
	_style_icon_button(_main_menu_button)
	_main_menu_button.pressed.connect(_confirm_main_menu)

	_collect_zones()
	_refresh_zone_status()
	# Dipanggil setiap kali scene peta dimuat (termasuk kembali dari toko).
	_refresh_map_growth()

	GameState.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(GameState.coins)

	_check_notifications()
	# Tahap peta naik / zona baru "Terselamatkan": bunyikan sekali setelah fade.
	if GameState.take_map_news():
		AudioManager.play_sfx(&"activation", 0.4)


# ------------------------------------------------------------------ latar --

func _apply_background() -> void:
	var bg := get_node_or_null("BackgroundArt") as TextureRect
	var scenery := get_node_or_null("Scenery") as CanvasItem
	if bg == null:
		return
	if background != null:
		bg.texture = background
		bg.visible = true
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if scenery != null:
			scenery.visible = false
	else:
		bg.visible = false
		if scenery != null:
			scenery.visible = true


# ----------------------------------------------------------- kehijauan --

## Pasang texture ke setiap slot. Jalan juga di editor untuk pratinjau.
func _apply_tree_textures() -> void:
	if not is_inside_tree():
		return
	for group_path in SLOT_GROUPS:
		var group := get_node_or_null(group_path)
		if group == null:
			continue
		var index := 0
		for slot in group.get_children():
			if not slot is TreeSlot:
				continue
			var tree_slot := slot as TreeSlot
			tree_slot.dead_texture = dead_tree_texture
			tree_slot.alive_texture = tree_textures[index % tree_textures.size()] if not tree_textures.is_empty() else null
			index += 1


func _refresh_map_growth() -> void:
	var stage := clampi(GameState.get_map_stage(), 0, GREEN_ALPHA_BY_STAGE.size() - 1)
	var green := get_node_or_null("BackgroundGreen") as CanvasItem
	if green != null:
		green.modulate.a = GREEN_ALPHA_BY_STAGE[stage]

	## Sebelum bibit + pupuk dibeli, peta tetap gersang: semua pohon mati.
	var grown := 0
	if GameState.map_has_greened():
		grown = GameState.seed_count()

	var slots_by_group: Array = []
	var max_slots := 0
	for group_path in SLOT_GROUPS:
		var group := get_node_or_null(group_path)
		if group == null:
			continue
		var slots: Array[TreeSlot] = []
		for child in group.get_children():
			if child is TreeSlot:
				slots.append(child as TreeSlot)
		slots_by_group.append(slots)
		max_slots = maxi(max_slots, slots.size())

	## Isi bergiliran: slot pertama tiap area, lalu slot kedua, dst.
	## Setiap bibit menggantikan satu pohon mati, jadi pergantiannya terlihat
	## bertahap dan ketiga area tumbuh bersamaan.
	var filled := 0
	for i in range(max_slots):
		for gi in range(slots_by_group.size()):
			var slots: Array = slots_by_group[gi]
			if i >= slots.size():
				continue
			var tree_slot: TreeSlot = slots[i]
			tree_slot.alive = filled < grown
			tree_slot.visible = true
			filled += 1


# ------------------------------------------------------------------ zona --

func _collect_zones() -> void:
	_zone_nodes.clear()
	for child in _zones_root.get_children():
		if child is BiomeZone:
			var zone: BiomeZone = child
			_zone_nodes[zone.biome_id] = zone
			zone.pressed.connect(_on_zone_pressed.bind(zone.biome_id))


func _refresh_zone_status() -> void:
	for biome_id in _zone_nodes:
		var zone: BiomeZone = _zone_nodes[biome_id]
		zone.refresh_state(
			GameState.is_biome_saved(biome_id),
			GameState.is_biome_completed(biome_id),
			GameState.is_biome_unlocked(biome_id)
		)


# ------------------------------------------------------------------ topbar --

func _on_coins_changed(total: int) -> void:
	_coin_label.text = "%d" % total


func _on_shop_pressed() -> void:
	GameState.change_scene("res://scenes/shop.tscn")


## Popup pengaturan bersama (sama dengan menu utama), di atas semua node peta.
func _open_settings() -> SettingsPopup:
	return SettingsPopup.open(_overlay)


## Tombol rumah "Menu Utama": konfirmasi Ya / Batal yang sama dengan menu Jeda.
func _confirm_main_menu() -> void:
	if _confirm_popup != null and is_instance_valid(_confirm_popup):
		return
	_confirm_popup = ConfirmPopup.open(_overlay, MAIN_MENU_MESSAGE, _go_to_main_menu)


## Simpan sekali lagi (pengaman; progres sudah tersimpan tiap berubah), lalu
## ke menu utama lewat fade yang sama dengan menu Jeda.
func _go_to_main_menu() -> void:
	GameState.save_game()
	GameState.go_to_main_menu()


# ------------------------------------------------------------ tombol ikon --

## Tombol bergambar (mis. Toko). Efek sama dengan papan di menu utama:
## membesar + menyala saat hover, mengecil sedikit saat ditekan.
func _style_icon_button(b: Button) -> void:
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pivot_offset = b.size / 2.0
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, empty)
	b.mouse_entered.connect(_on_icon_button_hover.bind(b, true))
	b.mouse_exited.connect(_on_icon_button_hover.bind(b, false))
	b.button_down.connect(_on_icon_button_scale.bind(b, Vector2(0.96, 0.96), 0.06))
	b.button_up.connect(func() -> void:
		_on_icon_button_scale(b, Vector2(1.08, 1.08) if b.is_hovered() else Vector2.ONE, 0.08))


func _on_icon_button_hover(b: Button, on: bool) -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK if on else Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2(1.08, 1.08) if on else Vector2.ONE, 0.18 if on else 0.15)
	tw.tween_property(b, "modulate", Color(1.15, 1.1, 0.95) if on else Color.WHITE, 0.18 if on else 0.15)


func _on_icon_button_scale(b: Button, target: Vector2, duration: float) -> void:
	create_tween().tween_property(b, "scale", target, duration)


# -------------------------------------------------------------------- popup --

func _on_zone_pressed(biome_id: String) -> void:
	if not GameState.is_biome_unlocked(biome_id):
		_show_locked_popup(biome_id)
		return

	var biome := BiomeData.get_biome(biome_id)
	var dim := UI.dim()
	_overlay.add_child(dim)
	var box := UI.panel_box(Vector2(400, 0))
	UI.center_control(box)
	_overlay.add_child(box)

	var v := UI.vbox(14)
	box.add_child(v)
	v.add_child(UI.label(
		"Masuk ke %s?" % biome["name"],
		18, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 360
	))

	var explore_btn := UI.button("Jelajahi", 16)
	explore_btn.pressed.connect(_enter_biome.bind(biome_id, dim, box))
	v.add_child(explore_btn)

	var back := UI.button("Kembali", 16)
	back.pressed.connect(_close_popup.bind(dim, box))
	v.add_child(back)


func _show_locked_popup(biome_id: String) -> void:
	var biome := BiomeData.get_biome(biome_id)
	var dim := UI.dim()
	_overlay.add_child(dim)
	var box := UI.panel_box(Vector2(400, 0))
	UI.center_control(box)
	_overlay.add_child(box)

	var v := UI.vbox(14)
	box.add_child(v)
	v.add_child(UI.label(
		"%s masih terkunci." % biome["name"],
		18, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 360
	))
	var reason := "Selesaikan Hutan Hujan dan Hutan Sabana dulu, ya."
	if biome_id == "mangrove":
		reason = "Hutan ini belum bisa dibuka. Nantikan pembaruannya, ya."
	v.add_child(UI.label(
		reason,
		14, Color("ffe9a8"), HORIZONTAL_ALIGNMENT_CENTER, 350
	))

	var ok := UI.button("Mengerti", 16)
	ok.pressed.connect(_close_popup.bind(dim, box))
	v.add_child(ok)


func _enter_biome(biome_id: String, dim: CanvasItem, box: CanvasItem) -> void:
	dim.queue_free()
	box.queue_free()
	if not GameState.is_biome_unlocked(biome_id):
		_show_locked_popup(biome_id)
		return
	GameState.current_biome = biome_id
	GameState.change_scene("res://scenes/explore.tscn")


func _close_popup(a: CanvasItem, b: CanvasItem) -> void:
	a.queue_free()
	b.queue_free()


# -------------------------------------------------------------- notifikasi --

func _check_notifications() -> void:
	if GameState.pending_map_toast != "":
		var msg := GameState.pending_map_toast
		GameState.pending_map_toast = ""
		_show_toast(msg)

	if GameState.all_biomes_completed() and not GameState.ending_shown:
		GameState.ending_shown = true
		_show_ending()


func _show_toast(msg: String) -> void:
	var toast := UI.panel_box()
	toast.add_child(UI.label(msg, 14, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 400))
	add_child(toast)
	# Tengah horizontal dihitung dari lebar kotak (label 400 + padding panel);
	# dulu x tetap 120 sehingga toast 12 px ke kanan.
	toast.reset_size()
	toast.position = Vector2(roundf((640.0 - toast.size.x) / 2.0), -50)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK)
	tw.tween_property(toast, "position:y", 70.0, 0.5)
	tw.tween_interval(2.8)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)
	tw.tween_callback(toast.queue_free)


func _show_ending() -> void:
	var dim := UI.dim(Color(0, 0, 0, 0.7))
	_overlay.add_child(dim)
	var box := UI.panel_box(Vector2(460, 0))
	UI.center_control(box)
	_overlay.add_child(box)

	var v := UI.vbox(14)
	box.add_child(v)
	v.add_child(UI.label(
		"Berkat kamu, nusantara kembali bernapas.",
		20, Color("bdf2a0"), HORIZONTAL_ALIGNMENT_CENTER, 420
	))
	v.add_child(UI.label(
		"Ketiga hutan telah pulih. Terima kasih, penjaga hutan!",
		14, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 420
	))

	var again := UI.button("Main Lagi", 16)
	again.pressed.connect(_on_play_again.bind(dim, box))
	v.add_child(again)

	var shop := UI.button("Ke Toko", 16)
	shop.pressed.connect(_on_shop_pressed)
	v.add_child(shop)


func _on_play_again(dim: CanvasItem, box: CanvasItem) -> void:
	dim.queue_free()
	box.queue_free()
	GameState.ending_shown = true
	GameState.change_scene("res://scenes/main_menu.tscn")
