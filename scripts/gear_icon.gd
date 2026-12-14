@tool
class_name GearIcon
extends Control
## Ikon tombol papan kayu di peta: roda gigi (TopBar/SettingButton/GearIcon)
## atau rumah (TopBar/MainMenuButton/HomeIcon), dipilih lewat `symbol`.
##
## Kalau file ikon untuk simbol itu ada (ICON_PATH / HOME_ICON_PATH), gambar itu
## yang dipakai: dipusatkan dan rasionya dijaga, sama seperti ikon Shop. Cukup
## taruh file-nya, tanpa mengubah kode (buka Godot sekali supaya ter-import).
## Kalau belum ada, digambar papan kayu + simbol krem dengan warna yang
## menyerupai ikon Shop. Papan, warna, garis tepi, dan bayangan sama untuk
## kedua simbol, jadi kedua tombol selalu serasi.

enum Symbol { GEAR, HOME }

const ICON_PATH := "res://assets/ui/buttons/btn_setting.png"
const HOME_ICON_PATH := "res://assets/ui/buttons/btn_main_menu.png"

@export var symbol: Symbol = Symbol.GEAR:
	set(value):
		symbol = value
		_load_texture()
		queue_redraw()

## Warna cadangan, diambil dari papan "SHOP" di btn_shop.png.
const BOARD := Color("d48a4c")
const BOARD_LIGHT := Color("e8a86c")
const BOARD_EDGE := Color("8a4a22")
const GEAR := Color("f8ead2")
const GEAR_EDGE := Color("6e3616")
const TEETH := 8

var _texture: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_texture()
	resized.connect(queue_redraw)
	queue_redraw()


func _load_texture() -> void:
	var path := HOME_ICON_PATH if symbol == Symbol.HOME else ICON_PATH
	_texture = load(path) as Texture2D if ResourceLoader.exists(path) else null


func _draw() -> void:
	if _texture != null:
		_draw_texture_fit()
	else:
		_draw_fallback()


## Gambar file ikon di tengah, rasio dijaga (seperti expand_icon tombol Shop).
func _draw_texture_fit() -> void:
	var tex_size := _texture.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	var s: float = minf(size.x / tex_size.x, size.y / tex_size.y)
	var draw_size := tex_size * s
	draw_texture_rect(_texture, Rect2((size - draw_size) * 0.5, draw_size), false)


## Papan kayu persegi membulat + roda gigi / rumah krem.
func _draw_fallback() -> void:
	var side := minf(size.x, size.y) * 0.9
	if side <= 4.0:
		return
	var rect := Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))

	var board := StyleBoxFlat.new()
	board.bg_color = BOARD
	board.border_color = BOARD_EDGE
	board.set_border_width_all(maxi(2, int(side * 0.07)))
	board.set_corner_radius_all(int(side * 0.2))
	board.anti_aliasing = true
	draw_style_box(board, rect)

	# Kilau tipis di bagian atas papan.
	var inset := side * 0.14
	draw_line(
		rect.position + Vector2(inset * 1.4, inset),
		rect.position + Vector2(side - inset * 1.4, inset),
		BOARD_LIGHT, maxf(1.5, side * 0.04), true
	)

	var center := rect.get_center() + Vector2(0, side * 0.03)
	var outer := side * 0.33
	var pts := _home_points(center, outer) if symbol == Symbol.HOME \
		else _gear_points(center, outer, outer * 0.74)
	# Bayangan + garis tepi gelap, lalu badan simbol.
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0, side * 0.035))
	draw_colored_polygon(shadow, Color(GEAR_EDGE, 0.55))
	draw_colored_polygon(pts, GEAR)
	var outline := pts.duplicate()
	outline.append(pts[0])
	var line_w := maxf(1.2, side * 0.03)
	draw_polyline(outline, GEAR_EDGE, line_w, true)
	if symbol == Symbol.HOME:
		# Pintu: warna papan dengan garis tepi, sama seperti lubang roda gigi.
		var door := PackedVector2Array([
			center + Vector2(-0.2, 0.88) * outer, center + Vector2(-0.2, 0.36) * outer,
			center + Vector2(0.2, 0.36) * outer, center + Vector2(0.2, 0.88) * outer])
		draw_colored_polygon(door, BOARD)
		var door_line := door.duplicate()
		door_line.append(door[0])
		draw_polyline(door_line, GEAR_EDGE, line_w, true)
	else:
		# Lubang tengah.
		draw_circle(center, outer * 0.34, BOARD, true, -1.0, true)
		draw_circle(center, outer * 0.34, GEAR_EDGE, false, line_w, true)


## Rumah: atap segitiga dengan sedikit tritisan + badan persegi, setinggi dan
## selebar roda gigi (radius `r`), titik tengah visual di `center`.
func _home_points(center: Vector2, r: float) -> PackedVector2Array:
	var spec := [
		Vector2(0.0, -0.98), Vector2(1.02, 0.0), Vector2(0.72, 0.0),
		Vector2(0.72, 0.88), Vector2(-0.72, 0.88), Vector2(-0.72, 0.0),
		Vector2(-1.02, 0.0)]
	var pts := PackedVector2Array()
	for v: Vector2 in spec:
		pts.append(center + v * r)
	return pts


func _gear_points(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var step := TAU / TEETH
	for i in TEETH:
		var a := step * i - PI / 2.0
		for spec in [[-0.30, inner], [-0.17, outer], [0.17, outer], [0.30, inner]]:
			var ang: float = a + step * float(spec[0])
			pts.append(center + Vector2(cos(ang), sin(ang)) * float(spec[1]))
	return pts
