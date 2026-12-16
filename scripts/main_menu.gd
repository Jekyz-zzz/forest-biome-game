extends Control
## Menu utama: latar hutan + papan penunjuk arah dengan tombol
## PLAY / SETTING / EXIT di sisi kanan.
##
## Label PLAY / SETTING / EXIT memakai gambar (anak node `Art` bertipe
## TextureRect di tiap tombol, atur posisi/ukuran di scenes/main_menu.tscn).
## Font theme (Hey Comic) tetap dipakai untuk teks FULLSCREEN versi web dan
## fallback lain. Tombol diberi efek hover: membesar, menyala, dan bergoyang
## halus.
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

## Intro pembuka (hanya sekali saat game baru dibuka, lihat splash.gd):
## dedaunan menutup layar lalu tersibak, logo RIMBANA membal, lalu logo
## bergeser ke tempatnya dan tombol menu memudar masuk.
const LEAF_TEXTURE := "res://assets/ui/screens/Foreground 1.png"
const LOGO_TEXTURE := "res://assets/ui/logo_rimbana.png"
const TITLE_FONT_PATH := "res://assets/fonts/font_judul.tres"
const INTRO_DARK := Color("0b2015")
const LOGO_GREEN := Color("3f8a1e")
const LOGO_WHITE := Color("f7f7ef")
## Peredupan latar selama logo RIMBANA tampil, supaya logo bawaan di
## main_menu_bg.png tidak terlihat dobel di belakang logo intro.
const INTRO_DIM_ALPHA := 0.72
## Kotak logo RIMBANA di dalam main_menu_bg.png (piksel gambar 2880x2048).
## Sama dengan "logo RIMBANA" di MENU_BG_PARTS, tools/screenshot_ui.gd
## (Rect2(64, 103, 344, 108) pada gambar skala 640 x 4,5).
const LOGO_TEX_RECT := Rect2(288.0, 463.5, 1548.0, 486.0)
const LOGO_FONT_SIZE := 70
const LOGO_OUTLINE_SIZE := 12
const BIRD_SFX := &"bird_chirp"
const INTRO_SFX := &"swoosh"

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

var _menu_buttons: Array[Button] = []
var _intro_playing := false
var _intro_dim: ColorRect
var _curtain: Control
var _curtain_left: Control
var _curtain_right: Control
var _intro_logo: Control
var _logo_target := Rect2()
var _intro_tweens: Array[Tween] = []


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
		# Di web, papan EXIT menampilkan teks FULLSCREEN (bukan gambar EXIT).
		var exit_art := _exit_button.get_node_or_null("Art") as CanvasItem
		if exit_art != null:
			exit_art.visible = false
	else:
		_style_plank(_exit_button, _on_exit)
	_style_credits(_credits_button)
	_menu_buttons = [_play_button, _setting_button, _exit_button, _credits_button]

	# Intro hanya diputar kalau splash baru saja membuka game. Kembali ke menu
	# dari peta/mini-game tidak menyetel flag ini, jadi menu tampil langsung.
	var show_intro := GameState.play_menu_intro
	GameState.play_menu_intro = false
	if show_intro:
		_play_intro()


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


# ------------------------------------------------------------------ intro --

