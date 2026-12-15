class_name SettingsPopup
extends Control
## Popup Pengaturan bersama: menu utama, peta, dan menu Jeda (explore + semua
## mini-game). Buka lewat `SettingsPopup.open(parent, style)`; popup menghapus dirinya
## sendiri saat ditutup lalu memancarkan `closed`.
##
## Tata letak mengikuti docs/mockups/settings.png (lihat konstanta *_RECT):
## papan isi (settings_board.png), tombol X (btn_close.png), dua baris ikon +
## slider volume (VolumeSlider), dan tombol hijau Kredit / Cara Main. Latar buram
## di mockup tidak dipakai: popup tampil di atas layar yang sedang terbuka.
##
## Dua versi (Style), dipilih saat open():
##   LENGKAP (menu utama): papan gantung settings_sign.png (dahan + semak) yang
##     dahannya keluar dari tepi kiri layar seperti mockup; peredupan tipis.
##   RINGKAS (bawaan: peta, explore, mini-game): tanpa dahan dan semak; papan isi
##     di tengah layar dengan papan kayu kecil "Pengaturan" di tengah tepi atasnya
##     (gaya kotak Button di theme, sama dengan banner nama biome); peredupan
##     lebih gelap supaya HUD di belakang tidak mengganggu.
##
## Tutup: tombol X, Esc (atau P), atau klik/ketuk di luar papan.
## Popup memakai theme global (assets/ui_theme.tres) secara eksplisit,
## supaya tampilannya sama persis walau scene induknya punya theme sendiri.

signal closed

enum Style { LENGKAP, RINGKAS }

const SCENE_PATH := "res://scenes/settings_popup.tscn"
const THEME_PATH := "res://assets/ui_theme.tres"

const SIGN_PATH := "res://assets/ui/settings/settings_sign.png"
const BOARD_PATH := "res://assets/ui/settings/settings_board.png"
const CLOSE_PATH := "res://assets/ui/settings/btn_close.png"
## Ikon di kiri slider: [ada suara, bisu]. Ikon bisu tampil saat volume 0.
const SOUND_ICONS := {
	"music": ["res://assets/ui/buttons/btn_sound.png", "res://assets/ui/buttons/btn_mute_music.png"],
	"sfx": ["res://assets/ui/buttons/btn_speaker.png", "res://assets/ui/buttons/btn_mute_sound.png"],
}

## Mockup 2880x2048 dipetakan dengan skala 360/2048 ke koordinat "Frame"
## (screen_rect). Frame lalu digeser di _layout() supaya bagian papan isi yang
## terlihat (BOARD_VISIBLE) tepat di tengah area popup = area parent yang terlihat
## (640x360, termasuk menu utama), di kedua versi.
const FRAME_SIZE := Vector2(640, 360)
const MOCKUP_SCALE := 360.0 / 2048.0
const MOCKUP_ORIGIN := Vector2((640.0 - 2880.0 * MOCKUP_SCALE) / 2.0, 12.0)

## Posisi tiap bagian dalam piksel mockup (hasil template matching aset).
## Papan nama, X, dan ikon berskala 1 di mockup; papan berskala 2.
const SIGN_RECT := Rect2(-66, 6, 1346, 766)
## Muka papan nama (kayu terang) dalam piksel settings_sign.png.
const SIGN_FACE := Rect2(157, 397, 603, 303)
const BOARD_RECT := Rect2(814, 626, 1694, 1244)
## Bagian papan yang terlihat (piksel mockup) = piksel tidak transparan
## settings_board.png (2, 0, 831, 608) x 2. Bagian inilah yang dipusatkan.
const BOARD_VISIBLE := Rect2(818, 626, 1662, 1216)
## Bagian papan gantung yang terlihat (piksel settings_sign.png).
const SIGN_OPAQUE := Rect2(31, 32, 1290, 685)
## Di layar yang pendek, papan gantung dijepit sejauh ini dari tepi atas.
const SIGN_TOP_MARGIN := 4.0
const CLOSE_RECT := Rect2(2462, 508, 160, 160)
const ICON_RECTS := {
	"music": Rect2(1146, 916, 208, 208),
	"sfx": Rect2(1146, 1148, 200, 200),
}
const SLIDER_RECTS := {
	"music": Rect2(1376, 916, 800, 200),
	"sfx": Rect2(1376, 1148, 800, 200),
}
const BUTTON_RECTS := [Rect2(1146, 1380, 500, 200), Rect2(1676, 1380, 500, 200)]

