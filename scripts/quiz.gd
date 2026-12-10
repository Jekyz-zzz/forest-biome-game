extends Control
## Kuis pilihan ganda 5 soal per bioma, 4 pilihan (A-D) per soal.
## Alur: intro -> soal -> feedback + penjelasan -> "Lanjut" -> ... -> skor -> peta.

const LETTERS := ["A", "B", "C", "D"]
const COLOR_RIGHT_BG := Color("3f7a3a")
const COLOR_RIGHT_BORDER := Color("7ed957")
const COLOR_WRONG_BG := Color("6b2f2f")
const COLOR_WRONG_BORDER := Color("c05050")

## Ukuran layout layar soal (viewport 640x360). Posisi diatur container:
## header + progress bar + panel dikelompokkan dan di-center otomatis.
const PANEL_W := 600.0
## Lebar isi panel = PANEL_W - 2 * (margin 12 + border 3).
const INNER_W := 570
## Progress bar selebar panel soal.
const BAR_W := PANEL_W
const BAR_H := 8.0
## Jarak ekstra antara teks soal dan tombol pilihan (di atas separation vbox).
const QUESTION_GAP := 6.0

var biome_id := "hujan"
var biome: Dictionary
var _questions: Array = []
var _index := 0
var _correct := 0
var _locked := false
var _scored := false

## Wadah tiap layar (intro/soal/skor); CenterContainer full-rect supaya
## isinya selalu di tengah layar, termasuk saat panel bertambah tinggi.
var _content: CenterContainer
var _bar_fill: ColorRect
var _after_box: VBoxContainer
var _option_buttons: Array[Button] = []
## Lapisan layar skor (latar hutan, banner, papan, tombol). Full-rect di atas
## latar kuis biasa; dihapus lagi oleh _clear_content() saat kuis diulang.
var _score_layer: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	biome_id = GameState.current_biome
	biome = BiomeData.get_biome(biome_id)
	_questions = biome["quiz"]
	_apply_background()

	_content = CenterContainer.new()
	UI.full_rect(_content)
	add_child(_content)

	_show_intro()


# ------------------------------------------------------------------ latar --

func _apply_background() -> void:
	var base := get_node_or_null("Background/Base") as ColorRect
	if base != null:
		base.color = Color(biome["accent"]).darkened(0.74)

	var leaves := get_node_or_null("Background/Leaves") as Node2D
	if leaves != null:
		for leaf in leaves.get_children():
			if leaf is ColorRect:
				leaf.color = Color(biome["far"]).darkened(0.1)


func _clear_content() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_option_buttons.clear()
	_after_box = null
	if _score_layer != null:
		_score_layer.queue_free()
		_score_layer = null


func _centered(btn: Button) -> Button:
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return btn


# ------------------------------------------------------------------ intro --

func _show_intro() -> void:
	_clear_content()

	var box := UI.panel_box(Vector2(470, 0))
	_content.add_child(box)

	var v := UI.vbox(12)
	box.add_child(v)
	v.add_child(UI.label(
		"Kuis  -  %s" % String(biome["name"]),
		13, Color("bdf2a0"), HORIZONTAL_ALIGNMENT_CENTER
	))
	var head := UI.title("Seberapa kenal kamu dengan hutan ini?", 22)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size = Vector2(430, 0)
	v.add_child(head)
	v.add_child(UI.label(
		"%d soal singkat" % _questions.size(),
		15, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER
	))

	var start := _centered(UI.button("Mulai Kuis", 18, Vector2(180, 44)))
	start.pressed.connect(_start_quiz)
	v.add_child(start)

	var back := _centered(UI.button("Kembali ke Peta", 14, Vector2(170, 34)))
	back.pressed.connect(_leave)
	v.add_child(back)


func _start_quiz() -> void:
	_index = 0
	_correct = 0
	_locked = false
	_scored = false
	_show_question()


# ------------------------------------------------------------------- soal --

