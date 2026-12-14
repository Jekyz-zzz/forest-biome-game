@tool
class_name BiomeZone
extends Button
## Satu zona bioma di peta.
## Bisa digeser / diubah ukurannya langsung di editor Godot.
## Ganti gambar dengan mengisi properti "art" di Inspector,
## atau timpa tekstur node "Art" dengan gambarmu.
##
## Catatan: status "locked" di editor hanya untuk pratinjau.
## Saat game berjalan, status dihitung dari progres GameState.

@export var biome_id := "hujan"
@export var zone_title := "Hutan Hujan":
	set(value):
		zone_title = value
		_refresh()
@export var accent := Color("66bb6a"):
	set(value):
		accent = value
		_refresh()
## Kosongkan untuk memakai tekstur node Art / warna placeholder.
@export var art: Texture2D:
	set(value):
		art = value
		_refresh()
## Gambar khusus saat terkunci (gembok sudah ada di gambar).
## Kalau diisi, LockOverlay bawaan disembunyikan saat terkunci.
@export var locked_art: Texture2D:
	set(value):
		locked_art = value
		_refresh()
## Path gambar saat zona terbuka. Boleh menunjuk file yang belum ada:
## kalau tidak ditemukan, "art" yang dipakai (tanpa error).
@export_file("*.png", "*.svg", "*.webp") var unlocked_art_path := "":
	set(value):
		unlocked_art_path = value
		_refresh()
## Nama yang tampil kalau gambar terbuka (unlocked_art_path) belum ada,
## karena gambar placeholder tidak memuat tulisan nama zona.
@export var placeholder_title := "":
	set(value):
		placeholder_title = value
		_refresh()
## Pratinjau status terkunci di editor. Runtime tetap dihitung otomatis.
@export var locked := false:
	set(value):
		locked = value
		_refresh()

var saved := false
var completed := false

var _hovered := false
var _anim_tween: Tween
## Denyut ikon gembok saat zona terkunci diklik (dihentikan sebelum denyut baru).
var _lock_pulse_tween: Tween
var _base_modulate := Color.WHITE
var _tilt := 0.018


func _ready() -> void:
	flat = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pivot_offset = size / 2.0
	if biome_id == "sabana":
		_tilt = -0.018
	elif biome_id == "mangrove":
		_tilt = 0.014
	if not resized.is_connected(_layout_content):
		resized.connect(_layout_content)
	if not Engine.is_editor_hint():
		# Bayangan ikon keluar sedikit dari kotak tombol; tanpa ini terpotong.
		# Area klik tetap kotak tombol (clip hanya memengaruhi gambar).
		clip_contents = false
		mouse_entered.connect(_on_hover_changed.bind(true))
		mouse_exited.connect(_on_hover_changed.bind(false))
		button_down.connect(_on_button_down)
		button_up.connect(_on_button_up)
		pressed.connect(_on_pressed)
	_refresh()


func refresh_state(p_saved: bool, p_completed: bool, p_unlocked: bool) -> void:
	saved = p_saved
	completed = p_completed
	locked = not p_unlocked
	_refresh()


## Pilih gambar sesuai status: locked_art -> unlocked_art_path -> art.
func _current_art() -> Texture2D:
	if locked and locked_art != null:
		return locked_art
	if not locked and unlocked_art_path != "" and ResourceLoader.exists(unlocked_art_path):
		var tex := load(unlocked_art_path) as Texture2D
		if tex != null:
			return tex
	return art


func _refresh() -> void:
	var placeholder := get_node_or_null("Placeholder") as ColorRect
	var art_rect := get_node_or_null("Art") as TextureRect
	var title := get_node_or_null("Content/Title") as Label
	var status := get_node_or_null("Content/StatusRow/Status") as Label
	var lock := get_node_or_null("LockOverlay") as Control

	if placeholder != null:
		placeholder.color = accent.darkened(0.55)

	var use_locked_art := locked and locked_art != null
	if art_rect != null:
		var tex := _current_art()
		if tex != null:
			art_rect.texture = tex
		art_rect.visible = art_rect.texture != null
		art_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	if placeholder != null:
		placeholder.visible = art_rect == null or art_rect.texture == null

	if title != null:
		var shown_title := zone_title
		var using_fallback := unlocked_art_path != "" and _current_art() == art
		if placeholder_title != "" and using_fallback and not locked:
			shown_title = placeholder_title
		title.text = shown_title
		title.visible = shown_title != ""
	if lock != null:
		lock.visible = locked and not use_locked_art
	_base_modulate = Color(0.72, 0.72, 0.72) if locked and not use_locked_art else Color.WHITE
	modulate = _brighten(_base_modulate, 1.12) if _hovered else _base_modulate
	_layout_content.call_deferred()

	if status == null:
		return
	if locked:
		status.text = "Terkunci"
		status.add_theme_color_override("font_color", Color("cfd8c8"))
	elif completed:
		status.text = "Terselamatkan"
		status.add_theme_color_override("font_color", Color("bdf2a0"))
	elif saved:
		status.text = "Menunggu kuis"
		status.add_theme_color_override("font_color", Color("ffe9a8"))
	else:
		status.text = "Butuh penolong"
		status.add_theme_color_override("font_color", Color("d9e8c9"))