## Area klik tombol X (px layar) lebih besar dari gambarnya (28 px) supaya
## mudah disentuh (minimal UI.TOUCH_MIN = 44).
const CLOSE_HIT_SIZE := 44.0

const TITLE_TEXT := "Pengaturan"
const TITLE_FONT_SIZE := 17
const TITLE_COLOR := Color("622a17")
const TITLE_SHADOW := Color(1, 0.96, 0.85, 0.45)

const BUTTON_FONT_SIZE := 15
const BUTTON_RADIUS := 9.0
const BUTTON_FACE := Color("539820")
const BUTTON_FACE_HOVER := Color("5fa826")
const BUTTON_FACE_PRESSED := Color("4a8a1c")
const BUTTON_EDGE := Color("3e7218")
const BUTTON_TEXT_SHADOW := Color(0.12, 0.2, 0.08, 0.75)
## Bingkai tombol hijau (px layar 640x360, hasil ukur mockup): bayangan abu-abu,
## bingkai putih, tepi gelap di sisi atas dan kiri bagian dalam.
const BOX_FRAME_WIDTH := 2.5
const BOX_FRAME_COLOR := Color.WHITE
const BOX_SHADOW_OFFSET := Vector2(1.0, 1.5)
const BOX_SHADOW_COLOR := Color("b2b0af")
const BOX_INNER_EDGE := Vector2(1.3, 1.4)

## Peredupan di belakang popup: tipis di versi lengkap (menu utama), lebih gelap
## di versi ringkas supaya HUD dan teks game di belakang tidak mengganggu.
const DIM_LENGKAP := Color(0, 0, 0, 0.35)
const DIM_RINGKAS := Color(0, 0, 0, 0.55)

## Papan judul kecil versi ringkas (px layar).
const PLANK_HEIGHT := 32.0
## Pusat tegak papan judul diukur dari tepi atas papan isi: menutupi bingkai
## kayu atas (25 px), tidak sampai ke kertas.
const PLANK_CENTER_Y := 4.0
const PLANK_PAD_X := 16.0
const PLANK_FONT_SIZE := 18
## Piksel papan nama dengan alpha di atas ini dihitung bagian popup (klik di
## situ tidak menutup popup).
const ALPHA_HIT := 0.1
const OPEN_TIME := 0.12

## Popup info (Kredit, Cara Main): gaya panel gelap yang sama dengan popup lain.
const INFO_TITLE_FONT_SIZE := 28
const INFO_TEXT_SIZE := 14
const INFO_DIM := Color(0, 0, 0, 0.5)
const HOWTO_WIDTH := 470
## Lebar kolom keterangan Cara Main (teks lebih panjang turun ke baris baru).
const HOWTO_TEXT_WIDTH := 260

## Cara Main sesuai kontrol di kode (GameState._ensure_input_actions,
## speech_bubble.gd, toko kios, menu Jeda). Versi sentuh dipakai bila input
## terakhir sentuhan (SpeechBubble.touch_mode).
const HOWTO_KEYBOARD := [
	["Jalan", "A / D atau panah kiri / kanan"],
	["Lompat", "W, panah atas, atau Spasi"],
	["Gelembung bicara", "Enter, E, atau klik gelembung"],
	["Toko", "klik barang, lalu Beli"],
	["Mini-game", "ikuti petunjuk di awal permainan"],
	["Jeda", "Esc atau P"],
]
## Tombol sentuh explore: scripts/touch_controls.gd.
const HOWTO_TOUCH := [
	["Jalan", "tahan tombol panah di kiri bawah"],
	["Lompat", "ketuk tombol Lompat di kanan bawah (bisa sambil jalan)"],
	["Gelembung bicara", "ketuk gelembung atau tombol Lanjut"],
	["Toko", "ketuk barang, lalu Beli"],
	["Mini-game", "ketuk atau tarik, ikuti petunjuk di awal; lari: ketuk layar untuk lompat"],
	["Jeda", "ketuk tombol Jeda di kanan atas"],
]

var style := Style.RINGKAS
var _frame: Control
var _sign: TextureRect
## Papan judul kecil (versi ringkas); null di versi lengkap.
var _title_plank: PanelContainer
var _sign_image: Image
var _board: TextureRect
var _close_button: Button
var _icons := {}
var _sliders := {}
var _buttons: Array[Button] = []
var _title: Label
var _info: InfoPopup
var _closing := false


