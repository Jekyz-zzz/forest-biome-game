class_name TouchControls
extends Control
## Tombol sentuh explore untuk HP: panah kiri / kanan (kiri bawah), Lompat
## (kanan bawah), dan Lanjut / Lewati gelembung bicara (kiri tombol Lompat,
## hanya saat gelembung punya sesuatu untuk dilanjutkan).
##
## Tombol jalan dan Lompat menekan aksi input yang sama dengan keyboard
## (move_left, move_right, jump) lewat Input.action_press, jadi player.gd tidak
## perlu tahu asal input. Multitouch: tiap jari dicatat lewat indeksnya, jadi
## bisa jalan sambil lompat; jari yang digeser dari satu panah ke panah lain
## ikut berpindah arah. Tombol bisa ditahan (jalan terus selama ditekan).
##
## Respons harus sama dengan keyboard (diukur tools/test_sentuh --only=respons):
## action_press / action_release dipanggil langsung di _input saat jari turun /
## naik, tanpa debounce, jeda, atau menunggu animasi. Satu-satunya pengecualian:
## jari yang turun DAN naik sebelum ada langkah fisika dilepas di langkah fisika
## berikutnya (Binar tetap melangkah satu frame; keyboard di kasus itu diam).
## Zona sentuh jauh lebih besar dari gambar (ZONE_*), dan jari yang bergeser
## masuk ke panah dari luar ikut menekan.
##
## Tampil hanya bila input terakhir sentuhan (SpeechBubble.touch_mode) dan
## scene mengizinkan (set_enabled, mis. tidak ada menu Jeda / popup). Semua aksi
## dilepas saat tombol disembunyikan, saat jendela kehilangan fokus, dan saat
## keluar scene.
##
## Dipakai explore.gd:
##   touch = TouchControls.new(); hud.add_child(touch)
##   touch.interact_pressed.connect(...)       # tombol Lanjut
##   tiap frame: touch.set_enabled(bool), touch.set_next_action(int),
##               touch.set_avoid_rect(kotak_layar_Binar)

## Tombol Lanjut / Lewati ditekan (explore memanggil SpeechBubble.advance()).
signal interact_pressed

enum Kind { LEFT, RIGHT, JUMP, INTERACT }

## Ukuran tombol (px desain 640x360). Layar diperbesar min(lebar/640,
## tinggi/360) kali; di HP mendatar tinggi ±330-412 dp, jadi 56 px desain =
## ±51-64 dp (di atas batas nyaman 44-48 dp walau ada bilah browser).
const BUTTON_SIZE := Vector2(56, 56)
const INTERACT_SIZE := Vector2(76, 56)
## Jarak tepi layar (sudut membulat dan area gestur HP) dan antartombol.
const MARGIN_SIDE := 18.0
const MARGIN_BOTTOM := 14.0
const GAP := 12.0
## Area sentuh jauh lebih besar dari gambar, supaya jari yang meleset saat
## menekan cepat berulang-ulang tetap kena: dari ZONE_TOP ke tepi bawah layar,
## panah kiri dari tepi kiri layar, batas antartombol tepat di tengah celah
## (tidak ada celah mati), panah kanan sampai ZONE_SIDE px di kanan gambarnya,
## Lompat sampai tepi kanan layar. Gelembung bicara selalu di atas kepala
## Binar (y <= ±222), jadi zona ini tidak pernah menimpanya.
const ZONE_TOP := 262.0
const ZONE_SIDE := 24.0

const SCREEN := Vector2(640, 360)

## Gaya kayu/krem (sama dengan gelembung bicara dan tombol papan kayu).
const FACE := Color("f6e7c1")
const FACE_PRESSED := Color("dcb877")
const EDGE := Color(0.4314, 0.2706, 0.1255, 1)
const INK := Color(0.2902, 0.1647, 0.0627, 1)
const RADIUS := 14
const BORDER := 3
## Alpha tombol: biasa, ditekan, dan saat menimpa Binar (tetap bisa ditekan).
const ALPHA_IDLE := 0.72
const ALPHA_PRESSED := 0.95
const ALPHA_OVER_PLAYER := 0.3
const FADE_SPEED := 6.0
const LABEL_SIZE := 12

const LABEL_JUMP := "Lompat"
const LABEL_NEXT := "Lanjut"
const LABEL_SKIP := "Lewati"

