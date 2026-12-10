@tool
class_name GearIcon
extends Control
## Ikon tombol Pengaturan di peta (child dari TopBar/SettingButton).
##
## Kalau file ICON_PATH ada, gambar itu yang dipakai: dipusatkan dan rasionya
## dijaga, sama seperti ikon Shop. Cukup taruh file-nya, tanpa mengubah kode
## (buka Godot sekali supaya file ter-import).
## Kalau belum ada, digambar papan kayu + roda gigi dengan warna yang
## menyerupai ikon Shop.

const ICON_PATH := "res://assets/ui/buttons/btn_setting.png"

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
	if ResourceLoader.exists(ICON_PATH):
		_texture = load(ICON_PATH) as Texture2D
	resized.connect(queue_redraw)
	queue_redraw()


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


## Papan kayu persegi membulat + roda gigi krem.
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
	var pts := _gear_points(center, outer, outer * 0.74)
	# Bayangan + garis tepi gelap, lalu badan roda gigi.
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0, side * 0.035))
	draw_colored_polygon(shadow, Color(GEAR_EDGE, 0.55))
	draw_colored_polygon(pts, GEAR)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, GEAR_EDGE, maxf(1.2, side * 0.03), true)
	# Lubang tengah.
	draw_circle(center, outer * 0.34, BOARD, true, -1.0, true)
	draw_circle(center, outer * 0.34, GEAR_EDGE, false, maxf(1.2, side * 0.03), true)


func _gear_points(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var step := TAU / TEETH
	for i in TEETH:
		var a := step * i - PI / 2.0
		for spec in [[-0.30, inner], [-0.17, outer], [0.17, outer], [0.30, inner]]:
			var ang: float = a + step * float(spec[0])
			pts.append(center + Vector2(cos(ang), sin(ang)) * float(spec[1]))
	return pts
