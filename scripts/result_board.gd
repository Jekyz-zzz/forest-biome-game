class_name ResultBoard
extends Control
## Layar hasil bersama untuk kuis (quiz.gd) dan mini-game (results.gd):
## latar hutan buram, banner VICTORY/DEFEAT, papan kayu berisi bintang +
## baris [label, nilai] (font Kavoon) + catatan kecil, 1-2 baris pesan di
## bawah papan, dan deretan tombol gambar (ulangi / rumah / lanjut).
##
## Pemakaian:
##   var rb := ResultBoard.new()
##   rb.setup(true, 2, [["SKOR", "80%"]], ["Pesan"], [ResultBoard.home_button(cb)])
##   add_child(rb)   # dibangun di _ready
##
## Aset di assets/ui/results/ (cara ganti: PANDUAN_ASET.md §8).

const RESULT_DIR := "res://assets/ui/results/"
const RESULT_FONT_PATH := "res://assets/fonts/Kavoon-Regular.ttf"

## Tata letak dalam koordinat desain 640x360.
## Banner di atas, menumpang di tepi atas papan.
const BANNER_W := 230.0
const BANNER_Y := 4.0
## Papan kayu: tinggi tetap, lebar mengikuti rasio gambar.
const BOARD_H := 206.0
const BOARD_Y := 56.0
## Area kertas putih di dalam result_board.png (pecahan lebar/tinggi gambar).
## Bintang, baris nilai, dan catatan ditaruh di tengah area ini.
const PAPER_RECT := Rect2(0.10, 0.345, 0.73, 0.455)
const STARS_H := 50.0
const SCORE_FONT_SIZE := 15
const SCORE_LABEL_COLOR := Color("8a5a2b")
const SCORE_VALUE_COLOR := Color("4a2a12")
## Catatan kecil di kertas (mis. bonus kartu), font biasa.
const NOTE_FONT_SIZE := 10
## Pesan di bawah papan: baris 1 (krem) dan baris 2 (kuning, info tambahan).
const MESSAGE_Y := 264.0
const MESSAGE2_Y := 281.0
const MESSAGE_OUTLINE := Color(0.05, 0.1, 0.06, 0.95)
## Tombol bulat hijau di baris paling bawah; tombol rumah sedikit lebih besar
## (gambar aslinya juga lebih besar: 240 vs 200 px).
const BUTTON_SIZE := 40.0
const HOME_BUTTON_SIZE := 48.0
const BUTTON_GAP := 16.0
const BUTTON_CENTER_Y := 314.0
## Dengan dua baris pesan, tombol digeser sedikit ke bawah.
const BUTTON_CENTER_Y_2LINES := 326.0
## Baris 2 tombol (mis. kuis kalah: ulangi + rumah) tidak punya tombol tengah,
## jadi semua tombol dibuat sama besar secara visual (setara tombol terbesar).
const UNIFORM_BUTTON_COUNT := 2

## Cache: file tombol -> pecahan kanvas yang benar-benar terisi gambar.
static var _art_fill_cache := {}

var _won := true
var _stars := 0
var _rows: Array = []
var _messages: Array = []
var _buttons: Array = []
var _note := ""
var _value_labels: Array[Label] = []


## won: banner menang/kalah. stars: 0-3. rows: [[label, nilai], ...].
## messages: 1-2 baris di bawah papan. buttons: hasil retry_button() dst.
## note: teks kecil di kertas di bawah baris nilai (kosong = tidak ada).
func setup(won: bool, stars: int, rows: Array, messages: Array, buttons: Array, note := "") -> ResultBoard:
	_won = won
	_stars = stars
	_rows = rows
	_messages = messages
	_buttons = buttons
	_note = note
	return self


static func retry_button(on_press: Callable, tip := "Ulangi") -> Dictionary:
	return {"file": "btn_retry.png", "tip": tip, "size": BUTTON_SIZE, "on_press": on_press}