var _pads: Array[Pad] = []
var _pad_left: Pad
var _pad_right: Pad
var _pad_jump: Pad
var _pad_interact: Pad
## indeks jari -> Pad yang sedang ditekan jari itu.
var _touches := {}
var _enabled := false
var _avoid := Rect2()
var _next_action := 0


func _init() -> void:
	name = "TouchControls"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = SCREEN
	var y := SCREEN.y - MARGIN_BOTTOM - BUTTON_SIZE.y
	_pad_left = _add_pad(Kind.LEFT, Rect2(Vector2(MARGIN_SIDE, y), BUTTON_SIZE))
	_pad_right = _add_pad(Kind.RIGHT, Rect2(
		Vector2(MARGIN_SIDE + BUTTON_SIZE.x + GAP, y), BUTTON_SIZE))
	var jump_x := SCREEN.x - MARGIN_SIDE - BUTTON_SIZE.x
	_pad_jump = _add_pad(Kind.JUMP, Rect2(Vector2(jump_x, y), BUTTON_SIZE))
	_pad_interact = _add_pad(Kind.INTERACT, Rect2(
		Vector2(jump_x - GAP - INTERACT_SIZE.x, SCREEN.y - MARGIN_BOTTOM - INTERACT_SIZE.y),
		INTERACT_SIZE))
	_pad_interact.visible = false
	_set_zones()
	visible = false
	# Fisika tombol ini berjalan SETELAH Binar (player.gd) di tiap langkah,
	# untuk pelepasan tertunda (lihat _physics_process).
	process_physics_priority = 100


## Zona sentuh tiap tombol (lihat ZONE_*).
func _set_zones() -> void:
	var l := Rect2(_pad_left.position, _pad_left.size)
	var r := Rect2(_pad_right.position, _pad_right.size)
	var j := Rect2(_pad_jump.position, _pad_jump.size)
	var it := Rect2(_pad_interact.position, _pad_interact.size)
	var mid_lr := (l.end.x + r.position.x) * 0.5
	var mid_ij := (it.end.x + j.position.x) * 0.5
	var h := SCREEN.y - ZONE_TOP
	_pad_left.zone = Rect2(0.0, ZONE_TOP, mid_lr, h)
	_pad_right.zone = Rect2(mid_lr, ZONE_TOP, r.end.x + ZONE_SIDE - mid_lr, h)
	# Lompat: sampai tengah celah dengan tombol Lanjut bila Lanjut tampil,
	# selain itu ZONE_SIDE px di kiri gambarnya.
	var jump_left := mid_ij if _pad_interact.visible else j.position.x - ZONE_SIDE
	_pad_jump.zone = Rect2(jump_left, ZONE_TOP, SCREEN.x - jump_left, h)
	_pad_interact.zone = Rect2(it.position.x - ZONE_SIDE, ZONE_TOP,
		mid_ij - (it.position.x - ZONE_SIDE), h)


func _add_pad(kind: Kind, rect: Rect2) -> Pad:
	var p := Pad.new()
	p.kind = kind
	p.name = ["Left", "Right", "Jump", "Interact"][kind]
	p.position = rect.position
	p.size = rect.size
	add_child(p)
	_pads.append(p)
	return p


# ------------------------------------------------------------------ publik --

## Scene mengizinkan tombol tampil (mis. false selama menu Jeda / popup).
func set_enabled(on: bool) -> void:
	_enabled = on
	_refresh_visible()


## Keadaan tombol Lanjut: SpeechBubble.NextAction (NONE = sembunyi).
func set_next_action(action: int) -> void:
	if action == _next_action:
		return
	_next_action = action
	_pad_interact.label = LABEL_SKIP if action == SpeechBubble.NextAction.SKIP else LABEL_NEXT
	_pad_interact.visible = action != SpeechBubble.NextAction.NONE
	_pad_interact.queue_redraw()
	_set_zones()
	if not _pad_interact.visible:
		_release_pad(_pad_interact)


## Kotak layar Binar: tombol yang menimpanya dibuat transparan (tetap aktif).
func set_avoid_rect(rect: Rect2) -> void:
	_avoid = rect


