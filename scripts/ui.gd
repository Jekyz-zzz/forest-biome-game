class_name UI
extends RefCounted
## Kumpulan pembuat elemen UI sederhana agar tampilan konsisten.

const CREAM := Color("f2ead8")
const GOLD := Color("f4c542")
const GREEN := Color("7ed957")
const DARK_GREEN := Color("2e5d33")
const RED := Color("e8a9a9")

const PANEL_BG := Color(0.07, 0.14, 0.09, 0.94)
const PANEL_BORDER := Color("4e7a3a")


# ------------------------------------------------------------------ font --

## Semua font game diatur di SATU tempat: assets/ui_theme.tres.
##   - font default (teks kecil/panjang, HUD, toast): ZT Nature Medium
##   - Button dan TitleLabel (judul, banner, label tombol pendek):
##     assets/fonts/font_judul.tres = Hey Comic + cadangan ZT Nature Black
##     untuk karakter yang tidak ada di Hey Comic (mis. 0 dan :)
##   - ButtonLong (tombol berteks panjang, mis. pilihan kuis): ZT Nature Medium
##   - BoldLabel (penekanan, angka papan hasil): ZT Nature Black
## Pakai theme_type_variation bila bisa. Fungsi di bawah untuk kasus yang
## butuh objek Font langsung; jangan menulis path font di script lain.
const THEME_PATH := "res://assets/ui_theme.tres"


## Font tebal untuk penekanan (dibaca dari variasi theme "BoldLabel").
static func bold_font() -> Font:
	var theme := load(THEME_PATH) as Theme
	return theme.get_font(&"font", &"BoldLabel") if theme != null else null


static func label(
	text: String,
	font_size: int,
	color: Color = CREAM,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	wrap_width: int = 0
) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	if wrap_width > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(wrap_width, 0)
	return l