func _play_intro() -> void:
	_intro_playing = true
	for b in _menu_buttons:
		b.modulate.a = 0.0
		b.disabled = true

	_build_intro_dim()
	_build_intro_logo()
	_build_curtain()

	# Latar diredupkan selama bagian logo (logo bawaan di gambar latar jadi
	# tidak terlihat dobel). Dedaunan menutupinya, jadi tidak terlihat "turun".
	var tw_dim := create_tween()
	tw_dim.tween_property(_intro_dim, "color:a", INTRO_DIM_ALPHA, 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_intro_tweens.append(tw_dim)

	# Tunggu satu frame supaya ukuran Background/root final, lalu letakkan
	# logo di tengah layar. Target akhirnya mengikuti logo RIMBANA yang sudah
	# tergambar di main_menu_bg.png (bukan posisi layar hardcode).
	await get_tree().process_frame
	if not _intro_playing:
		return

	_logo_target = _logo_target_rect()
	_intro_logo.size = _logo_target.size
	_intro_logo.pivot_offset = _logo_target.size * 0.5
	_intro_logo.position = (size - _logo_target.size) * 0.5

	# 0-1,5 dtk: dedaunan menutup layar tersibak ke kiri dan kanan.
	await get_tree().create_timer(0.1).timeout
	if not _intro_playing:
		return
	await _part_curtain()
	if not _intro_playing:
		return
	await get_tree().create_timer(0.1).timeout
	if not _intro_playing:
		return

	# 1,5-2,5 dtk: logo RIMBANA membal (TRANS_BACK) + kicau burung.
	_bounce_logo()
	await get_tree().create_timer(1.0).timeout
	if not _intro_playing:
		return

	# 2,5-2,85 dtk: logo bergeser ke posisinya di menu utama.
	await _slide_logo()
	if not _intro_playing:
		return

	# 2,85-3,35 dtk: logo memudar ke logo bawaan latar, tombol fade in.
	await _reveal_menu()
	if not _intro_playing:
		return

	_finish_intro()


func _build_intro_dim() -> void:
	_intro_dim = ColorRect.new()
	_intro_dim.color = Color(INTRO_DARK.r, INTRO_DARK.g, INTRO_DARK.b, 0.0)
	_intro_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_intro_dim)


func _build_intro_logo() -> void:
	# Logo RIMBANA diambil dari gambar latar menu itu sendiri (dipotong
	# dengan latar transparan), jadi saat mendarat di posisinya bentuknya
	# sama persis dengan logo bawaan dan bisa memudar tanpa terlihat beda.
	if ResourceLoader.exists(LOGO_TEXTURE):
		var tex := TextureRect.new()
		tex.texture = load(LOGO_TEXTURE) as Texture2D
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex.scale = Vector2(0.3, 0.3)
		tex.modulate.a = 0.0
		_intro_logo = tex
	else:
		# Cadangan kalau gambar logo belum ada: teks font judul.
		var label := Label.new()
		label.text = "RIMBANA"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(TITLE_FONT_PATH):
			label.add_theme_font_override("font", load(TITLE_FONT_PATH) as Font)
		label.add_theme_font_size_override("font_size", LOGO_FONT_SIZE)
		label.add_theme_color_override("font_color", LOGO_GREEN)
		label.add_theme_color_override("font_outline_color", LOGO_WHITE)
		label.add_theme_constant_override("outline_size", LOGO_OUTLINE_SIZE)
		label.scale = Vector2(0.3, 0.3)
		label.modulate.a = 0.0
		_intro_logo = label
	add_child(_intro_logo)


## Kotak logo RIMBANA di layar, dihitung dari Background yang sedang tampil.
func _logo_target_rect() -> Rect2:
	var bg := _background.get_global_rect()
	var tex := _background.texture
	if tex == null or tex.get_width() <= 0:
		return Rect2(bg.position, bg.size)
	var s := bg.size.x / float(tex.get_width())
	return Rect2(bg.position + LOGO_TEX_RECT.position * s, LOGO_TEX_RECT.size * s)


func _build_curtain() -> void:
	_curtain = Control.new()
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)

	_curtain_left = _make_curtain_half(true)
	_curtain_right = _make_curtain_half(false)
	_curtain.add_child(_curtain_left)
	_curtain.add_child(_curtain_right)


