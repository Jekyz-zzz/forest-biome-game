extends Control
## Menu utama: latar hutan + papan penunjuk arah dengan tombol
## PLAY / SETTING / EXIT di sisi kanan.
##
## Font tombol = font judul dari theme (Hey Comic, assets/ui_theme.tres).
## Tombol diberi efek hover: membesar, menyala, dan bergoyang halus.
## Ganti gambar latar lewat node "Background" di scenes/main_menu.tscn.
##
## Area desain 640x360 (16:9), sama dengan layar lain. Latar 2880x2048 (45:32)
## diskalakan "cover" selebar layar (640x455) dan digeser 65 px ke atas
## (offset_top -65 di node Background): langit dipotong 65 px, rumput bawah
## 30 px. Logo RIMBANA (y 104-210 di gambar skala 640) dan papan petunjuk
## (sampai y 378) tetap utuh: logo 39 px dari tepi atas, papan EXIT 47 px dari
## tepi bawah. 65 dipilih karena jatuh di celah antarburung (burung atas
## berakhir di y ±64, burung besar kanan mulai y ±66), jadi tidak ada burung
## yang terbelah di tepi atas. Papan PLAY/SETTING/EXIT ditulis di atas papan
## gambar, jadi posisinya ikut geseran itu. Kalau gambar latar atau geserannya
## diganti, geser juga ketiga tombol.

const INK := Color("4a2a10")
const INK_HOVER := Color("5c3616")
const INK_PRESSED := Color("38200c")
const CREAM_OUTLINE := Color("f5e6b8")
const SHADOW := Color(0.15, 0.08, 0.02, 0.55)

## Ukuran font teks papan, seragam untuk PLAY/SETTING/EXIT. Dipilih agar
## "SETTING" muat di badan papan (~120 px) dengan margin.
const PLANK_FONT_SIZE := 24
## Ukuran font tombol KREDIT dan judul popup (MULAI BARU?, KREDIT).
const CREDITS_FONT_SIZE := 24
## Versi web (itch.io): tab browser tidak bisa ditutup dari game, jadi papan
## EXIT menjadi tombol layar penuh (nyala/mati bergantian, label tetap).
## Lebar isi papan EXIT 123 px (di antara text_margin). Dicek di screenshot:
## "LAYAR PENUH" 24 (147 px) keluar papan, "FULLSCREEN" 24 (130 px) menyentuh
## tepi kanan, "FULLSCREEN" 22 (119 px) muat rapi, sebahasa dengan PLAY/SETTING.
const WEB_FULLSCREEN_TEXT := "FULLSCREEN"
const WEB_FULLSCREEN_FONT_SIZE := 22
const POPUP_TITLE_FONT_SIZE := 28

@onready var _background: TextureRect = $Background
@onready var _play_button: Button = $Planks/PlayButton
@onready var _setting_button: Button = $Planks/SettingButton
@onready var _exit_button: Button = $Planks/ExitButton
@onready var _credits_button: Button = $CreditsButton


func _ready() -> void:
	GameState.apply_menu_window()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	_style_plank(_play_button, _on_start)
	_style_plank(_setting_button, _open_settings)
	if GameState.is_web():
		_style_plank(_exit_button, _on_web_fullscreen)
		_exit_button.text = WEB_FULLSCREEN_TEXT
		_exit_button.add_theme_font_size_override("font_size", WEB_FULLSCREEN_FONT_SIZE)
	else:
		_style_plank(_exit_button, _on_exit)
	_style_credits(_credits_button)


# ------------------------------------------------------------------ gaya ----

func _style_plank(b: Button, action: Callable) -> void:
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("base_rotation", b.rotation)

	b.add_theme_font_size_override("font_size", PLANK_FONT_SIZE)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK_HOVER)
	b.add_theme_color_override("font_pressed_color", INK_PRESSED)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_color_override("font_outline_color", CREAM_OUTLINE)
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_color_override("font_shadow_color", SHADOW)
	b.add_theme_constant_override("shadow_offset_x", 0)
	b.add_theme_constant_override("shadow_offset_y", 3)
	b.add_theme_constant_override("shadow_outline_size", 3)

	# Area tombol menutupi seluruh papan (ekor sampai ujung panah); teks
	# diletakkan di tengah BADAN papan lewat margin kiri/kanan dari metadata
	# node (text_margin_left/right, bisa diatur di Inspector).
	var empty := StyleBoxEmpty.new()
	empty.set_content_margin_all(0)
	empty.content_margin_left = float(b.get_meta("text_margin_left", 0.0))
	empty.content_margin_right = float(b.get_meta("text_margin_right", 0.0))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, empty)

	b.pressed.connect(action)
	b.mouse_entered.connect(_on_plank_hover.bind(b, true))
	b.mouse_exited.connect(_on_plank_hover.bind(b, false))
	b.button_down.connect(_on_plank_down.bind(b))
	b.button_up.connect(_on_plank_up.bind(b))


func _style_credits(b: Button) -> void:
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", CREDITS_FONT_SIZE)
	b.add_theme_color_override("font_color", CREAM_OUTLINE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color("d9c88f"))
	b.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.9))
	b.add_theme_constant_override("outline_size", 5)

	var empty := StyleBoxEmpty.new()
	empty.set_content_margin_all(0)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, empty)

	b.pressed.connect(_open_credits)
	# Tulisan KREDIT hanya 30 px tinggi: area sentuh diperluas ke 44 px.
	UI.ensure_touch_hit(b)
	b.mouse_entered.connect(_on_credits_hover.bind(b, true))
	b.mouse_exited.connect(_on_credits_hover.bind(b, false))


# ----------------------------------------------------------------- hover ----