static func home_button(on_press: Callable, tip := "Kembali ke Peta") -> Dictionary:
	return {"file": "btn_home.png", "tip": tip, "size": HOME_BUTTON_SIZE, "on_press": on_press}


static func next_button(on_press: Callable, tip := "Lanjut") -> Dictionary:
	return {"file": "btn_next.png", "tip": tip, "size": BUTTON_SIZE, "on_press": on_press}


## Label nilai baris ke-i (mis. untuk animasi hitung koin).
func value_label(i: int) -> Label:
	return _value_labels[i] if i >= 0 and i < _value_labels.size() else null


func _ready() -> void:
	UI.full_rect(self)
	# Gambar hasil beresolusi tinggi diperkecil: pakai filter halus.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	# Latar hutan buram, menutupi layar tanpa gepeng, sedikit digelapkan.
	var bg := _texture("result_bg.png")
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	UI.full_rect(bg)
	add_child(bg)
	add_child(UI.dim(Color(0, 0, 0, 0.3)))

	# Panggung 640x360 di tengah layar; semua posisi di bawah relatif ke sini.
	var stage := Control.new()
	stage.size = Vector2(640, 360)
	UI.center_control(stage)
	stage.offset_left = -320
	stage.offset_right = 320
	stage.offset_top = -180
	stage.offset_bottom = 180
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)

	stage.add_child(_build_board())

	# Banner digambar setelah papan supaya menumpang di atasnya.
	var banner := _texture("result_banner_menang.png" if _won else "result_banner_kalah.png")
	var banner_h := BANNER_W * banner.texture.get_height() / banner.texture.get_width()
	banner.position = Vector2((640.0 - BANNER_W) / 2.0, BANNER_Y)
	banner.size = Vector2(BANNER_W, banner_h)
	stage.add_child(banner)

	# Pesan: font biasa, terang dengan garis tepi gelap agar terbaca.
	for i in mini(_messages.size(), 2):
		var first := i == 0
		var msg := UI.label(
			String(_messages[i]), 13 if first else 12,
			UI.CREAM if first else Color("ffe9a8"), HORIZONTAL_ALIGNMENT_CENTER
		)
		msg.add_theme_color_override("font_outline_color", MESSAGE_OUTLINE)
		msg.add_theme_constant_override("outline_size", 5)
		msg.position = Vector2(20, MESSAGE_Y if first else MESSAGE2_Y)
		msg.size = Vector2(600, 20 if first else 18)
		stage.add_child(msg)

	# Deretan tombol di tengah, semua dengan garis tengah yang sama.
	var center_y := BUTTON_CENTER_Y if _messages.size() < 2 else BUTTON_CENTER_Y_2LINES
	var sides := _button_sides()
	var row_w := BUTTON_GAP * float(maxi(_buttons.size() - 1, 0))
	for side in sides:
		row_w += side
	var x := (640.0 - row_w) / 2.0
	for i in _buttons.size():
		var spec: Dictionary = _buttons[i]
		var side: float = sides[i]
		var b := _button(String(spec["file"]), String(spec["tip"]), side)
		b.position = Vector2(x, center_y - side / 2.0)
		b.pressed.connect(spec["on_press"])
		stage.add_child(b)
		x += side + BUTTON_GAP


## Ukuran kotak tiap tombol. Biasanya "size" dari spec (rumah lebih besar di
## tengah baris 3 tombol). Pada baris 2 tombol, kotak disesuaikan dengan area
## gambar yang terlihat supaya semua tombol tampak sama besar, walau padding
## transparan tiap PNG berbeda (btn_home 240 px vs btn_retry 200 px).
func _button_sides() -> Array[float]:
	var sides: Array[float] = []
	for spec in _buttons:
		sides.append(float(spec["size"]))
	if _buttons.size() != UNIFORM_BUTTON_COUNT:
		return sides
	var target := 0.0
	for i in _buttons.size():
		target = maxf(target, sides[i] * _art_fill(String(_buttons[i]["file"])))
	for i in _buttons.size():
		sides[i] = target / _art_fill(String(_buttons[i]["file"]))
	return sides