## Setengah tirai daun. Sisi kiri memakai separuh kiri Foreground 1.png, sisi
## kanan memakai separuh kanannya (dicerminkan). Latar hijau gelap di
## belakangnya membuat layar tertutup penuh walau gambar daun transparan.
func _make_curtain_half(left: bool) -> Control:
	var half := Control.new()
	half.anchor_left = 0.0 if left else 0.5
	half.anchor_right = 0.5 if left else 1.0
	half.anchor_top = 0.0
	half.anchor_bottom = 1.0
	half.mouse_filter = Control.MOUSE_FILTER_IGNORE
	half.clip_contents = true

	var bg := ColorRect.new()
	bg.color = INTRO_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	half.add_child(bg)

	if ResourceLoader.exists(LEAF_TEXTURE):
		var tex := load(LEAF_TEXTURE) as Texture2D
		if tex != null:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			var w := float(tex.get_width())
			atlas.region = Rect2(0.0 if left else w * 0.5, 0.0, w * 0.5, float(tex.get_height()))

			var art := TextureRect.new()
			art.texture = atlas
			art.flip_h = not left
			art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			half.add_child(art)

	return half


func _part_curtain() -> void:
	if not is_instance_valid(_curtain_left) or not is_instance_valid(_curtain_right):
		return
	var shift := size.x * 0.55 + 32.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_curtain_left, "position:x", _curtain_left.position.x - shift, 1.3)
	tw.tween_property(_curtain_right, "position:x", _curtain_right.position.x + shift, 1.3)
	_intro_tweens.append(tw)
	AudioManager.play_sfx(INTRO_SFX)
	await tw.finished


func _bounce_logo() -> void:
	if not is_instance_valid(_intro_logo):
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_intro_logo, "scale", Vector2.ONE, 0.6)
	tw.tween_property(_intro_logo, "modulate:a", 1.0, 0.2)
	_intro_tweens.append(tw)
	AudioManager.play_sfx(BIRD_SFX)


func _slide_logo() -> void:
	if not is_instance_valid(_intro_logo):
		return
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_intro_logo, "position", _logo_target.position, 0.35)
	_intro_tweens.append(tw)
	await tw.finished


func _reveal_menu() -> void:
	if is_instance_valid(_intro_dim):
		var tw_dim := create_tween()
		tw_dim.tween_property(_intro_dim, "color:a", 0.0, 0.45) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_intro_tweens.append(tw_dim)

	if is_instance_valid(_intro_logo):
		var tw_logo := create_tween()
		tw_logo.tween_property(_intro_logo, "modulate:a", 0.0, 0.3) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_intro_tweens.append(tw_logo)

	var i := 0
	for b in _menu_buttons:
		var tw := create_tween()
		tw.tween_interval(i * 0.07)
		tw.tween_property(b, "modulate:a", 1.0, 0.35)
		_intro_tweens.append(tw)
		i += 1

	await get_tree().create_timer(0.35 + 0.07 * maxi(_menu_buttons.size() - 1, 0)).timeout


func _skip_intro() -> void:
	if not _intro_playing:
		return
	for tw in _intro_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_intro_tweens.clear()
	_finish_intro()


func _finish_intro() -> void:
	if not _intro_playing:
		return
	_intro_playing = false
	if is_instance_valid(_intro_dim):
		_intro_dim.queue_free()
	_intro_dim = null
	if is_instance_valid(_curtain):
		_curtain.queue_free()
	_curtain = null
	_curtain_left = null
	_curtain_right = null
	if is_instance_valid(_intro_logo):
		_intro_logo.queue_free()
	_intro_logo = null
	for b in _menu_buttons:
		b.modulate.a = 1.0
		b.disabled = false


func _input(event: InputEvent) -> void:
	if not _intro_playing:
		return
	var pressed := false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo
	elif event is InputEventMouseButton:
		pressed = event.pressed
	elif event is InputEventScreenTouch:
		pressed = event.pressed
	elif event is InputEventJoypadButton:
		pressed = event.pressed
	if pressed:
		# Langsung ke keadaan akhir menu; event ini "ditelan" supaya tidak
		# ikut menekan tombol menu di bawahnya.
		_skip_intro()
		get_viewport().set_input_as_handled()


# ----------------------------------------------------------------- hover ----

func _on_plank_hover(b: Button, on: bool) -> void:
	# Jangan sentuh modulate/scale selama intro: tombol masih transparan dan
	# hover tidak boleh memunculkannya lebih awal.
	if _intro_playing:
		return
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
	if _intro_playing:
		return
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
