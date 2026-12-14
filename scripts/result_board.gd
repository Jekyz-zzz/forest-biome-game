class_name ResultBoard
extends Control
## Layar hasil bersama untuk kuis (quiz.gd) dan mini-game (results.gd):
## latar hutan buram, banner VICTORY/DEFEAT, papan kayu berisi bintang +
## baris [label, nilai] (label Hey Comic, angka ZT Nature Black) + catatan kecil
## + deretan tombol gambar
## (ulangi / rumah / lanjut), dan 1-2 baris pesan di bawah papan.
## Tata letak mengikuti desain docs/mockups/kalo_menang.png dan kalo_kalah.png.
##
## Pemakaian:
##   var rb := ResultBoard.new()
##   rb.setup(true, 2, [["SKOR", "80%"]], ["Pesan"], [ResultBoard.home_button(cb)])
##   add_child(rb)   # dibangun di _ready
##
## Aset di assets/ui/results/ (cara ganti: PANDUAN_ASET.md §8).

const RESULT_DIR := "res://assets/ui/results/"

## --- Posisi di layar (koordinat desain 640x360) ---
## Papan kayu memakai proporsi asli result_board.png, tinggi tetap, di tengah.
const BOARD_H := 262.0
const BOARD_Y := 46.0
## Banner di atas papan dan sedikit menimpa tepi atasnya.
const BANNER_Y := 4.0
## Pesan di bawah papan: baris 1 (krem) dan baris 2 (kuning, info tambahan).
const MESSAGE_Y := 306.0
const MESSAGE2_Y := 321.0
const MESSAGE_FONT_SIZE := 11
const MESSAGE2_FONT_SIZE := 10
const MESSAGE_OUTLINE := Color(0.05, 0.1, 0.06, 0.95)

## --- Posisi di dalam papan, dalam piksel gambar result_board.png (1406x1306) ---
## Diukur dari desain: banner, bintang, dan tombol digambar dengan skala yang
## sama dengan papan. Semua nilai ikut mengecil bersama BOARD_H.
## Lebar banner (gambar 992 px, sama skalanya dengan papan).
const BANNER_W_PX := 992.0
## Bintang menumpang di tepi atas kertas: setengah di kayu, setengah di kertas.
const STARS_RECT_PX := Rect2(224, 101, 892, 456)
## Baris nilai: label rata kiri di ROWS_LEFT, angka rata kanan di ROWS_RIGHT.
const ROWS_LEFT_PX := 271.0
const ROWS_RIGHT_PX := 1059.0
## Titik tengah blok baris (2 baris di desain) dan jarak antarbaris.
const ROWS_CENTER_Y_PX := 753.0
const ROW_PITCH_PX := 120.0
## Ukuran font baris nilai, tinggi huruf kapital mendekati desain.
const ROW_FONT_PX := 112.0
const ROW_COLOR := Color("4a2a12")
## Catatan kecil di kertas (mis. bonus kartu), font biasa, di bawah baris nilai.
const NOTE_FONT_SIZE := 10
const NOTE_COLOR := Color("8a5a2b")
## Tombol di bagian bawah kertas, di antara dua paku. Rumah lebih besar dan
## sedikit lebih tinggi di tengah baris 3 tombol (seperti desain).
const BUTTON_SIZE_PX := 205.0
const HOME_BUTTON_SIZE_PX := 245.0
const BUTTON_GAP_PX := 4.0
const BUTTON_ROW_CENTER_X_PX := 671.0
const BUTTON_CENTER_Y_PX := 1113.0
const HOME_CENTER_Y_PX := 1059.0
## Baris 2 tombol (mis. kuis kalah: ulangi + rumah) tidak punya tombol tengah,
## jadi semua tombol dibuat sama besar secara visual (setara tombol terbesar)
## dan sejajar pada satu garis tengah.
const UNIFORM_BUTTON_COUNT := 2
const UNIFORM_CENTER_Y_PX := 1086.0

## Cache: file tombol -> pecahan kanvas yang benar-benar terisi gambar.
static var _art_fill_cache := {}

var _won := true
var _stars := 0
var _rows: Array = []
var _messages: Array = []
var _buttons: Array = []
var _note := ""
var _value_labels: Array[Label] = []
## Skala: piksel layar per piksel gambar papan.
var _k := 1.0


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
	return {"file": "btn_retry.png", "tip": tip, "size": BUTTON_SIZE_PX, "on_press": on_press}


static func home_button(on_press: Callable, tip := "Kembali ke Peta") -> Dictionary:
	return {"file": "btn_home.png", "tip": tip, "size": HOME_BUTTON_SIZE_PX, "raised": true, "on_press": on_press}


static func next_button(on_press: Callable, tip := "Lanjut") -> Dictionary:
	return {"file": "btn_next.png", "tip": tip, "size": BUTTON_SIZE_PX, "on_press": on_press}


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

	var board := _build_board()
	stage.add_child(board)

	# Banner digambar setelah papan supaya menumpang di atasnya. Skalanya sama
	# dengan papan, di tengah papan.
	var banner := _texture("result_banner_menang.png" if _won else "result_banner_kalah.png")
	var banner_w := BANNER_W_PX * _k
	var banner_h := banner_w * banner.texture.get_height() / banner.texture.get_width()
	banner.position = Vector2(board.position.x + (board.size.x - banner_w) / 2.0, BANNER_Y)
	banner.size = Vector2(banner_w, banner_h)
	stage.add_child(banner)

	# Pesan: font biasa, terang dengan garis tepi gelap agar terbaca.
	for i in mini(_messages.size(), 2):
		var first := i == 0
		var msg := UI.label(
			String(_messages[i]), MESSAGE_FONT_SIZE if first else MESSAGE2_FONT_SIZE,
			UI.CREAM if first else Color("ffe9a8"), HORIZONTAL_ALIGNMENT_CENTER
		)
		msg.add_theme_color_override("font_outline_color", MESSAGE_OUTLINE)
		msg.add_theme_constant_override("outline_size", 4)
		msg.position = Vector2(20, MESSAGE_Y if first else MESSAGE2_Y)
		msg.size = Vector2(600, 16 if first else 15)
		stage.add_child(msg)