## Pecahan kanvas gambar tombol yang tidak transparan (sisi terpanjang).
static func _art_fill(file: String) -> float:
	if _art_fill_cache.has(file):
		return _art_fill_cache[file]
	var fill := 1.0
	var tex := load(RESULT_DIR + file) as Texture2D
	var img := tex.get_image() if tex != null else null
	if img != null and img.get_width() > 0:
		if img.is_compressed():
			img.decompress()
		var used := img.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			fill = maxf(
				float(used.size.x) / img.get_width(),
				float(used.size.y) / img.get_height()
			)
	_art_fill_cache[file] = fill
	return fill


## Papan kayu berisi gambar bintang (stars_0..3), baris [label, nilai]
## dengan font Kavoon, dan catatan kecil opsional.
func _build_board() -> Control:
	var board := _texture("result_board.png")
	var tex := board.texture
	var board_size := Vector2(BOARD_H * tex.get_width() / tex.get_height(), BOARD_H)
	board.position = Vector2((640.0 - board_size.x) / 2.0, BOARD_Y)
	board.size = board_size

	var paper := VBoxContainer.new()
	paper.alignment = BoxContainer.ALIGNMENT_CENTER
	paper.add_theme_constant_override("separation", 0)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.position = PAPER_RECT.position * board_size
	paper.size = PAPER_RECT.size * board_size
	board.add_child(paper)

	# Wadah ukuran tetap; gambar bintang di dalamnya dianimasikan (scale),
	# karena container me-reset scale anak langsungnya.
	var star_tex := load(RESULT_DIR + "stars_%d.png" % clampi(_stars, 0, 3)) as Texture2D
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(STARS_H * star_tex.get_width() / star_tex.get_height(), STARS_H)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(holder)
	var star_img := TextureRect.new()
	star_img.texture = star_tex
	star_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_img.size = holder.custom_minimum_size
	star_img.pivot_offset = star_img.size / 2.0
	star_img.scale = Vector2.ZERO
	holder.add_child(star_img)
	var tw := create_tween()
	tw.tween_interval(0.2)
	tw.set_trans(Tween.TRANS_BACK)
	tw.tween_property(star_img, "scale", Vector2.ONE, 0.4)

	var font: Font = null
	if ResourceLoader.exists(RESULT_FONT_PATH):
		font = load(RESULT_FONT_PATH) as Font
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 0)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	paper.add_child(grid)
	_value_labels.clear()
	for row in _rows:
		var key := UI.label(String(row[0]), SCORE_FONT_SIZE, SCORE_LABEL_COLOR)
		var value := UI.label(String(row[1]), SCORE_FONT_SIZE, SCORE_VALUE_COLOR, HORIZONTAL_ALIGNMENT_RIGHT)
		for l in [key, value]:
			if font != null:
				l.add_theme_font_override("font", font)
			grid.add_child(l)
		_value_labels.append(value)

	if _note != "":
		var note := UI.label(_note, NOTE_FONT_SIZE, SCORE_LABEL_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
		paper.add_child(note)
	return board


func _texture(file: String) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(RESULT_DIR + file) as Texture2D
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Tombol gambar persegi dengan efek hover membesar (sama seperti tombol lain)
## dan sedikit gelap saat ditekan. Suara klik dipasang otomatis oleh AudioManager.
func _button(file: String, tip: String, side: float) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(RESULT_DIR + file) as Texture2D
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.size = Vector2(side, side)
	b.tooltip_text = tip
	b.button_down.connect(func() -> void: b.modulate = Color(0.85, 0.85, 0.85))
	b.button_up.connect(func() -> void: b.modulate = Color.WHITE)
	UI.add_hover_motion(b)
	return b