func _show_question() -> void:
	_clear_content()
	_locked = false

	# Satu kelompok: header, progress bar, panel soal. Di-center oleh _content.
	var group := UI.vbox(8)
	group.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(group)

	group.add_child(UI.label(
		"Soal %d/%d" % [_index + 1, _questions.size()],
		15, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER
	))

	# Latar bar = kontrol berukuran tetap; isi bar ditumpuk di atasnya.
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(1, 1, 1, 0.16)
	bar_bg.custom_minimum_size = Vector2(BAR_W, BAR_H)
	bar_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	group.add_child(bar_bg)

	_bar_fill = ColorRect.new()
	_bar_fill.color = Color("7ed957")
	_bar_fill.size = Vector2(BAR_W * float(_index) / float(_questions.size()), BAR_H)
	bar_bg.add_child(_bar_fill)

	var box := UI.panel_box(Vector2(PANEL_W, 0))
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	group.add_child(box)

	var v := UI.vbox(8)
	box.add_child(v)

	var q: Dictionary = _questions[_index]
	v.add_child(UI.label(String(q["q"]), 15, UI.CREAM, HORIZONTAL_ALIGNMENT_LEFT, INNER_W))

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, QUESTION_GAP)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)

	# 4 pilihan dalam grid 2x2, urutan A-D sesuai data.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)

	var opts: Array = q["options"]
	var btn_w := (float(INNER_W) - 8.0) / 2.0
	for i in range(opts.size()):
		var b := UI.button("%s. %s" % [LETTERS[i], String(opts[i])], 13, Vector2(btn_w, 34))
		# Teks pilihan panjang: font biasa + margin rapat (variasi theme "ButtonLong").
		b.theme_type_variation = &"ButtonLong"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(_on_answer.bind(i, b))
		grid.add_child(b)
		_option_buttons.append(b)

	# Area feedback + penjelasan + "Lanjut", diisi setelah menjawab.
	_after_box = UI.vbox(4)
	v.add_child(_after_box)


func _on_answer(chosen: int, btn: Button) -> void:
	if _locked:
		return
	_locked = true

	var q: Dictionary = _questions[_index]
	var correct := int(q["answer"])

	for b in _option_buttons:
		b.disabled = true

	var feedback: Label
	if chosen == correct:
		_correct += 1
		AudioManager.play_sfx(&"quiz_correct")
		feedback = UI.label("Tepat sekali!", 15, Color("bdf2a0"))
		_paint(btn, COLOR_RIGHT_BG, COLOR_RIGHT_BORDER)
	else:
		AudioManager.play_sfx(&"quiz_wrong")
		feedback = UI.label("Belum tepat, yuk ingat lagi.", 15, UI.RED)
		_paint(btn, COLOR_WRONG_BG, COLOR_WRONG_BORDER)
		_paint(_option_buttons[correct], COLOR_RIGHT_BG, COLOR_RIGHT_BORDER)

	var tw := create_tween()
	tw.tween_property(
		_bar_fill, "size:x",
		BAR_W * float(_index + 1) / float(_questions.size()), 0.3
	)

	# Feedback + penjelasan di kiri, tombol "Lanjut" di kanan.
	var row := UI.hbox(10)
	_after_box.add_child(row)

	var text_col := UI.vbox(2)
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text_col)
	text_col.add_child(feedback)
	text_col.add_child(UI.label(
		String(q.get("explanation", "")), 13, UI.CREAM, HORIZONTAL_ALIGNMENT_LEFT, INNER_W - 120
	))

	var next := UI.button("Lanjut", 15, Vector2(110, 36))
	next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next.pressed.connect(_next_question)
	row.add_child(next)
	next.grab_focus.call_deferred()


func _next_question() -> void:
	_index += 1
	if _index >= _questions.size():
		_show_score()
	else:
		_show_question()


func _tight_margins(sb: StyleBoxFlat) -> void:
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6


func _paint(b: Button, bg: Color, border: Color) -> void:
	var sb := UI.flat(bg, 10)
	sb.set_border_width_all(2)
	sb.border_color = border
	_tight_margins(sb)
	b.add_theme_color_override("font_disabled_color", UI.CREAM)
	b.add_theme_stylebox_override("disabled", sb)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)


# ------------------------------------------------------------------- skor --

