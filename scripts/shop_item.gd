class_name ShopItem
extends TextureRect
## Barang di kios toko (node `Items/*` di scenes/shop.tscn). Bisa diklik/ketuk;
## area klik mengikuti bentuk gambar (piksel transparan diabaikan).
##
## Aman diubah di editor: posisi, ukuran, gambar (texture). Jaga stretch_mode
## "Keep Aspect Centered" supaya gambar tidak gepeng. JANGAN ubah `item_id`:
## harus sama dengan id di shop.gd (ITEMS) dan GameState.PURCHASE_LIMITS.
##
## Gerak (goyang/lompat) selalu relatif terhadap posisi istirahat `_rest_pos`
## dan tween lama di-kill dulu, jadi klik beruntun tidak menggeser barang.

signal clicked(item: ShopItem)
signal hover_changed(item: ShopItem, on: bool)

@export var item_id := ""

## Piksel dengan alpha di bawah ambang ini tidak bisa diklik.
const ALPHA_THRESHOLD := 0.1
const HOVER_SCALE := 1.05
const HOVER_TIME := 0.12
const SHAKE_PX := 4.0
const SHAKE_STEP := 0.04
const HOP_PX := 8.0
## Barang habis: gambar diredupkan (label "Habis" tidak ikut redup).
const SOLD_OUT_TINT := Color(0.5, 0.5, 0.5, 0.85)
const BADGE_BG := Color(0.32, 0.08, 0.06, 0.92)
const BADGE_BORDER := Color("f2ead8")

var sold_out := false
var _mask: BitMap
var _rest_pos := Vector2.ZERO
var _motion_tween: Tween
var _scale_tween: Tween
var _hovered := false
var _selected := false
var _badge: PanelContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rest_pos = position
	_build_mask()
	_build_badge()
	resized.connect(_on_resized)
	_on_resized()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _on_resized() -> void:
	# Membesar dari tengah bawah: barang seperti terangkat dari nampan/tanah.
	pivot_offset = Vector2(size.x * 0.5, size.y)
	_place_badge()


# ------------------------------------------------------------- area klik --

func _build_mask() -> void:
	if texture == null:
		return
	var img := texture.get_image()
	if img == null or img.is_empty():
		return  # tanpa gambar: seluruh kotak bisa diklik
	if img.is_compressed():
		img.decompress()
	_mask = BitMap.new()
	_mask.create_from_image_alpha(img, ALPHA_THRESHOLD)


## Kotak gambar yang benar-benar digambar (lokal), sesuai stretch_mode.
func _image_rect() -> Rect2:
	if texture == null:
		return Rect2(Vector2.ZERO, size)
	var ts := texture.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0 or stretch_mode == TextureRect.STRETCH_SCALE:
		return Rect2(Vector2.ZERO, size)
	var s := minf(size.x / ts.x, size.y / ts.y)
	var draw_size := ts * s
	var ofs := Vector2.ZERO
	if stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
		ofs = (size - draw_size) * 0.5
	return Rect2(ofs, draw_size)


func _has_point(point: Vector2) -> bool:
	var r := _image_rect()
	if not r.has_point(point):
		return false
	if _mask == null:
		return true
	var ms := Vector2(_mask.get_size())
	var p := ((point - r.position) / r.size * ms).floor()
	var cell := Vector2i(clampi(int(p.x), 0, int(ms.x) - 1), clampi(int(p.y), 0, int(ms.y) - 1))
	return _mask.get_bitv(cell)


## Kotak gambar di posisi istirahat, koordinat layar (tanpa efek hover/goyang).
## Dipakai toko untuk menaruh label/popup supaya tidak menutupi barang lain.
func rest_rect() -> Rect2:
	var parent_pos := Vector2.ZERO
	var parent := get_parent() as Control
	if parent != null:
		parent_pos = parent.global_position
	var r := _image_rect()
	return Rect2(parent_pos + _rest_pos + r.position, r.size)


# ------------------------------------------------------------------ input --

func _gui_input(event: InputEvent) -> void:
	# Sentuhan sudah ditiru jadi klik mouse (emulate_mouse_from_touch), jadi
	# cukup tangani klik supaya satu ketukan tidak terhitung dua kali.
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicked.emit(self)


func _on_mouse_entered() -> void:
	if SpeechBubble.touch_mode:
		return  # mode sentuh: tanpa efek sorot
	set_hovered(true)


func _on_mouse_exited() -> void:
	set_hovered(false)


func is_hovered() -> bool:
	return _hovered


func set_hovered(on: bool) -> void:
	if _hovered == on:
		return
	_hovered = on
	_update_scale()
	hover_changed.emit(self, on)


## Barang yang popup-nya sedang terbuka tetap sedikit membesar.
func set_selected(on: bool) -> void:
	if _selected == on:
		return
	_selected = on
	_update_scale()


func _update_scale() -> void:
	var target := Vector2.ONE * (HOVER_SCALE if _hovered or _selected else 1.0)
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	_scale_tween = create_tween()
	_scale_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_scale_tween.tween_property(self, "scale", target, HOVER_TIME)


# ------------------------------------------------------------------ gerak --

## Goyang kiri-kanan (koin kurang).
func shake() -> void:
	_stop_motion()
	_motion_tween = create_tween()
	for i in 3:
		_motion_tween.tween_property(self, "position", _rest_pos + Vector2(SHAKE_PX, 0), SHAKE_STEP)
		_motion_tween.tween_property(self, "position", _rest_pos - Vector2(SHAKE_PX, 0), SHAKE_STEP)
	_motion_tween.tween_callback(_stop_motion)


## Lompat kecil (beli berhasil).
func hop() -> void:
	_stop_motion()
	_motion_tween = create_tween()
	_motion_tween.tween_property(self, "position", _rest_pos - Vector2(0, HOP_PX), 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(self, "position", _rest_pos, 0.18) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_callback(_stop_motion)


## Hentikan gerak (bila ada) dan kembalikan barang tepat ke posisi istirahat.
func _stop_motion() -> void:
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
	_motion_tween = null
	position = _rest_pos


func is_at_rest() -> bool:
	return position == _rest_pos and (_motion_tween == null or not _motion_tween.is_valid())


# ------------------------------------------------------------------ habis --

func set_sold_out(on: bool) -> void:
	sold_out = on
	self_modulate = SOLD_OUT_TINT if on else Color.WHITE
	if _badge != null:
		_badge.visible = on
		_place_badge()


func _build_badge() -> void:
	_badge = PanelContainer.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UI.flat(BADGE_BG, 8)
	sb.border_color = BADGE_BORDER
	sb.set_border_width_all(1)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	_badge.add_theme_stylebox_override("panel", sb)
	var l := UI.label("Habis", 12, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	l.theme_type_variation = &"TitleLabel"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_child(l)
	_badge.visible = false
	add_child(_badge)


func _place_badge() -> void:
	if _badge == null:
		return
	_badge.reset_size()
	var r := _image_rect()
	_badge.position = (r.get_center() - _badge.size * 0.5).round()


## Kotak label "Habis" di layar (untuk tes tata letak).
func badge_rect() -> Rect2:
	if _badge == null or not _badge.visible:
		return Rect2()
	return _badge.get_global_rect()
