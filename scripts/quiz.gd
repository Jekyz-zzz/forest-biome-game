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
		# Teks pilihan panjang: font teks + margin rapat (variasi theme "ButtonLong").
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
		_emphasize(btn)
	else:
		AudioManager.play_sfx(&"quiz_wrong")
		feedback = UI.label("Belum tepat, yuk ingat lagi.", 15, UI.RED)
		_paint(btn, COLOR_WRONG_BG, COLOR_WRONG_BORDER)
		_paint(_option_buttons[correct], COLOR_RIGHT_BG, COLOR_RIGHT_BORDER)
		_emphasize(_option_buttons[correct])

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


## Jawaban benar ditebalkan (ZT Nature Black) sebagai penekanan.
func _emphasize(b: Button) -> void:
	var bold := UI.bold_font()
	if bold != null:
		b.add_theme_font_override("font", bold)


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

## Ambang persen benar untuk 1/2/3 bintang. Dengan 5 soal:
## 0-1 benar = 0 (belum lulus), 2-3 benar = 1, 4 benar = 2, 5 benar = 3 bintang.
## Banner dan pesan motivasi mengikuti jumlah bintang (0 bintang = DEFEAT).
const STAR_THRESHOLDS: Array[float] = [40.0, 80.0, 100.0]


## Layar skor memakai komponen bersama ResultBoard (scripts/result_board.gd).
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

	var messages := [_tier_message(stars)]
	# Layar kalah: syarat lulus, dihitung dari ambang 1 bintang dan jumlah soal.
	if not passed:
		var need := ceili(STAR_THRESHOLDS[0] / 100.0 * float(total) - 0.001)
		messages.append("Jawab minimal %d soal dengan benar untuk menyelamatkan hutan ini." % need)

	# Tombol: ulangi | rumah (peta) | lanjut. Setelah kuis, langkah berikutnya
	# dalam alur game adalah peta, jadi "lanjut" juga ke peta. Saat kalah,
	# tombol lanjut disembunyikan: tersisa ulangi dan rumah.
	var buttons := [
		ResultBoard.retry_button(_start_quiz, "Ulangi Kuis"),
		ResultBoard.home_button(_leave),
	]
	if passed:
		buttons.append(ResultBoard.next_button(_leave))

	var rb := ResultBoard.new()
	rb.name = "ScoreLayer"
	rb.setup(passed, stars, [
		["SKOR", "%d%%" % int(round(pct))],
		["TERBAIK", "%d%%" % int(round(best))],
	], messages, buttons)
	_score_layer = rb
	add_child(rb)


## Jumlah bintang (0-3) menurut STAR_THRESHOLDS. Hanya untuk tampilan:
## progres menyimpan persen (quiz_best), bukan bintang.
func _star_count(correct: int, total: int) -> int:
	var pct := float(correct) / float(maxi(total, 1)) * 100.0
	var stars := 0
	for threshold in STAR_THRESHOLDS:
		if pct + 0.001 >= threshold:
			stars += 1
	return stars


## Pesan motivasi mengikuti bintang: 3 / 1-2 / 0.
func _tier_message(stars: int) -> String:
	if stars >= 3:
		return "Luar biasa! Kamu penjaga hutan sejati."
	if stars >= 1:
		return "Bagus! Sedikit lagi jadi ahlinya."
	return "Jangan menyerah, rimba menunggu kamu belajar lagi."


func _leave() -> void:
	GameState.change_scene("res://scenes/map.tscn")
