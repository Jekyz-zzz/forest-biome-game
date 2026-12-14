class_name VolumeSlider
extends Control
## Slider volume 0-100 (langkah 10) untuk popup Pengaturan, dari aset Figma:
## jalur assets/ui/settings/slider_track.png dan isi slider_fill.png. Keduanya
## NinePatchRect (margin patch kiri/kanan = radius ujung, atas/bawah 0), jadi
## ujung membulat tidak ikut melar saat isi memanjang. Bayangan abu-abu seperti
## mockup = salinan jalur yang diwarnai abu dan digeser (PNG jalur tanpa bayangan).
##
## Ukuran bagian dalam piksel aset (= piksel mockup). Node gambar diperkecil
## lewat `scale` supaya tinggi jalur (200 px aset) = tinggi slider; isi berjarak
## FILL_INSET piksel aset (bilangan bulat) dari tepi luar jalur di keempat sisi.
##
## Supaya tebal coklat sama di semua sisi:
## - Ketiga NinePatchRect ada di dalam satu Node2D ("Art") yang membawa skala
##   aset, dengan posisi bilangan bulat dalam piksel aset. Godot membulatkan
##   posisi lokal setiap Control ke piksel bulat (gui/common/snap_controls_to_pixels);
##   bila jalur dan isi diposisikan langsung dalam px layar (pecahan), pembulatan
##   keduanya berbeda dan coklat atas/bawah bisa beda 1-2 px. Node2D tidak dibulatkan.
## - Tekstur diberi pinggiran transparan EDGE_PAD px saat dimuat (padded_texture),
##   jadi tepi poligon jatuh di bagian transparan dan tepi gambar dihaluskan
##   filter tekstur (bukan dipotong per piksel layar).
## - Bagian tengah isi (cahaya, 650 px) diperkecil sekali ke FILL_CENTER_PX saat
##   dimuat, jadi di nilai berapa pun isi hanya direntangkan. Bila dimampatkan
##   (nilai 10: 650 -> 66 px) GPU memakai mipmap yang sangat kecil dan tepi
##   atas/bawah isi ikut kabur.
##
## Klik / ketuk di mana saja pada jalur untuk langsung memilih nilai, atau
## tarik. Panah kiri/kanan menggeser 10 setelah slider diklik (fokus).
## Sentuhan sampai lewat event mouse tiruan (emulate_mouse_from_touch).

signal value_changed(value: int)

const STEP := 10

const TRACK_PATH := "res://assets/ui/settings/slider_track.png"
const FILL_PATH := "res://assets/ui/settings/slider_fill.png"
## Radius ujung (piksel aset) = margin patch kiri dan kanan.
const TRACK_RADIUS := 70
const FILL_RADIUS := 40
## Bingkai putih jalur (piksel aset); lubang coklat di dalamnya (radius 55).
const TRACK_FRAME := 14
## Jarak isi dari tepi luar jalur di keempat sisi (piksel aset): bingkai 14 +
## coklat 18. Isi setinggi 200 - 2 x 32 = 136 = tinggi slider_fill.png.
const FILL_INSET := 32
## Tinggi jalur bila gambarnya tidak termuat (piksel aset).
const TRACK_HEIGHT_FALLBACK := 200.0
## Pinggiran transparan di sekeliling tekstur (piksel aset).
const EDGE_PAD := 4
## Lebar bagian tengah isi setelah diperkecil (piksel aset); <= bagian tengah
## isi terpendek (nilai 10: 66 px). 40 + 64 + 40 + 2 x 4 = 152 (kelipatan 8,
## mipmap rata).
const FILL_CENTER_PX := 64

## Bayangan di kanan bawah jalur, piksel aset: (6, 9) = (1,05; 1,58) px layar
## (mockup 1 / 1,5 px), bilangan bulat supaya tidak dibulatkan.
const SHADOW_OFFSET_PX := Vector2(6, 9)
const SHADOW_COLOR := Color("b2b0af")
## Sedikit lebih terang saat disorot mouse.
const HOVER_TINT := Color(1.08, 1.08, 1.08)

var value := 100:
	set = set_value

var _art: Node2D
var _shadow: NinePatchRect
var _track: NinePatchRect
var _fill: NinePatchRect
var _dragging := false

## Tekstur berpinggiran per path (dibuat sekali, dipakai semua slider).
static var _padded := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_CLICK
	# Aset diperkecil: linear + mipmap (anak ikut filter ini).
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shadow = _patch("Shadow", TRACK_PATH, TRACK_RADIUS)
	_shadow.self_modulate = SHADOW_COLOR
	_track = _patch("Track", TRACK_PATH, TRACK_RADIUS)
	_fill = _patch("Fill", FILL_PATH, FILL_RADIUS, FILL_CENTER_PX)
	_art = Node2D.new()
	_art.name = "Art"
	add_child(_art)
	for n in [_shadow, _track, _fill]:
		_art.add_child(n)
	resized.connect(_layout)
	mouse_entered.connect(func() -> void: modulate = HOVER_TINT)
	mouse_exited.connect(func() -> void: modulate = Color.WHITE)
	_layout()


## Ubah nilai tanpa memancarkan value_changed (mis. saat ikon bisu ditekan).
func set_value(v: int) -> void:
	v = clampi(snappedi(v, STEP), 0, 100)
	if v == value:
		return
	value = v
	_update_fill()


# ---------------------------------------------------------------- ukuran --

## Piksel aset -> px layar (tinggi jalur = tinggi slider).
func asset_scale() -> float:
	var h := TRACK_HEIGHT_FALLBACK
	if _track != null and _track.texture != null:
		h = _track.texture.get_height() - 2 * EDGE_PAD
	return size.y / h