func _on_plank_hover(b: Button, on: bool) -> void:
	_stop_pulse(b)

	if on:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_BACK)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2(1.08, 1.08), 0.18)
		tw.tween_property(b, "modulate", Color(1.15, 1.1, 0.95), 0.18)

		var base: float = float(b.get_meta("base_rotation", 0.0))
		var pulse := create_tween().set_loops()
		pulse.set_trans(Tween.TRANS_SINE)
		pulse.set_ease(Tween.EASE_IN_OUT)
		pulse.tween_property(b, "rotation", base + 0.018, 0.4)
		pulse.tween_property(b, "rotation", base - 0.018, 0.4)
		b.set_meta("pulse", pulse)
	else:
		var base: float = float(b.get_meta("base_rotation", 0.0))
		var tw := create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_SINE)
		tw.tween_property(b, "scale", Vector2.ONE, 0.15)
		tw.tween_property(b, "modulate", Color.WHITE, 0.15)
		tw.tween_property(b, "rotation", base, 0.15)


func _on_plank_down(b: Button) -> void:
	_stop_pulse(b)
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(0.96, 0.96), 0.06)


func _on_plank_up(b: Button) -> void:
	var target := Vector2(1.08, 1.08) if b.is_hovered() else Vector2.ONE
	var tw := create_tween()
	tw.tween_property(b, "scale", target, 0.08)


func _stop_pulse(b: Button) -> void:
	if not b.has_meta("pulse"):
		return
	var old: Tween = b.get_meta("pulse")
	if old != null and old.is_valid():
		old.kill()
	b.remove_meta("pulse")


func _on_credits_hover(b: Button, on: bool) -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "modulate", Color(1.2, 1.15, 0.95) if on else Color.WHITE, 0.12)


# ------------------------------------------------------------------ aksi ----

func _on_start() -> void:
	if GameState.has_progress():
		_open_start_choice()
	else:
		GameState.change_scene("res://scenes/intro.tscn")


## Popup saat pemain menekan PLAY tapi sudah punya progres tersimpan.
func _open_start_choice() -> void:
	var dim := UI.dim()
	add_child(dim)
	var box := UI.panel_box(Vector2(340, 0))
	UI.center_control(box)
	add_child(box)

	var v := UI.vbox(12)
	box.add_child(v)
	v.add_child(_popup_title("LANJUTKAN?"))

	v.add_child(UI.label(
		"Progres permainan ditemukan. Lanjutkan perjalananmu atau mulai dari awal?",
		14, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 300
	))

	var cont := UI.button("Lanjutkan", 16)
	cont.pressed.connect(_continue_game.bind(dim, box))
	v.add_child(cont)

	var restart := UI.button("Mulai Baru", 16)
	restart.pressed.connect(_confirm_new_game.bind(dim, box))
	v.add_child(restart)

	var cancel := UI.button("Batal", 16)
	cancel.pressed.connect(_close_popup.bind(dim, box))
	v.add_child(cancel)


## Lanjutkan save lama: langsung ke peta, intro tidak diputar ulang.
func _continue_game(dim: CanvasItem, box: CanvasItem) -> void:
	dim.queue_free()
	box.queue_free()
	GameState.change_scene("res://scenes/map.tscn")


func _confirm_new_game(dim: CanvasItem, box: CanvasItem) -> void:
	dim.queue_free()
	box.queue_free()
	_open_new_game_confirm()


## Konfirmasi kedua sebelum menghapus progres.
func _open_new_game_confirm() -> void:
	var dim := UI.dim()
	add_child(dim)
	var box := UI.panel_box(Vector2(360, 0))
	UI.center_control(box)
	add_child(box)

	var v := UI.vbox(12)
	box.add_child(v)
	v.add_child(_popup_title("MULAI BARU?"))

	v.add_child(UI.label(
		"Semua progres (koin, kartu, dan bioma yang diselamatkan) akan dihapus. Pengaturan suara tetap disimpan.",
		14, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 320
	))

	var yes := UI.button("Ya, Mulai Baru", 16)
	yes.pressed.connect(_start_new_game.bind(dim, box))
	v.add_child(yes)

	var cancel := UI.button("Batal", 16)
	cancel.pressed.connect(_close_popup.bind(dim, box))
	v.add_child(cancel)


func _start_new_game(dim: CanvasItem, box: CanvasItem) -> void:
	dim.queue_free()
	box.queue_free()
	GameState.new_game()
	GameState.change_scene("res://scenes/intro.tscn")


func _on_exit() -> void:
	get_tree().quit()


## Versi web: layar penuh nyala/mati. Bila halaman induk (iframe itch.io)
## tidak mengizinkan layar penuh, tombol diam saja: tanpa cek ini Godot
## menulis ERROR "The request was denied" di console tiap kali ditekan.
func _on_web_fullscreen() -> void:
	if not bool(JavaScriptBridge.eval("document.fullscreenEnabled === true", true)):
		return
	GameState.toggle_fullscreen()


## Popup pengaturan memakai komponen bersama (scenes/settings_popup.tscn),
## sama dengan tombol Setting di peta.
func _open_settings() -> SettingsPopup:
	return SettingsPopup.open(self, SettingsPopup.Style.LENGKAP)


## Popup KREDIT bersama (sama dengan tombol Kredit di popup Pengaturan);
## teksnya ada di SettingsPopup.open_credits().
func _open_credits() -> Control:
	return SettingsPopup.open_credits(self)


func _popup_title(text: String) -> Label:
	var l := UI.label(text, POPUP_TITLE_FONT_SIZE, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	l.theme_type_variation = &"TitleLabel"  # font judul (Hey Comic)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.06, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _close_popup(a: CanvasItem, b: CanvasItem) -> void:
	a.queue_free()
	b.queue_free()