## Buat popup dan tambahkan ke `parent` (mis. root menu, Overlay peta, atau
## CanvasLayer HUD). Bawaan versi ringkas; menu utama memakai Style.LENGKAP.
static func open(parent: Node, popup_style := Style.RINGKAS) -> SettingsPopup:
	var popup := (load(SCENE_PATH) as PackedScene).instantiate() as SettingsPopup
	popup.style = popup_style
	parent.add_child(popup)
	return popup


func _ready() -> void:
	theme = load(THEME_PATH) as Theme
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # klik ditahan oleh Dim
	_build()
	_refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, OPEN_TIME)
	AudioManager.play_sfx(&"ui_modal")


## Tutup popup (dan popup info di atasnya). Aman dipanggil berkali-kali.
func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	queue_free()


## true selama popup Kredit / Cara Main terbuka di atas popup ini.
func info_open() -> bool:
	return _info != null and is_instance_valid(_info)


# ------------------------------------------------------------------ susun --

func _build() -> void:
	var dim := UI.dim(DIM_LENGKAP if style == Style.LENGKAP else DIM_RINGKAS)
	dim.name = "Dim"
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	if style == Style.LENGKAP:
		_build_sign()

	# Wadah semua bagian papan; posisinya diatur _layout() (papan di tengah).
	_frame = Control.new()
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.size = FRAME_SIZE
	add_child(_frame)

	# Papan menahan klik supaya klik di atas papan tidak menutup popup.
	_board = _texture_rect("Board", BOARD_PATH, BOARD_RECT)
	_board.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.add_child(_board)

	for kind in ["music", "sfx"]:
		_frame.add_child(_build_icon(kind))
		_frame.add_child(_build_slider(kind))

	_buttons.append(_build_green_button("Kredit", BUTTON_RECTS[0], _open_credits))
	_buttons.append(_build_green_button("Cara Main", BUTTON_RECTS[1], _open_howto))
	for b in _buttons:
		_frame.add_child(b)
		# Ukuran diset setelah kotak theme dikosongkan dan tombol masuk tree:
		# set size sebelumnya ikut margin papan kayu theme dan tidak menyusut lagi.
		b.reset_size()

	if style == Style.RINGKAS:
		_build_title_plank()

	_close_button = _build_close_button()
	_frame.add_child(_close_button)

	_layout()
	resized.connect(_layout)


## Rect mockup -> rect di koordinat Frame.
static func screen_rect(mockup: Rect2) -> Rect2:
	return Rect2(MOCKUP_ORIGIN + mockup.position * MOCKUP_SCALE, mockup.size * MOCKUP_SCALE)


## Kotak membulat bergaya mockup untuk tombol hijau: bayangan, bingkai putih,
## tepi gelap atas-kiri, lalu muka. Mengembalikan area dalam bingkai.
static func draw_frame_box(
	ci: CanvasItem, rect: Rect2, radius: float, face: Color, edge: Color
) -> Rect2:
	var r := int(ceil(radius))
	ci.draw_style_box(_flat_box(BOX_SHADOW_COLOR, r), Rect2(rect.position + BOX_SHADOW_OFFSET, rect.size))
	ci.draw_style_box(_flat_box(BOX_FRAME_COLOR, r), rect)
	var inner := rect.grow(-BOX_FRAME_WIDTH)
	var r_in := maxi(int(ceil(radius - BOX_FRAME_WIDTH)), 1)
	ci.draw_style_box(_flat_box(edge, r_in), inner)
	ci.draw_style_box(_flat_box(face, r_in), Rect2(inner.position + BOX_INNER_EDGE, inner.size - BOX_INNER_EDGE))
	return inner


