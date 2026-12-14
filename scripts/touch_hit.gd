extends BaseButton
## Area sentuh tombol diperluas tanpa mengubah gambarnya: tombol yang lebih
## kecil dari min_side (px desain) tetap bisa disentuh di kotak min_side x
## min_side yang berpusat di tombol. Dipasang lewat UI.ensure_touch_hit()
## (otomatis untuk UI.button / UI.style_button / UI.image_button).
##
## Script ini sengaja `extends BaseButton` supaya bisa dipasang ke Button
## maupun TextureButton yang sudah ada. Hover ikut memakai area ini.
##
## Ukuran: layar desain 640x360 diperbesar min(lebar/640, tinggi/360) kali.
## Di HP Android mendatar tinggi layar ±330-412 dp, jadi 44 px desain = ±40-50 dp.

## Sisi minimal area sentuh (px desain, sebelum skala tombol).
var min_side := 44.0
## Geser area sentuh (px) setelah diperluas, mis. ke kiri supaya tidak masuk
## ke tombol tetangga yang rapat (ikon Ulangi di samping Jeda).
var hit_shift := Vector2.ZERO


## Kotak area sentuh dalam koordinat lokal tombol (dipakai juga alat tes).
func touch_rect() -> Rect2:
	var grow := Vector2(
		maxf(0.0, (min_side - size.x) * 0.5),
		maxf(0.0, (min_side - size.y) * 0.5)
	)
	return Rect2(-grow + hit_shift, size + grow * 2.0)


func _has_point(point: Vector2) -> bool:
	return touch_rect().has_point(point)