## Lubang coklat di dalam bingkai putih (koordinat lokal, px layar).
func track_rect() -> Rect2:
	return Rect2(Vector2.ZERO, size).grow(-TRACK_FRAME * asset_scale())


## Area isi saat nilai 100: jalur dikecilkan FILL_INSET di keempat sisi.
func fill_area() -> Rect2:
	return Rect2(Vector2.ZERO, size).grow(-FILL_INSET * asset_scale())


## Lebar isi (piksel aset, bilangan bulat) untuk nilai `v`: lebar minimum
## (2 x radius, kedua ujung membulat) + sisa x nilai. Nilai 0 = 0 (disembunyikan).
func fill_width_px(v: int) -> int:
	var k := asset_scale()
	if v <= 0 or k <= 0.0:
		return 0
	var full := size.x / k - 2.0 * FILL_INSET
	var min_w := 2.0 * FILL_RADIUS
	return roundi(min_w + (full - min_w) * clampi(v, 0, 100) / 100.0)


## Isi untuk nilai `v` (koordinat lokal, px layar).
func fill_rect_for(v: int) -> Rect2:
	var area := fill_area()
	return Rect2(area.position, Vector2(fill_width_px(v) * asset_scale(), area.size.y))


func fill_rect() -> Rect2:
	return fill_rect_for(value)


## Ujung kanan isi untuk nilai `v` (nilai 0 = ujung kiri area isi).
func end_x(v: int) -> float:
	return fill_rect_for(v).end.x


## NinePatchRect: margin kiri/kanan = radius ujung (+ pinggiran), atas/bawah
## = pinggiran saja (bagian gambar tidak melar tegak).
func _patch(node_name: String, path: String, radius: int, center_px := 0) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.name = node_name
	p.texture = padded_texture(path, radius, center_px)
	p.patch_margin_left = radius + EDGE_PAD
	p.patch_margin_right = radius + EDGE_PAD
	p.patch_margin_top = EDGE_PAD
	p.patch_margin_bottom = EDGE_PAD
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Gambar aset + pinggiran transparan EDGE_PAD (warna tepi diteruskan lewat
## fix_alpha_edges supaya tidak ada pinggir gelap), dengan mipmap. Bila
## `center_px` > 0, bagian di antara kedua ujung (selebar `radius`) diperkecil
## mendatar ke `center_px`.
static func padded_texture(path: String, radius := 0, center_px := 0) -> Texture2D:
	var key := "%s|%d|%d" % [path, radius, center_px]
	if _padded.has(key):
		return _padded[key]
	var src := load(path) as Texture2D
	if src == null:
		return null
	var img := src.get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	if center_px > 0 and img.get_width() > 2 * radius + center_px:
		var h := img.get_height()
		var mid := img.get_region(Rect2i(radius, 0, img.get_width() - 2 * radius, h))
		mid.resize(center_px, h, Image.INTERPOLATE_LANCZOS)
		var joined := Image.create(2 * radius + center_px, h, false, Image.FORMAT_RGBA8)
		joined.blit_rect(img, Rect2i(0, 0, radius, h), Vector2i.ZERO)
		joined.blit_rect(mid, Rect2i(Vector2i.ZERO, mid.get_size()), Vector2i(radius, 0))
		joined.blit_rect(img, Rect2i(img.get_width() - radius, 0, radius, h), Vector2i(radius + center_px, 0))
		img = joined
	var out := Image.create(img.get_width() + 2 * EDGE_PAD, img.get_height() + 2 * EDGE_PAD, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(EDGE_PAD, EDGE_PAD))
	out.fix_alpha_edges()
	out.generate_mipmaps()
	var tex := ImageTexture.create_from_image(out)
	_padded[key] = tex
	return tex


func _layout() -> void:
	var k := asset_scale()
	if _track == null or k <= 0.0:
		return
	# Semua ukuran di bawah dalam piksel aset (skala dibawa _art).
	_art.scale = Vector2(k, k)
	var pad := Vector2(EDGE_PAD, EDGE_PAD)
	var track_size := Vector2(roundf(size.x / k), roundf(size.y / k)) + 2.0 * pad
	for p in [_shadow, _track]:
		(p as NinePatchRect).size = track_size
	_shadow.position = SHADOW_OFFSET_PX - pad
	_track.position = -pad
	_fill.position = Vector2(FILL_INSET, FILL_INSET) - pad
	_update_fill()


func _update_fill() -> void:
	if _fill == null or asset_scale() <= 0.0:
		return
	var w := fill_width_px(value)
	_fill.visible = w > 0
	_fill.size = Vector2(
		maxi(w, 2 * FILL_RADIUS) + 2 * EDGE_PAD,
		roundf(size.y / asset_scale()) - 2.0 * FILL_INSET + 2 * EDGE_PAD
	)


# ----------------------------------------------------------------- input --

func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		_dragging = mb.pressed
		if mb.pressed:
			_pick(mb.position.x)
		accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm != null and _dragging:
		_pick(mm.position.x)
		accept_event()
		return
	if event.is_action_pressed("ui_left", true):
		_change(value - STEP)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		_change(value + STEP)
		accept_event()


## Nilai dari posisi x: langkah yang ujung isinya paling dekat (ujung kiri = 0).
func _pick(x: float) -> void:
	var best := 0
	for v in range(0, 101, STEP):
		if absf(end_x(v) - x) < absf(end_x(best) - x):
			best = v
	_change(best)


func _change(v: int) -> void:
	var before := value
	set_value(v)
	if value != before:
		value_changed.emit(value)
