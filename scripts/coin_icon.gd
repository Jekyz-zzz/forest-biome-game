class_name CoinIcon
extends Control
## Ikon koin kecil untuk bar atas peta.
## Ganti gambar koin lewat `assets/ui/icons/coin.png` (rasio bebas, otomatis
## dipusatkan dan diskalakan agar muat di kotak 20x20).

const COIN_TEXTURE: Texture2D = preload("res://assets/ui/icons/coin.png")


func _ready() -> void:
	custom_minimum_size = Vector2(20, 20)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)


func _draw() -> void:
	if COIN_TEXTURE == null:
		return
	var tex_size := COIN_TEXTURE.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	var s: float = minf(size.x / tex_size.x, size.y / tex_size.y)
	var draw_size := tex_size * s
	var pos := (size - draw_size) * 0.5
	draw_texture_rect(COIN_TEXTURE, Rect2(pos, draw_size), false)