static func _flat_box(color: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing_size = 0.6
	return sb


## Posisi dari ukuran area yang benar-benar terlihat (popup = full rect parent):
## bagian papan yang terlihat tepat di tengah, X / isi / papan judul ikut papan.
## Papan gantung (lengkap) mulai dari tepi kiri layar (tepi kiri mockup di x = 0,
## ujung potongan dahan di luar layar); tingginya ikut papan seperti di mockup,
## dijepit supaya tidak keluar dari tepi atas di layar pendek.
func _layout() -> void:
	if _frame == null:
		return
	var area := size if size.x > 0.0 and size.y > 0.0 else get_viewport_rect().size
	_frame.position = area / 2.0 - screen_rect(BOARD_VISIBLE).get_center()
	if _sign != null:
		var y := _frame.position.y + screen_rect(SIGN_RECT).position.y
		y = maxf(y, SIGN_TOP_MARGIN - SIGN_OPAQUE.position.y * MOCKUP_SCALE)
		_sign.position = Vector2(SIGN_RECT.position.x * MOCKUP_SCALE, y)


## Versi lengkap: papan gantung (dahan + semak), posisinya diatur _layout().
func _build_sign() -> void:
	_sign = TextureRect.new()
	_sign.name = "Sign"
	_sign.texture = load(SIGN_PATH) as Texture2D
	_sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sign.stretch_mode = TextureRect.STRETCH_SCALE
	_sign.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE  # klik diperiksa lewat alpha (Dim)
	_sign.size = SIGN_RECT.size * MOCKUP_SCALE
	_sign_image = _sign.texture.get_image() if _sign.texture != null else null
	add_child(_sign)
	_title = _build_title()
	_sign.add_child(_title)


## Versi ringkas: papan kayu kecil "Pengaturan" di tengah tepi atas papan isi.
## Kotaknya diambil dari gaya "normal" Button di theme (papan kayu, sama dengan
## banner nama biome), teks font judul.
func _build_title_plank() -> void:
	_title_plank = PanelContainer.new()
	_title_plank.name = "TitlePlank"
	_title_plank.mouse_filter = Control.MOUSE_FILTER_STOP  # bagian popup, klik tidak menutup
	var sb: StyleBox = UI.flat(UI.CREAM, 8)
	if theme != null and theme.has_stylebox(&"normal", &"Button"):
		sb = theme.get_stylebox(&"normal", &"Button").duplicate() as StyleBox
	sb.content_margin_left = PLANK_PAD_X
	sb.content_margin_right = PLANK_PAD_X
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	_title_plank.add_theme_stylebox_override("panel", sb)
	_title_plank.custom_minimum_size = Vector2(0, PLANK_HEIGHT)

	_title = Label.new()
	_title.name = "Title"
	_title.text = TITLE_TEXT
	_title.theme_type_variation = &"TitleLabel"
	_title.add_theme_font_size_override("font_size", PLANK_FONT_SIZE)
	if theme != null:
		_title.add_theme_color_override("font_color", theme.get_color(&"font_color", &"Button"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_plank.add_child(_title)
	_frame.add_child(_title_plank)
	_title_plank.reset_size()
	var board := screen_rect(BOARD_VISIBLE)  # tengah bagian papan yang terlihat
	_title_plank.position = Vector2(
		board.get_center().x - _title_plank.size.x / 2.0,
		board.position.y + PLANK_CENTER_Y - _title_plank.size.y / 2.0
	)


func _texture_rect(node_name: String, path: String, mockup: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.name = node_name
	t.texture = load(path) as Texture2D
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var r := screen_rect(mockup)
	t.position = r.position
	t.size = r.size
	return t


## Tulisan "Pengaturan" di muka papan nama (font judul Hey Comic).
func _build_title() -> Label:
	var l := Label.new()
	l.name = "Title"
	l.text = TITLE_TEXT
	l.theme_type_variation = &"TitleLabel"
	l.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	l.add_theme_color_override("font_color", TITLE_COLOR)
	l.add_theme_color_override("font_shadow_color", TITLE_SHADOW)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = SIGN_FACE.position * MOCKUP_SCALE
	l.size = SIGN_FACE.size * MOCKUP_SCALE
	return l


func _build_icon(kind: String) -> TextureButton:
	var icon := TextureButton.new()
	icon.name = "Icon_" + kind
	icon.ignore_texture_size = true
	icon.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var r := screen_rect(ICON_RECTS[kind])
	icon.position = r.position
	icon.size = r.size
	icon.set_meta(&"sfx", &"ui_toggle")
	# Disambung sebelum masuk tree, jadi jalan sebelum bunyi klik AudioManager:
	# bisu = tanpa bunyi, nyala lagi = bunyi terdengar.
	icon.pressed.connect(_on_icon_pressed.bind(kind))
	UI.add_hover_motion(icon)
	_icons[kind] = icon
	return icon


func _build_slider(kind: String) -> VolumeSlider:
	var s := VolumeSlider.new()
	s.name = "Slider_" + kind
	var r := screen_rect(SLIDER_RECTS[kind])
	s.position = r.position
	s.size = r.size
	s.value_changed.connect(_on_slider_changed.bind(kind))
	_sliders[kind] = s
	return s


## Tombol hijau berbingkai putih (bingkai: draw_frame_box).
func _build_green_button(text: String, mockup: Rect2, action: Callable) -> Button:
	var b := Button.new()
	b.name = text.replace(" ", "") + "Button"
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var r := screen_rect(mockup)
	b.position = r.position
	b.custom_minimum_size = r.size
	_clear_styles(b)
	b.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("font_shadow_color", BUTTON_TEXT_SHADOW)
	b.add_theme_constant_override("shadow_offset_x", 1)
	b.add_theme_constant_override("shadow_offset_y", 1)
	b.add_theme_constant_override("outline_size", 0)

	# Muka tombol digambar di belakang teks (show_behind_parent).
	var face := Control.new()
	face.name = "Face"
	face.show_behind_parent = true
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full_rect(face)
	face.draw.connect(func() -> void:
		var color := BUTTON_FACE
		match b.get_draw_mode():
			BaseButton.DRAW_HOVER:
				color = BUTTON_FACE_HOVER
			BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED:
				color = BUTTON_FACE_PRESSED
		draw_frame_box(face, Rect2(Vector2.ZERO, face.size), BUTTON_RADIUS, color, BUTTON_EDGE))
	b.add_child(face)
	for sig in [b.mouse_entered, b.mouse_exited, b.button_down, b.button_up]:
		sig.connect(face.queue_redraw)

	b.pressed.connect(action)
	UI.add_hover_motion(b)
	return b


## Tanpa kotak bawaan theme (papan kayu) supaya ukuran tombol = ukuran
## mockup. Versi *_mirrored (teks kanan-ke-kiri) ikut dikosongkan karena
## margin-nya tetap dihitung ke ukuran minimum tombol.
static func _clear_styles(b: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, empty)
		if state != "focus":
			b.add_theme_stylebox_override(state + "_mirrored", empty)


## Tombol X: gambar 28 px di tengah area klik CLOSE_HIT_SIZE.
func _build_close_button() -> Button:
	var r := screen_rect(CLOSE_RECT)
	var b := Button.new()
	b.name = "CloseButton"
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_clear_styles(b)
	var hit := Vector2(CLOSE_HIT_SIZE, CLOSE_HIT_SIZE)
	b.custom_minimum_size = hit
	b.size = hit
	b.position = r.get_center() - hit / 2.0

	var art := TextureRect.new()
	art.name = "Art"
	art.texture = load(CLOSE_PATH) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = r.size
	art.position = (hit - r.size) / 2.0
	b.add_child(art)

	b.pressed.connect(close)
	UI.add_hover_motion(b)
	return b


# ------------------------------------------------------------------ volume --

## Samakan slider dan ikon dengan volume tersimpan.
func _refresh() -> void:
	for kind in _sliders:
		var v := AudioManager.get_volume(kind)
		(_sliders[kind] as VolumeSlider).set_value(v)
		var icon := _icons[kind] as TextureButton
		icon.texture_normal = load(SOUND_ICONS[kind][0 if v > 0 else 1]) as Texture2D


func _on_slider_changed(value: int, kind: String) -> void:
	AudioManager.set_volume(kind, value)
	_refresh()
	# Contoh bunyi supaya pemain langsung mendengar volume efek yang baru.
	if kind == "sfx":
		AudioManager.play_sfx(&"ui_click")


func _on_icon_pressed(kind: String) -> void:
	AudioManager.toggle_mute(kind)
	_refresh()


# ------------------------------------------------------------------ tutup --

## Klik/ketuk di luar papan menutup popup. Bagian papan nama yang tidak
## transparan dihitung bagian popup.
func _on_dim_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if _on_sign(mb.global_position):
		return
	accept_event()
	close()


func _on_sign(global_pos: Vector2) -> bool:
	if _sign_image == null:
		return false
	var local := _sign.get_global_transform().affine_inverse() * global_pos
	if not Rect2(Vector2.ZERO, _sign.size).has_point(local):
		return false
	var px := Vector2i(local / _sign.size * Vector2(_sign_image.get_size()))
	px = px.clamp(Vector2i.ZERO, _sign_image.get_size() - Vector2i.ONE)
	return _sign_image.get_pixelv(px).a > ALPHA_HIT


static func is_close_event(event: InputEvent) -> bool:
	return event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")


## Esc / P menutup popup ini saja (menu Jeda di belakangnya tetap terbuka).
## Popup info di atasnya menangani tombolnya sendiri lebih dulu.
func _unhandled_input(event: InputEvent) -> void:
	if is_close_event(event):
		get_viewport().set_input_as_handled()
		close()


## Catat cara input terakhir (mouse / sentuh) untuk isi Cara Main; kalau
## berubah saat Cara Main terbuka, isinya ikut berganti.
func _input(event: InputEvent) -> void:
	if SpeechBubble.note_input(event) and info_open() and _info.name == "HowToPopup":
		_fill_howto(_info)


# ------------------------------------------------------------ popup info --

func _open_credits() -> void:
	if info_open():
		return
	_info = open_credits(self)


func _open_howto() -> void:
	if info_open():
		return
	_info = open_howto(self)


## Popup Cara Main bersama: dipakai tombol Cara Main di sini dan tutorial
## pertama kali masuk explore setelah New Game.
static func open_howto(parent: Node) -> InfoPopup:
	var popup := InfoPopup.create(parent, "CARA MAIN", HOWTO_WIDTH)
	popup.name = "HowToPopup"
	_fill_howto(popup)
	return popup


static func _fill_howto(popup: InfoPopup) -> void:
	popup.clear_body()
	var grid := GridContainer.new()
	grid.name = "Rows"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for row in (HOWTO_TOUCH if SpeechBubble.touch_mode else HOWTO_KEYBOARD):
		var key := UI.label(String(row[0]) + ":", INFO_TEXT_SIZE, UI.GOLD)
		key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(key)
		var text := UI.label(String(row[1]), INFO_TEXT_SIZE, UI.CREAM, HORIZONTAL_ALIGNMENT_LEFT, HOWTO_TEXT_WIDTH)
		grid.add_child(text)
	popup.body.add_child(grid)


## Popup KREDIT bersama: dipakai tombol Kredit di popup ini dan tombol KREDIT
## di menu utama, jadi teks kredit cukup diubah di sini.
static func open_credits(parent: Node) -> InfoPopup:
	var popup := InfoPopup.create(parent, "KREDIT", 420)
	popup.name = "CreditsPopup"
	popup.body.add_child(UI.label(
		"Rimbana - game edukasi hutan nusantara.",
		14, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 360
	))
	popup.body.add_child(UI.label(
		"Dibuat dengan Godot 4.",
		14, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER
	))
	popup.body.add_child(UI.label(
		"Font: Hey Comic (Khurasan) dan ZT Nature (Zelowtype).",
		12, Color(0.85, 0.9, 0.82, 0.8), HORIZONTAL_ALIGNMENT_CENTER
	))
	return popup


## Popup info sederhana (panel gelap, judul, isi, tombol Tutup). Tutup juga
## lewat Esc/P atau klik di luar panel.
class InfoPopup:
	extends Control

	signal closed

	var body: VBoxContainer
	var panel: PanelContainer
	var _closing := false

	static func create(parent: Node, title: String, width: float) -> InfoPopup:
		var p := InfoPopup.new()
		UI.full_rect(p)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dim := UI.dim(SettingsPopup.INFO_DIM)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		dim.gui_input.connect(p._on_dim_input)
		p.add_child(dim)

		p.panel = UI.panel_box(Vector2(width, 0))
		UI.center_control(p.panel)
		p.add_child(p.panel)
		var v := UI.vbox(10)
		p.panel.add_child(v)
		var t := UI.label(title, SettingsPopup.INFO_TITLE_FONT_SIZE, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
		t.theme_type_variation = &"TitleLabel"  # font judul (Hey Comic)
		t.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.06, 0.9))
		t.add_theme_constant_override("outline_size", 6)
		v.add_child(t)
		p.body = UI.vbox(10)
		v.add_child(p.body)
		var close_btn := UI.button("Tutup", 16)
		close_btn.name = "TutupButton"
		close_btn.pressed.connect(p.close)
		v.add_child(close_btn)
		parent.add_child(p)
		return p

	func clear_body() -> void:
		for c in body.get_children():
			body.remove_child(c)
			c.queue_free()
		# Panel menyusut lagi mengikuti isi baru.
		panel.reset_size.call_deferred()

	func close() -> void:
		if _closing:
			return
		_closing = true
		closed.emit()
		queue_free()

	func _on_dim_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			close()

	func _unhandled_input(event: InputEvent) -> void:
		if SettingsPopup.is_close_event(event):
			get_viewport().set_input_as_handled()
			close()