## Letakkan judul + status tepat di bawah gambar yang benar-benar
## tergambar (Art memakai "keep aspect centered", jadi tinggi gambar bisa
## lebih kecil dari kotaknya).
## Bila judul tampil (zone_title diisi), kotak gambar diperpendek setinggi
## judul + status, jadi zona tetap seukuran node-nya dan judul jatuh di tempat
## tulisan nama pada ikon lama (ikon baru tanpa tulisan). Tanpa judul, kotak
## gambar tetap menyisakan ART_BOTTOM_GAP untuk status (seperti semula).
const ART_BOTTOM_GAP := 16.0


func _layout_content() -> void:
	pivot_offset = size / 2.0
	var content := get_node_or_null("Content") as Control
	var art_rect := get_node_or_null("Art") as TextureRect
	var placeholder := get_node_or_null("Placeholder") as Control
	if content == null:
		return
	var title := get_node_or_null("Content/Title") as Control
	var gap := ART_BOTTOM_GAP
	if title != null and title.visible:
		gap = maxf(gap, content.get_combined_minimum_size().y)
	for box: Control in [art_rect, placeholder]:
		if box != null:
			box.offset_bottom = -gap
	var bottom := size.y
	if art_rect != null and art_rect.visible and art_rect.texture != null:
		var area := art_rect.size
		var tex_size := art_rect.texture.get_size()
		if tex_size.x > 0.0 and tex_size.y > 0.0:
			var s := minf(area.x / tex_size.x, area.y / tex_size.y)
			bottom = art_rect.position.y + (area.y + tex_size.y * s) / 2.0
	elif placeholder != null and placeholder.visible:
		bottom = placeholder.position.y + placeholder.size.y
	var h := content.get_combined_minimum_size().y
	content.set_anchors_preset(Control.PRESET_TOP_WIDE)
	content.offset_left = 0.0
	content.offset_right = 0.0
	content.offset_top = bottom
	content.offset_bottom = bottom + h
	_layout_shadow(art_rect, bottom)


# ------------------------------------------------------- bayangan ikon zona --

## Bayangan lembut supaya ikon (tanpa bingkai putih) terpisah dari tanah peta:
## siluet gambar yang diburamkan dan digeser ke bawah (node ArtShadow) plus
## elips bayangan tanah di bawah dasar gambar (node GroundShadow). Keduanya
## dibuat lewat kode di belakang Art, hanya saat game berjalan (tidak tersimpan
## di scene). Ukuran dalam px desain 640x360.
const SHADOW_SHADER := preload("res://assets/shaders/zone_shadow.gdshader")
const FADE_SHADER := preload("res://assets/shaders/fade_bottom.gdshader")
const SHADOW_COLOR := Color(0.18, 0.11, 0.04, 0.55)
const SHADOW_OFFSET := Vector2(0.8, 2.0)
const SHADOW_BLUR := 2.5
## Ruang ekstra di sekeliling gambar untuk bayangan (>= geser + buram).
const SHADOW_MARGIN := 6.0
const GROUND_SHADOW_COLOR := Color(0.16, 0.10, 0.03, 0.45)
const GROUND_SHADOW_HEIGHT := 9.0
## Lebar elips = pecahan lebar isi gambar (bagian tidak transparan).
const GROUND_SHADOW_WIDTH := 0.85
## Gambar yang isinya menyentuh tepi bawah kanvas (rumput terpotong lurus)
## dipudarkan sebanyak pecahan tinggi ini, bayangannya ikut.
const BOTTOM_FADE := 0.08

## Kotak isi gambar (alpha) per file, cadangan bila gambar tidak bisa dibaca
## dari GPU (get_image() di export web/HP tidak dijamin). Diukur dari PNG-nya;
## tools/screenshot_map.gd memastikan angka ini sama dengan gambar sebenarnya,
## jadi perbarui di sini bila gambar zona diganti.
const ART_USED_RECTS := {
	"zone_hujan.png": Rect2i(22, 13, 406, 407),
	"zone_sabana.png": Rect2i(0, 99, 541, 417),
	"zone_mangrove_locked.png": Rect2i(34, 26, 456, 415),
}