## Tombol per jenis (dipakai alat tes): "left", "right", "jump", "interact".
func pad(kind_name: String) -> Control:
	match kind_name:
		"left": return _pad_left
		"right": return _pad_right
		"jump": return _pad_jump
		"interact": return _pad_interact
	return null


## Kotak area sentuh tombol (koordinat layar).
func pad_hit_rect(p: Control) -> Rect2:
	return (p as Pad).zone


func is_shown() -> bool:
	return visible


## Lepas semua tombol (aksi input dilepas).
func release_all() -> void:
	for p in _pads:
		_release_pad(p)
	_touches.clear()


# ----------------------------------------------------------------- proses --

## Pelepasan tertunda: jari yang menekan dan melepas sebelum ada satu pun
## langkah fisika (ketukan sangat cepat saat fps turun, mis. HP 30 fps = dua
## langkah fisika per frame) tetap dilihat Binar selama satu langkah. Berjalan
## setelah player.gd (process_physics_priority), jadi Binar sudah membaca
## aksinya di langkah ini. Tekanan biasa dilepas langsung di _input.
func _physics_process(_delta: float) -> void:
	for p in _pads:
		if p.release_pending:
			p.release_pending = false
			if p.held == 0:
				_release_action(p)
		p.seen = true


func _process(delta: float) -> void:
	for p in _pads:
		var target := ALPHA_PRESSED if p.held > 0 else ALPHA_IDLE
		if _avoid.has_area() and _avoid.intersects(Rect2(p.position, p.size)):
			target = ALPHA_OVER_PLAYER
		p.modulate.a = move_toward(p.modulate.a, target, FADE_SPEED * delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, \
		NOTIFICATION_EXIT_TREE:
			release_all()


func _refresh_visible() -> void:
	var on := _enabled and SpeechBubble.touch_mode
	if on == visible:
		return
	visible = on
	if not on:
		release_all()
	else:
		for p in _pads:
			p.modulate.a = ALPHA_IDLE


func _input(event: InputEvent) -> void:
	if SpeechBubble.note_input(event):
		_refresh_visible()
	if not visible:
		return
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			# Indeks yang masih tercatat (lepasnya terlewat): lepas dulu.
			if _touches.has(touch.index):
				var stale: Pad = _touches[touch.index]
				_touches.erase(touch.index)
				_release_pad_once(stale)
			var p := _pad_at(touch.position)
			if p != null:
				_touches[touch.index] = p
				_press_pad(p)
				get_viewport().set_input_as_handled()
		elif _touches.has(touch.index):
			var held: Pad = _touches[touch.index]
			_touches.erase(touch.index)
			_release_pad_once(held)
			get_viewport().set_input_as_handled()
		return
	var drag := event as InputEventScreenDrag
	if drag != null and not _touches.has(drag.index):
		# Jari yang menyentuh di luar tombol lalu bergeser masuk ke panah:
		# langsung jalan (seperti jari yang "menggelinding" ke tombol).
		var entered := _pad_at(drag.position)
		if entered != null and _is_move(entered):
			_touches[drag.index] = entered
			_press_pad(entered)
			get_viewport().set_input_as_handled()
		return
	if drag != null and _touches.has(drag.index):
		# Jari bergeser ke panah lain: pindah arah. Keluar dari semua tombol:
		# tetap ditahan (lebih ramah untuk jari yang sedikit melenceng).
		var held: Pad = _touches[drag.index]
		var now := _pad_at(drag.position)
		if now != null and now != held and _is_move(now) and _is_move(held):
			_touches[drag.index] = now
			_release_pad_once(held)
			_press_pad(now)
		get_viewport().set_input_as_handled()


func _is_move(p: Pad) -> bool:
	return p.kind == Kind.LEFT or p.kind == Kind.RIGHT


func _pad_at(screen_pos: Vector2) -> Pad:
	var local := get_global_transform_with_canvas().affine_inverse() * screen_pos
	# Tombol paling atas (terakhir) didahulukan.
	for i in range(_pads.size() - 1, -1, -1):
		var p := _pads[i]
		if p.visible and pad_hit_rect(p).has_point(local):
			return p
	return null


func _press_pad(p: Pad) -> void:
	p.held += 1
	p.queue_redraw()
	if p.held > 1:
		return
	p.release_pending = false
	p.seen = false
	match p.kind:
		Kind.LEFT:
			Input.action_press(&"move_left")
		Kind.RIGHT:
			Input.action_press(&"move_right")
		Kind.JUMP:
			Input.action_press(&"jump")
		Kind.INTERACT:
			interact_pressed.emit()


## Satu jari melepas tombol; aksi baru dilepas bila tidak ada jari lain.
func _release_pad_once(p: Pad) -> void:
	p.held = maxi(0, p.held - 1)
	p.queue_redraw()
	if p.held == 0:
		if p.seen:
			_release_action(p)
		else:
			p.release_pending = true


func _release_pad(p: Pad) -> void:
	var was := p.held
	p.held = 0
	p.queue_redraw()
	if was > 0 or p.release_pending:
		_release_action(p)
	p.release_pending = false
	for idx in _touches.keys():
		if _touches[idx] == p:
			_touches.erase(idx)


func _release_action(p: Pad) -> void:
	match p.kind:
		Kind.LEFT:
			Input.action_release(&"move_left")
		Kind.RIGHT:
			Input.action_release(&"move_right")
		Kind.JUMP:
			Input.action_release(&"jump")


# ------------------------------------------------------------------- Pad --

## Satu tombol: papan krem semi-transparan dengan simbol yang digambar kode
## (tidak bergantung glyph font). mouse_filter STOP supaya klik tiruan dari
## sentuhan tidak menembus ke UI lain di bawahnya.
class Pad extends Control:
	var kind := 0
	var held := 0
	var label := ""
	## Zona sentuh (koordinat layar), diisi TouchControls._set_zones().
	var zone := Rect2()
	## Sudah ada langkah fisika sejak tombol ditekan.
	var seen := true
	## Jari sudah diangkat sebelum langkah fisika pertama: lepas di langkah berikut.
	var release_pending := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE

	func _ready() -> void:
		if kind == Kind.JUMP:
			label = LABEL_JUMP
		elif kind == Kind.INTERACT and label == "":
			label = LABEL_NEXT

	func _draw() -> void:
		var down := held > 0
		var r := Rect2(Vector2.ZERO, size)
		# Bayangan bawah (kesan timbul), hilang saat ditekan.
		var sb := StyleBoxFlat.new()
		sb.bg_color = FACE_PRESSED if down else FACE
		sb.border_color = EDGE
		sb.set_border_width_all(BORDER)
		sb.border_width_bottom = BORDER if down else BORDER + 2
		sb.set_corner_radius_all(RADIUS)
		draw_style_box(sb, r)
		var c := size * 0.5 + (Vector2(0, 1) if down else Vector2.ZERO)
		match kind:
			Kind.LEFT:
				_triangle(c, -1.0)
			Kind.RIGHT:
				_triangle(c, 1.0)
			Kind.JUMP:
				_chevron_up(c + Vector2(0, -7))
				_text(label, c + Vector2(0, 15))
			Kind.INTERACT:
				var w := _text_width(label)
				var arrow_w := 8.0
				var left := c.x - (w + 4.0 + arrow_w) * 0.5
				_text(label, Vector2(left + w * 0.5, c.y + 1))
				var ax := left + w + 4.0
				draw_colored_polygon(PackedVector2Array([
					Vector2(ax, c.y - 6), Vector2(ax + arrow_w, c.y), Vector2(ax, c.y + 6)
				]), INK)

	func _triangle(c: Vector2, dir: float) -> void:
		var w := 13.0
		var h := 16.0
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(w * dir, 0), c + Vector2(-w * dir, -h), c + Vector2(-w * dir, h)
		]), INK)

	func _chevron_up(c: Vector2) -> void:
		var pts := PackedVector2Array([
			c + Vector2(-12, 7), c + Vector2(0, -6), c + Vector2(12, 7)
		])
		draw_polyline(pts, INK, 5.0, true)

	func _font() -> Font:
		return get_theme_font(&"font", &"Button")

	func _text_width(t: String) -> float:
		return _font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x

	## Teks di tengah titik c (garis dasar dihitung dari tinggi font).
	func _text(t: String, c: Vector2) -> void:
		var f := _font()
		var w := _text_width(t)
		var base := c.y + (f.get_ascent(LABEL_SIZE) - f.get_descent(LABEL_SIZE)) * 0.5
		draw_string(f, Vector2(c.x - w * 0.5, base), t, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, INK)