static func title(text: String, font_size: int, color: Color = CREAM) -> Label:
	var l := label(text, font_size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.theme_type_variation = &"TitleLabel"  # font judul (Hey Comic), lihat ui_theme.tres
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.06, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	return l


## Tampilan tombol (warna, papan kayu, font Hey Comic) diatur di
## assets/ui_theme.tres. Di sini hanya ukuran font + efek hover membesar.
static func style_button(b: Button, font_size := 16) -> Button:
	b.add_theme_font_size_override("font_size", font_size)
	add_hover_motion(b)
	return b


# ---------------------------------------------------------- area sentuh --

## Sisi minimal area sentuh tombol (px desain 640x360). Lihat scripts/touch_hit.gd.
const TOUCH_MIN := 44.0
const TOUCH_HIT_SCRIPT := preload("res://scripts/touch_hit.gd")


## Perluas area sentuh tombol kecil menjadi minimal min_side x min_side (gambar
## tidak berubah). Tombol yang sudah punya script lain dibiarkan (return false).
static func ensure_touch_hit(b: BaseButton, min_side := TOUCH_MIN) -> bool:
	if b.get_script() == null:
		b.set_script(TOUCH_HIT_SCRIPT)
	elif b.get_script() != TOUCH_HIT_SCRIPT:
		return false
	b.set(&"min_side", min_side)
	return true


## Kotak area sentuh tombol dalam koordinat layar (tanpa skala hover); tombol
## tanpa touch_hit.gd = kotak tombol itu sendiri. Dipakai alat tes.
static func touch_rect(b: Control) -> Rect2:
	var local := Rect2(Vector2.ZERO, b.size)
	if b.has_method(&"touch_rect"):
		local = b.call(&"touch_rect")
	var xf := b.get_global_transform_with_canvas()
	var out := Rect2(xf * local.position, Vector2.ZERO)
	for corner in [Vector2(local.end.x, local.position.y), local.end,
			Vector2(local.position.x, local.end.y)]:
		out = out.expand(xf * corner)
	return out


## Ukuran area sentuh tombol (sisi kotak lokal x skala, tanpa rotasi). Dipakai
## alat tes untuk syarat UI.TOUCH_MIN; tombol miring tetap diukur sisinya.
static func touch_size(b: Control) -> Vector2:
	var local := Rect2(Vector2.ZERO, b.size)
	if b.has_method(&"touch_rect"):
		local = b.call(&"touch_rect")
	return local.size * b.get_global_transform_with_canvas().get_scale().abs()


# ------------------------------------------------------------ efek hover --

## Batas pembesaran saat hover: maksimal 6% dan maksimal ~6 px per sisi,
## supaya tombol lebar (mis. pilihan kuis) tidak menutupi tetangganya.
const HOVER_MAX_SCALE := 1.06
const HOVER_MAX_GROW_PX := 6.0
const HOVER_TIME := 0.12


## Tombol membesar halus dari tengah saat hover. Hanya mengubah `scale`
## (visual), bukan ukuran/posisi, jadi layout container tidak bergeser.
static func add_hover_motion(b: BaseButton) -> void:
	if b.has_meta(&"ui_hover_motion"):
		return
	b.set_meta(&"ui_hover_motion", true)
	# Semua tombol yang memakai efek hover juga mendapat area sentuh minimal.
	ensure_touch_hit(b)
	b.mouse_entered.connect(func() -> void: _hover_to(b, true))
	b.mouse_exited.connect(func() -> void: _hover_to(b, false))
	# Pivot selalu di tengah. Container me-reset scale saat menata ulang,
	# jadi scale hover dipasang lagi sesudahnya.
	b.resized.connect(func() -> void: (func() -> void: _sync_hover(b)).call_deferred())
	# Tombol yang di-disable saat masih di-hover (mis. pilihan kuis) mengecil lagi.
	b.draw.connect(func() -> void:
		if b.disabled and b.scale != Vector2.ONE:
			_hover_to(b, false))
	_sync_hover(b)


static func _hover_scale(b: BaseButton) -> Vector2:
	var longest := maxf(maxf(b.size.x, b.size.y), 1.0)
	var s := minf(HOVER_MAX_SCALE, 1.0 + 2.0 * HOVER_MAX_GROW_PX / longest)
	return Vector2(s, s)


static func _hover_to(b: BaseButton, on: bool) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	b.pivot_offset = b.size / 2.0
	var target := _hover_scale(b) if on and not b.disabled else Vector2.ONE
	if b.has_meta(&"ui_hover_tween"):
		var old := b.get_meta(&"ui_hover_tween") as Tween
		if old != null and old.is_valid():
			old.kill()
	var tw := b.create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", target, HOVER_TIME)
	b.set_meta(&"ui_hover_tween", tw)


static func _sync_hover(b: BaseButton) -> void:
	if not is_instance_valid(b):
		return
	b.pivot_offset = b.size / 2.0
	if b.is_hovered() and not b.disabled:
		b.scale = _hover_scale(b)


static func button(text: String, font_size := 16, min_size := Vector2(140, 40)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	return style_button(b, font_size)


## Tombol gambar persegi berukuran side x side (gambar mengisi kotak, rasio
## dijaga): membesar halus saat hover (sama seperti tombol papan kayu) dan
## sedikit gelap saat ditekan. Dipakai tombol papan hasil (ResultBoard) dan ikon
## Ulangi di HUD. Suara klik dipasang otomatis oleh AudioManager.
static func image_button(texture: Texture2D, side: float, tip := "") -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = texture
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	# Gambar beresolusi tinggi diperkecil: filter halus (bawaan proyek Nearest).
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.size = Vector2(side, side)
	b.tooltip_text = tip
	b.button_down.connect(func() -> void: b.modulate = Color(0.85, 0.85, 0.85))
	b.button_up.connect(func() -> void: b.modulate = Color.WHITE)
	add_hover_motion(b)
	return b


static func flat(bg: Color, radius := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(12)
	return sb


static func panel_box(min_size := Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	if min_size != Vector2.ZERO:
		p.custom_minimum_size = min_size
	var sb := flat(PANEL_BG, 14)
	sb.set_border_width_all(3)
	sb.border_color = PANEL_BORDER
	p.add_theme_stylebox_override("panel", sb)
	return p


static func vbox(spacing := 10) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", spacing)
	return c


static func hbox(spacing := 10) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.add_theme_constant_override("separation", spacing)
	return c


## Pasang anchor tengah + arah tumbuh dua sisi, supaya kontrol
## selalu terpusat otomatis setelah ukurannya berubah.
static func center_control(ctrl: Control) -> Control:
	ctrl.anchor_left = 0.5
	ctrl.anchor_right = 0.5
	ctrl.anchor_top = 0.5
	ctrl.anchor_bottom = 0.5
	ctrl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ctrl.grow_vertical = Control.GROW_DIRECTION_BOTH
	return ctrl


static func full_rect(ctrl: Control) -> Control:
	ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return ctrl


## Latar gelap semi-transparan untuk popup (memblokir klik di belakangnya).
static func dim(color := Color(0, 0, 0, 0.6)) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	full_rect(c)
	return c


static func circle_points(radius: float, point_count := 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in point_count:
		var ang := TAU * float(i) / float(point_count)
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	return pts


static func circle(radius := 10.0, color := GOLD) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = circle_points(radius)
	p.color = color
	return p


static func star_points(radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var ang := TAU * float(i) / 10.0 - PI / 2.0
		var r := radius if i % 2 == 0 else radius * 0.45
		pts.append(Vector2(cos(ang), sin(ang)) * r)
	return pts


## Gambar rating bintang (1-3). Catatan nama file dari desain:
## star_3.png berisi 1 emas (tengah) + 2 abu-abu, star_2.png berisi 2 emas
## (kiri+kanan) + 1 abu-abu. stars_3_gold.png = gabungan keduanya (3 emas).
const STAR_RATING_TEXTURES := {
	1: "res://assets/ui/icons/star_3.png",
	2: "res://assets/ui/icons/star_2.png",
	3: "res://assets/ui/icons/stars_3_gold.png",
}


## Wadah berukuran tetap berisi gambar bintang (child "Stars").
## Animasikan child "Stars" (scale), bukan wadahnya: container me-reset scale.
static func star_rating(count: int, height := 60.0) -> Control:
	var tex := load(STAR_RATING_TEXTURES[clampi(count, 1, 3)]) as Texture2D
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(height * tex.get_width() / tex.get_height(), height)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := TextureRect.new()
	r.name = "Stars"
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = holder.custom_minimum_size
	r.pivot_offset = r.size / 2.0
	holder.add_child(r)
	return holder


static func star(radius := 12.0, color := GOLD) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = star_points(radius)
	p.color = color
	return p


static func checkmark(scale := 1.0, color := GREEN) -> Line2D:
	var l := Line2D.new()
	l.points = PackedVector2Array([
		Vector2(-8, 2) * scale,
		Vector2(-2, 8) * scale,
		Vector2(10, -8) * scale,
	])
	l.width = 5.0 * scale
	l.default_color = color
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	return l