## Papan kayu (proporsi asli) berisi bintang, baris [label, nilai], catatan
## kecil, dan deretan tombol. Posisi isi dalam piksel gambar papan x _k.
func _build_board() -> Control:
	var board := _texture("result_board.png")
	var tex := board.texture
	_k = BOARD_H / float(tex.get_height())
	var board_size := Vector2(tex.get_width() * _k, BOARD_H)
	board.position = Vector2((640.0 - board_size.x) / 2.0, BOARD_Y)
	board.size = board_size

	_build_rows(board)
	_build_buttons(board)

	# Bintang terakhir supaya menumpang di atas tepi kertas. Muncul membesar.
	var star_tex := load(RESULT_DIR + "stars_%d.png" % clampi(_stars, 0, 3)) as Texture2D
	var star_img := TextureRect.new()
	star_img.texture = star_tex
	star_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_img.position = STARS_RECT_PX.position * _k
	star_img.size = STARS_RECT_PX.size * _k
	star_img.pivot_offset = star_img.size / 2.0
	star_img.scale = Vector2.ZERO
	board.add_child(star_img)
	var tw := create_tween()
	tw.tween_interval(0.2)
	tw.set_trans(Tween.TRANS_BACK)
	tw.tween_property(star_img, "scale", Vector2.ONE, 0.4)
	return board


## Baris nilai: label rata kiri (font judul, Hey Comic) dan angka rata kanan
## (BoldLabel, ZT Nature Black: Hey Comic gratis tidak punya angka 0, jadi
## semua angka memakai satu font supaya gayanya tidak campur), cokelat tua.
## Blok baris dipusatkan di ROWS_CENTER_Y_PX; catatan kecil di bawahnya.
func _build_rows(board: Control) -> void:
	var font_size := int(round(ROW_FONT_PX * _k))
	var pitch := ROW_PITCH_PX * _k
	var left := ROWS_LEFT_PX * _k
	var width := (ROWS_RIGHT_PX - ROWS_LEFT_PX) * _k
	var first_center := ROWS_CENTER_Y_PX * _k - pitch * float(_rows.size() - 1) / 2.0
	_value_labels.clear()
	for i in _rows.size():
		var row: Array = _rows[i]
		var center_y := first_center + pitch * float(i)
		var key := UI.label(String(row[0]), font_size, ROW_COLOR)
		var value := UI.label(String(row[1]), font_size, ROW_COLOR, HORIZONTAL_ALIGNMENT_RIGHT)
		key.theme_type_variation = &"TitleLabel"
		value.theme_type_variation = &"BoldLabel"
		for l in [key, value]:
			# Kilau terang tipis di bawah huruf, seperti desain.
			l.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.55))
			l.add_theme_constant_override("shadow_offset_x", 0)
			l.add_theme_constant_override("shadow_offset_y", 1)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.position = Vector2(left, center_y - pitch / 2.0)
			l.size = Vector2(width, pitch)
			board.add_child(l)
		_value_labels.append(value)

	if _note != "":
		var note := UI.label(_note, NOTE_FONT_SIZE, NOTE_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
		var note_y := first_center + pitch * (float(_rows.size()) - 0.5)
		note.position = Vector2(left, note_y)
		note.size = Vector2(width, 14)
		board.add_child(note)


## Deretan tombol di bagian bawah kertas, dipusatkan di BUTTON_ROW_CENTER_X_PX.
func _build_buttons(board: Control) -> void:
	var uniform := _buttons.size() == UNIFORM_BUTTON_COUNT
	var sides := _button_sides()
	var gap := BUTTON_GAP_PX * _k
	var row_w := gap * float(maxi(_buttons.size() - 1, 0))
	for side in sides:
		row_w += side
	var x := BUTTON_ROW_CENTER_X_PX * _k - row_w / 2.0
	for i in _buttons.size():
		var spec: Dictionary = _buttons[i]
		var side: float = sides[i]
		var center_px := UNIFORM_CENTER_Y_PX
		if not uniform:
			center_px = HOME_CENTER_Y_PX if spec.get("raised", false) else BUTTON_CENTER_Y_PX
		var b := _button(String(spec["file"]), String(spec["tip"]), side)
		b.position = Vector2(x, center_px * _k - side / 2.0)
		b.pressed.connect(spec["on_press"])
		board.add_child(b)
		x += side + gap


## Ukuran kotak tiap tombol (piksel layar). Biasanya "size" dari spec x _k
## (rumah lebih besar di tengah baris 3 tombol). Pada baris 2 tombol, kotak
## disesuaikan dengan area gambar yang terlihat supaya semua tombol tampak
## sama besar, walau padding transparan tiap PNG berbeda.
func _button_sides() -> Array[float]:
	var sides: Array[float] = []
	for spec in _buttons:
		sides.append(float(spec["size"]) * _k)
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