## Path tekstur -> Rect2i isi gambar, dihitung sekali.
static var _used_cache := {}


## Kotak isi gambar (bagian tidak transparan) dalam piksel sumber: dibaca dari
## gambarnya, lalu ART_USED_RECTS, lalu seluruh kanvas (tanpa pudar).
static func _art_used_rect(tex: Texture2D) -> Rect2i:
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_instance_id())
	if _used_cache.has(key):
		return _used_cache[key]
	var full := Rect2i(Vector2i.ZERO, Vector2i(tex.get_size()))
	var used: Rect2i = ART_USED_RECTS.get(tex.resource_path.get_file(), full)
	var img := tex.get_image()
	if img != null and not img.is_empty() and img.get_size() == full.size:
		if img.is_compressed():
			img.decompress()
		var r := img.get_used_rect()
		if r.size.x > 0 and r.size.y > 0:
			used = r
	_used_cache[key] = used
	return used


func _layout_shadow(art_rect: TextureRect, art_bottom: float) -> void:
	if Engine.is_editor_hint():
		return
	var shadow := get_node_or_null("ArtShadow") as TextureRect
	var ground := get_node_or_null("GroundShadow") as TextureRect
	var has_art := art_rect != null and art_rect.visible and art_rect.texture != null
	if not has_art:
		for n: CanvasItem in [shadow, ground]:
			if n != null:
				n.visible = false
		return
	var tex := art_rect.texture
	var tex_size := tex.get_size()
	var s := minf(art_rect.size.x / tex_size.x, art_rect.size.y / tex_size.y)
	if s <= 0.0:
		return
	var drawn := Rect2(art_rect.position + (art_rect.size - tex_size * s) / 2.0, tex_size * s)
	var used := _art_used_rect(tex)
	var fade := BOTTOM_FADE if used.end.y >= int(tex_size.y) else 0.0

	var fade_mat := art_rect.material as ShaderMaterial
	if fade_mat == null or fade_mat.shader != FADE_SHADER:
		fade_mat = ShaderMaterial.new()
		fade_mat.shader = FADE_SHADER
		art_rect.material = fade_mat
	fade_mat.set_shader_parameter("bottom_fade", fade)

	if shadow == null:
		shadow = TextureRect.new()
		shadow.name = "ArtShadow"
		shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shadow.stretch_mode = TextureRect.STRETCH_SCALE
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var mat := ShaderMaterial.new()
		mat.shader = SHADOW_SHADER
		shadow.material = mat
		add_child(shadow)
	if ground == null:
		ground = TextureRect.new()
		ground.name = "GroundShadow"
		ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ground.stretch_mode = TextureRect.STRETCH_SCALE
		ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ground.texture = _ground_shadow_texture()
		add_child(ground)
	# Urutan gambar: elips tanah, bayangan siluet, lalu Placeholder (tersembunyi
	# bila ada gambar) dan Art di atasnya. Dipindah ke depan daftar anak supaya
	# urutannya sama walau layout dihitung berulang.
	move_child(shadow, 0)
	move_child(ground, 0)

	# Kotak bayangan = gambar + SHADOW_MARGIN di tiap sisi, kecuali bawahnya
	# berhenti di atas judul/status (art_bottom) supaya tidak menimpa teks.
	var margin := Vector2(SHADOW_MARGIN, SHADOW_MARGIN)
	var margin_end := Vector2(SHADOW_MARGIN, clampf(art_bottom - drawn.end.y, 0.0, SHADOW_MARGIN))
	shadow.texture = tex
	shadow.visible = true
	shadow.position = drawn.position - margin
	shadow.size = drawn.size + margin + margin_end
	var sm := shadow.material as ShaderMaterial
	sm.set_shader_parameter("pad_start", margin / drawn.size)
	sm.set_shader_parameter("pad_end", margin_end / drawn.size)
	sm.set_shader_parameter("offset", SHADOW_OFFSET / drawn.size)
	sm.set_shader_parameter("radius", Vector2(SHADOW_BLUR, SHADOW_BLUR) / drawn.size)
	sm.set_shader_parameter("tint", SHADOW_COLOR)
	sm.set_shader_parameter("bottom_fade", fade)

	# Elips di dasar isi gambar, tidak turun melewati judul/status
	# (art_bottom = atas Content).
	var base_y := drawn.position.y + used.end.y * s
	var w := used.size.x * s * GROUND_SHADOW_WIDTH
	var cx := drawn.position.x + (used.position.x + used.size.x * 0.5) * s
	var top := base_y - GROUND_SHADOW_HEIGHT * 0.55
	var bottom_limit := minf(top + GROUND_SHADOW_HEIGHT, art_bottom)
	ground.visible = true
	ground.position = Vector2(cx - w / 2.0, top)
	ground.size = Vector2(w, maxf(bottom_limit - top, 0.0))