## Aset layar hasil (assets/ui/results/). Cara ganti: PANDUAN_ASET.md.
const RESULT_DIR := "res://assets/ui/results/"
const RESULT_FONT_PATH := "res://assets/fonts/Kavoon-Regular.ttf"
## Ambang persen benar untuk 1/2/3 bintang. Dengan 5 soal:
## 0-1 benar = 0, 2 benar = 1, 3 benar = 2, 4-5 benar = 3 bintang.
## Banner dan pesan motivasi mengikuti jumlah bintang (0 bintang = DEFEAT).
const STAR_THRESHOLDS: Array[float] = [40.0, 60.0, 80.0]

## Tata letak layar skor dalam koordinat desain 640x360.
## Banner di atas, menumpang di tepi atas papan.
const BANNER_W := 230.0
const BANNER_Y := 4.0
## Papan kayu: tinggi tetap, lebar mengikuti rasio gambar.
const BOARD_H := 206.0
const BOARD_Y := 56.0
## Area kertas putih di dalam result_board.png (pecahan lebar/tinggi gambar).
## Bintang dan baris skor ditaruh di tengah area ini.
const PAPER_RECT := Rect2(0.10, 0.345, 0.73, 0.455)
const STARS_H := 50.0
const SCORE_FONT_SIZE := 15
const SCORE_LABEL_COLOR := Color("8a5a2b")
const SCORE_VALUE_COLOR := Color("4a2a12")
## Pesan motivasi di bawah papan.
const MESSAGE_Y := 264.0
## Tombol bulat hijau di baris paling bawah; tombol rumah sedikit lebih besar
## (gambar aslinya juga lebih besar: 240 vs 200 px).
const BUTTON_SIZE := 40.0
const HOME_BUTTON_SIZE := 48.0
const BUTTON_GAP := 16.0
const BUTTON_CENTER_Y := 314.0
## Layar kalah punya baris syarat lulus di bawah pesan motivasi,
## jadi tombolnya digeser sedikit ke bawah.
const HINT_Y := 281.0
const LOSE_BUTTON_CENTER_Y := 326.0


func _show_score() -> void:
	_clear_content()

	var total := _questions.size()
	var pct := float(_correct) / float(total) * 100.0
	# Ambil skor terbaik sebelum disimpan; max() supaya tetap benar walau
	# penyimpanan dilewati (mis. alat screenshot).
	var best := maxf(float(GameState.get_progress(biome_id)["quiz_best"]), pct)
	# Kuis baru dihitung selesai (biome terselamatkan) kalau minimal 1 bintang.
	var stars := _star_count(_correct, total)
	var passed := stars > 0
	if not _scored:
		_scored = true
		GameState.mark_quiz_done(biome_id, pct, passed)

	_score_layer = Control.new()
	_score_layer.name = "ScoreLayer"
	UI.full_rect(_score_layer)
	# Gambar hasil beresolusi tinggi diperkecil: pakai filter halus.
	_score_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_score_layer)

	# Latar hutan buram, menutupi layar tanpa gepeng, sedikit digelapkan.
	var bg := _result_texture("result_bg.png")
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	UI.full_rect(bg)
	_score_layer.add_child(bg)
	_score_layer.add_child(UI.dim(Color(0, 0, 0, 0.3)))

	# Panggung 640x360 di tengah layar; semua posisi di bawah relatif ke sini.
	var stage := Control.new()
	stage.size = Vector2(640, 360)
	UI.center_control(stage)
	stage.offset_left = -320
	stage.offset_right = 320
	stage.offset_top = -180
	stage.offset_bottom = 180
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_layer.add_child(stage)

	var board := _build_result_board(stars, [
		["SKOR", "%d%%" % int(round(pct))],
		["TERBAIK", "%d%%" % int(round(best))],
	])
	stage.add_child(board)

	# Banner digambar setelah papan supaya menumpang di atasnya.
	var banner_file := "result_banner_menang.png" if passed else "result_banner_kalah.png"
	var banner := _result_texture(banner_file)
	var banner_h := BANNER_W * banner.texture.get_height() / banner.texture.get_width()
	banner.position = Vector2((640.0 - BANNER_W) / 2.0, BANNER_Y)
	banner.size = Vector2(BANNER_W, banner_h)
	stage.add_child(banner)

	# Pesan motivasi: font biasa, terang dengan garis tepi gelap agar terbaca.
	var msg := UI.label(_tier_message(stars), 13, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	msg.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.06, 0.95))
	msg.add_theme_constant_override("outline_size", 5)
	msg.position = Vector2(20, MESSAGE_Y)
	msg.size = Vector2(600, 20)
	stage.add_child(msg)

	# Layar kalah: syarat lulus, dihitung dari ambang 1 bintang dan jumlah soal.
	if not passed:
		var need := ceili(STAR_THRESHOLDS[0] / 100.0 * float(total) - 0.001)
		var hint := UI.label(
			"Jawab minimal %d soal dengan benar untuk menyelamatkan hutan ini." % need,
			12, Color("ffe9a8"), HORIZONTAL_ALIGNMENT_CENTER
		)
		hint.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.06, 0.95))
		hint.add_theme_constant_override("outline_size", 5)
		hint.position = Vector2(20, HINT_Y)
		hint.size = Vector2(600, 18)
		stage.add_child(hint)

	# Tombol: ulangi | rumah (peta) | lanjut. Setelah kuis, langkah berikutnya
	# dalam alur game adalah peta, jadi "lanjut" juga ke peta. Saat kalah,
	# tombol lanjut disembunyikan: tersisa ulangi dan rumah.
	var specs := [
		["btn_retry.png", "Ulangi Kuis", BUTTON_SIZE, _start_quiz],
		["btn_home.png", "Kembali ke Peta", HOME_BUTTON_SIZE, _leave],
	]
	if passed:
		specs.append(["btn_next.png", "Lanjut", BUTTON_SIZE, _leave])
	var center_y := BUTTON_CENTER_Y if passed else LOSE_BUTTON_CENTER_Y
	var row_w := BUTTON_GAP * float(specs.size() - 1)
	for s in specs:
		row_w += float(s[2])
	var x := (640.0 - row_w) / 2.0
	for s in specs:
		var side := float(s[2])
		var b := _result_button(String(s[0]), String(s[1]), side)
		b.position = Vector2(x, center_y - side / 2.0)
		b.pressed.connect(s[3])
		stage.add_child(b)
		x += side + BUTTON_GAP