static var _ground_tex: GradientTexture2D


## Elips lembut: gradasi radial (tanpa shader), meregang mengikuti kotaknya.
static func _ground_shadow_texture() -> GradientTexture2D:
	if _ground_tex != null:
		return _ground_tex
	var g := Gradient.new()
	g.set_color(0, GROUND_SHADOW_COLOR)
	g.set_color(1, Color(GROUND_SHADOW_COLOR, 0.0))
	g.add_point(0.35, GROUND_SHADOW_COLOR)
	_ground_tex = GradientTexture2D.new()
	_ground_tex.gradient = g
	_ground_tex.fill = GradientTexture2D.FILL_RADIAL
	_ground_tex.fill_from = Vector2(0.5, 0.5)
	_ground_tex.fill_to = Vector2(1.0, 0.5)
	_ground_tex.width = 64
	_ground_tex.height = 64
	return _ground_tex


# ------------------------------------------------------------ animasi tombol --

## Hover: sedikit membesar, miring, dan menyala. Klik: mengecil lalu memantul.
## Zona terkunci (Mangrove) bergetar saat diklik sebagai isyarat tidak bisa masuk.
func _on_hover_changed(on: bool) -> void:
	_hovered = on
	var target_scale := Vector2(1.06, 1.06) if on else Vector2.ONE
	var target_rot := _tilt if on else 0.0
	var target_mod := _brighten(_base_modulate, 1.12) if on else _base_modulate
	_run_anim(
		target_scale, target_rot, target_mod,
		0.18 if on else 0.15,
		Tween.TRANS_BACK if on else Tween.TRANS_SINE
	)


func _on_button_down() -> void:
	_run_anim(
		Vector2(0.95, 0.95), -_tilt * 0.4, _brighten(_base_modulate, 0.94),
		0.07, Tween.TRANS_SINE
	)


func _on_button_up() -> void:
	_on_hover_changed(is_hovered())


func _on_pressed() -> void:
	if locked:
		_play_locked_shake()
	else:
		_run_anim(
			Vector2(1.08, 1.08), 0.0, _brighten(_base_modulate, 1.16),
			0.12, Tween.TRANS_BACK
		)


func _play_locked_shake() -> void:
	var hover_scale := Vector2(1.04, 1.04) if _hovered else Vector2.ONE
	_run_anim(hover_scale, _tilt * 2.2, _base_modulate, 0.06, Tween.TRANS_SINE, false)
	_anim_tween.tween_property(self, "rotation", -_tilt * 2.2, 0.07)
	_anim_tween.tween_property(self, "rotation", _tilt * 1.3, 0.06)
	_anim_tween.tween_property(self, "rotation", 0.0, 0.12)
	_anim_tween.tween_callback(func() -> void: _on_hover_changed(_hovered))

	var lock_icon := get_node_or_null("LockOverlay/VBox/LockIcon") as Control
	if lock_icon != null:
		lock_icon.pivot_offset = lock_icon.size / 2.0
		# Denyut sebelumnya dihentikan dulu (klik beruntun), mulai dari skala asli.
		if _lock_pulse_tween != null and _lock_pulse_tween.is_valid():
			_lock_pulse_tween.kill()
		lock_icon.scale = Vector2.ONE
		_lock_pulse_tween = create_tween()
		_lock_pulse_tween.tween_property(lock_icon, "scale", Vector2(1.16, 1.16), 0.08)
		_lock_pulse_tween.tween_property(lock_icon, "scale", Vector2.ONE, 0.18)


func _run_anim(
	target_scale: Vector2,
	target_rot: float,
	target_mod: Color,
	duration: float,
	trans: Tween.TransitionType,
	parallel := true
) -> void:
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	_anim_tween = create_tween()
	if parallel:
		_anim_tween.set_parallel(true)
	_anim_tween.set_trans(trans)
	_anim_tween.set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(self, "scale", target_scale, duration)
	_anim_tween.tween_property(self, "rotation", target_rot, duration)
	_anim_tween.tween_property(self, "modulate", target_mod, duration)


func _brighten(base: Color, factor: float) -> Color:
	return Color(
		minf(base.r * factor, 1.0),
		minf(base.g * factor, 1.0),
		minf(base.b * factor, 1.0),
		base.a
	)