## Jumlah bintang (0-3) menurut STAR_THRESHOLDS. Hanya untuk tampilan:
## progres menyimpan persen (quiz_best), bukan bintang.
func _star_count(correct: int, total: int) -> int:
	var pct := float(correct) / float(maxi(total, 1)) * 100.0
	var stars := 0
	for threshold in STAR_THRESHOLDS:
		if pct + 0.001 >= threshold:
			stars += 1
	return stars


## Papan kayu berisi gambar bintang (stars_0..3) dan baris [label, nilai]
## dengan font Kavoon. Dibuat terpisah supaya nanti bisa dipindah menjadi
## komponen bersama dengan layar hasil mini-game (results.gd).
func _build_result_board(stars: int, rows: Array) -> Control:
	var board := _result_texture("result_board.png")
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
	var star_tex := load(RESULT_DIR + "stars_%d.png" % clampi(stars, 0, 3)) as Texture2D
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
	for row in rows:
		var key := UI.label(String(row[0]), SCORE_FONT_SIZE, SCORE_LABEL_COLOR)
		var value := UI.label(String(row[1]), SCORE_FONT_SIZE, SCORE_VALUE_COLOR, HORIZONTAL_ALIGNMENT_RIGHT)
		for l in [key, value]:
			if font != null:
				l.add_theme_font_override("font", font)
			grid.add_child(l)
	return board


func _result_texture(file: String) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(RESULT_DIR + file) as Texture2D
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Tombol gambar persegi dengan efek hover membesar (sama seperti tombol lain)
## dan sedikit gelap saat ditekan. Suara klik dipasang otomatis oleh AudioManager.
func _result_button(file: String, tip: String, side: float) -> TextureButton:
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


## Pesan motivasi mengikuti bintang: 3 / 1-2 / 0.
func _tier_message(stars: int) -> String:
	if stars >= 3:
		return "Luar biasa! Kamu penjaga hutan sejati."
	if stars >= 1:
		return "Bagus! Sedikit lagi jadi ahlinya."
	return "Jangan menyerah, rimba menunggu kamu belajar lagi."


func _leave() -> void:
	GameState.change_scene("res://scenes/map.tscn")
