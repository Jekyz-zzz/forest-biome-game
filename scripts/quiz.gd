extends Control
## Kuis pilihan ganda: 5 soal diambil acak dari bank soal bioma (BiomeData "quiz",
## Hutan Hujan dan Sabana 10 soal), 4 pilihan (A-D) per soal dengan isi diacak.
## Undian ulang setiap kuis dimulai, termasuk "Ulangi Kuis" (draw_questions()).
## Alur: intro -> soal -> kartu jawaban (benar/salah + penjelasan) -> "Lanjut"
## -> ... -> skor (ResultBoard) -> peta. "Lewati" dihitung sebagai jawaban salah.
##
## Tampilan mengikuti desain docs/mockups/quiz_intro.png, quiz_soal.png,
## quiz_benar.png, dan quiz_salah.png. Semua panel, warna, dan teks dibuat lewat
## kode; latar = assets/ui/results/result_bg.png (node Background di quiz.tscn).

const LETTERS := ["A", "B", "C", "D"]
## Jumlah soal per kuis. Aturan bintang (STAR_THRESHOLDS) dihitung dari jumlah ini.
const QUESTIONS_PER_QUIZ := 5

# ----------------------------------------------------------------- warna --
## Palet diambil dari mockup (sampling warna gambar).
const COLOR_DARK_GREEN := Color("155c0b")  # tombol, tepi judul intro, papan judul soal
const COLOR_DARK_GREEN_HOVER := Color("1e7412")
const COLOR_DARK_GREEN_PRESSED := Color("0e4407")
const COLOR_PANEL := Color("98c018")  # panel soal
const COLOR_TEXT_DARK := Color("05352b")  # teks soal
const COLOR_OPTION := Color("044b43")  # tombol pilihan
const COLOR_OPTION_HOVER := Color("07635a")
const COLOR_OPTION_PRESSED := Color("033833")
const COLOR_LETTER := Color("539820")  # kotak huruf A-D
const COLOR_IMAGE_BOX := Color("ebff9f")  # kotak gambar di panel soal
const COLOR_SUBTITLE := Color("ebff9f")  # "Soal n dari 5" di papan judul
const COLOR_SKIP := Color("000000")
const SHADOW := Color(0, 0, 0, 0.25)

## Kartu jawaban. Bentuknya sama; hanya warnanya yang berbeda.
const CARD_RIGHT := {
	"bg": Color("ebff9f"),
	"title": Color("05352b"),
	"line": Color("155c0b"),
	"text": Color("05352b"),
	"answer": Color("05352b"),
}
const CARD_WRONG := {
	"bg": Color("ffdfd3"),
	"title": Color("7a1f12"),
	"line": Color("7a1f12"),
	"text": Color("4a2a12"),
	"answer": Color("1f5f10"),
}

# ----------------------------------------------------------------- ukuran --
## Koordinat desain 640x360. Mockup 1440x1024 (45:32) lebih tinggi dari layar
## game (16:9), jadi proporsi diambil dari mockup lalu disesuaikan.
const SCREEN_MARGIN := 6.0
## Intro: kartu putih + 2 tombol hijau tua.
const INTRO_CARD_W := 311.0
const INTRO_BUTTON_H := 33.0
const INTRO_TITLE_SIZE := 28
## Layar soal: panel lebih lebar dari mockup supaya pilihan panjang cukup 2 baris.
const PANEL_W := 520.0
const PANEL_PAD := 10.0
const OPTION_H := 36.0
const OPTION_GAP := 8.0
const LETTER_BOX := 26.0
## Tinggi kotak gambar soal. Bila pilihan butuh banyak baris, kotak gambar yang
## mengecil (sampai IMAGE_MIN_H) supaya semua muat di layar.
const IMAGE_MAX_H := 104.0
const IMAGE_MIN_H := 44.0
## Kartu jawaban.
const CARD_W := 360.0
const CARD_PAD := 12.0
const CARD_IMAGE := 64.0
const CARD_BUTTON_H := 33.0

var biome_id := "hujan"
var biome: Dictionary
## Soal kuis yang sedang berjalan: hasil draw_questions() (salinan, pilihan sudah
## diacak). Kosong sampai _start_quiz().
var _questions: Array = []
var _index := 0
var _correct := 0
var _locked := false
var _scored := false

## Wadah tiap layar (intro/soal/kartu); CenterContainer full-rect supaya
## isinya selalu di tengah layar.
var _content: CenterContainer
var _option_buttons: Array[Button] = []
## Lapisan layar skor (latar hutan, banner, papan, tombol). Full-rect di atas
## latar kuis biasa; dihapus lagi oleh _clear_content() saat kuis diulang.
var _score_layer: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	biome_id = GameState.current_biome
	biome = BiomeData.get_biome(biome_id)

	_content = CenterContainer.new()
	UI.full_rect(_content)
	add_child(_content)

	_show_intro()


func _clear_content() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_option_buttons.clear()
	if _score_layer != null:
		_score_layer.queue_free()
		_score_layer = null


# ------------------------------------------------------------------ intro --

func _show_intro() -> void:
	_clear_content()

	var v := UI.vbox(10)
	_content.add_child(v)

	# Judul putih bergaris tepi hijau tua, 2 baris seperti desain.
	var head := UI.label(
		"Seberapa kenal kamu\ndengan hutan ini?",
		INTRO_TITLE_SIZE, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER
	)
	head.theme_type_variation = &"TitleLabel"
	head.add_theme_color_override("font_outline_color", COLOR_DARK_GREEN)
	head.add_theme_constant_override("outline_size", 10)
	head.add_theme_constant_override("line_spacing", -4)
	v.add_child(head)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(INTRO_CARD_W, 0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", _box(Color.WHITE, 12, 7.0))
	v.add_child(card)

	var cv := UI.vbox(7)
	card.add_child(cv)
	var count := UI.label(
		"%d soal singkat" % mini(QUESTIONS_PER_QUIZ, (biome["quiz"] as Array).size()),
		18, COLOR_DARK_GREEN, HORIZONTAL_ALIGNMENT_CENTER
	)
	count.theme_type_variation = &"BoldLabel"
	cv.add_child(count)

	var start := _green_button("Mulai Kuis", INTRO_BUTTON_H)
	start.pressed.connect(_start_quiz)
	cv.add_child(start)

	var back := _green_button("Kembali ke Peta", INTRO_BUTTON_H)
	back.pressed.connect(_leave)
	cv.add_child(back)

	_reveal(v)


## "Mulai Kuis" dan "Ulangi Kuis": soal dan isi pilihan diundi ulang.
func _start_quiz() -> void:
	_questions = draw_questions(biome)
	_index = 0
	_correct = 0
	_locked = false
	_scored = false
	_show_question()


# ------------------------------------------------------------------- soal --

func _show_question() -> void:
	_clear_content()
	_locked = false
	var q: Dictionary = _questions[_index]

	var group := UI.vbox(6)
	_content.add_child(group)

	group.add_child(_question_header())

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_W, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", _box(COLOR_PANEL, 12, PANEL_PAD))
	group.add_child(panel)

	var v := UI.vbox(8)
	panel.add_child(v)

	# Gambar soal: ikon zona bioma, sama untuk semua soal bioma ini supaya
	# tidak membocorkan jawaban. Gambar objek baru tampil di kartu jawaban.
	var image_box := PanelContainer.new()
	image_box.custom_minimum_size = Vector2(0, IMAGE_MAX_H)
	image_box.add_theme_stylebox_override("panel", _box(COLOR_IMAGE_BOX, 9, 4.0, false))
	image_box.add_child(_image(String(biome.get("zone_icon", "")), COLOR_TEXT_DARK))
	v.add_child(image_box)

	var inner_w := PANEL_W - 2.0 * PANEL_PAD
	v.add_child(UI.label(String(q["q"]), 14, COLOR_TEXT_DARK, HORIZONTAL_ALIGNMENT_CENTER, int(inner_w)))

	# 4 pilihan dalam grid 2x2. Huruf A-D tetap berurutan; isinya sudah diacak
	# oleh draw_questions(), jadi "answer" menunjuk posisi di layar.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", int(OPTION_GAP))
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)

	var opts: Array = q["options"]
	var btn_w := (inner_w - OPTION_GAP) / 2.0
	for i in range(opts.size()):
		var b := _option_button(i, String(opts[i]), btn_w)
		b.pressed.connect(_on_answer.bind(i, b))
		grid.add_child(b)
		_option_buttons.append(b)

	# "Lewati >>" di kanan bawah, sejajar tepi kanan panel.
	var skip_row := HBoxContainer.new()
	skip_row.custom_minimum_size = Vector2(PANEL_W, 0)
	skip_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip_row.alignment = BoxContainer.ALIGNMENT_END
	skip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_row.add_child(_skip_button())
	group.add_child(skip_row)

	_reveal(group, image_box)


## Papan hijau tua di atas panel: "Kuis [nama bioma]" + "Soal n dari 5".
func _question_header() -> Control:
	var board := PanelContainer.new()
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := _box(COLOR_DARK_GREEN, 10, 0.0)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	sb.set_border_width_all(2)
	sb.border_color = COLOR_PANEL
	board.add_theme_stylebox_override("panel", sb)

	var v := UI.vbox(0)
	board.add_child(v)
	var title := UI.label("Kuis %s" % String(biome["name"]), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	title.theme_type_variation = &"TitleLabel"
	v.add_child(title)
	v.add_child(UI.label(
		"Soal %d dari %d" % [_index + 1, _questions.size()],
		11, COLOR_SUBTITLE, HORIZONTAL_ALIGNMENT_CENTER
	))
	return board


## Tombol pilihan: kotak huruf A-D di kiri, teks pindah baris otomatis
## (tombol ikut meninggi, tidak terpotong).
func _option_button(i: int, text: String, width: float) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = &"ButtonLong"  # font teks (ZT Nature Medium)
	b.custom_minimum_size = Vector2(width, OPTION_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 13)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(state, Color.WHITE)
	_style_states(b, COLOR_OPTION, COLOR_OPTION_HOVER, COLOR_OPTION_PRESSED, 6,
		LETTER_BOX + 14.0, 8.0, 4.0)

	# Kotak huruf hijau di kiri, tegak di tengah tombol.
	var letter_box := Panel.new()
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = COLOR_LETTER
	lsb.set_corner_radius_all(5)
	letter_box.add_theme_stylebox_override("panel", lsb)
	letter_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	letter_box.anchor_top = 0.5
	letter_box.anchor_bottom = 0.5
	letter_box.offset_left = 5.0
	letter_box.offset_right = 5.0 + LETTER_BOX
	letter_box.offset_top = -LETTER_BOX / 2.0
	letter_box.offset_bottom = LETTER_BOX / 2.0
	b.add_child(letter_box)

	var letter := UI.label(LETTERS[i], 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	letter.theme_type_variation = &"BoldLabel"
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full_rect(letter)
	letter_box.add_child(letter)

	UI.add_hover_motion(b)
	return b


## Tautan "Lewati >>" bergaris bawah.
func _skip_button() -> Button:
	var b := Button.new()
	b.text = "Lewati >>"
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_constant_override("outline_size", 0)
	for state in ["font_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(state, COLOR_SKIP)
	b.add_theme_color_override("font_hover_color", COLOR_DARK_GREEN)
	b.add_theme_color_override("font_hover_pressed_color", COLOR_DARK_GREEN)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 2
	empty.content_margin_right = 2
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, empty)

	var line := ColorRect.new()
	line.color = COLOR_SKIP
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.anchor_top = 1.0
	line.anchor_right = 1.0
	line.anchor_bottom = 1.0
	line.offset_top = -3.0
	line.offset_bottom = -1.5
	b.add_child(line)

	b.pressed.connect(_on_skip)
	UI.add_hover_motion(b)
	return b


## Jawaban dipilih (chosen = indeks pilihan, -1 = dilewati). Skor dan suara
## sama seperti sebelumnya; tampilan langsung berganti ke kartu jawaban.
func _on_answer(chosen: int, _btn: Button = null) -> void:
	if _locked:
		return
	_locked = true

	var correct := int(_questions[_index]["answer"])
	if chosen == correct:
		_correct += 1
		AudioManager.play_sfx(&"quiz_correct")
	else:
		AudioManager.play_sfx(&"quiz_wrong")
	_show_card(chosen)


## "Lewati": dihitung salah (skor tidak bertambah), lalu kartu jawaban salah,
## jadi pemain tetap melihat jawaban yang benar dan penjelasannya.
func _on_skip() -> void:
	_on_answer(-1)


func _next_question() -> void:
	_index += 1
	if _index >= _questions.size():
		_show_score()
	else:
		_show_question()


# ---------------------------------------------------------- kartu jawaban --

## Kartu jawaban benar / salah (bentuk sama, warna beda) + tombol "Lanjut".
func _show_card(chosen: int) -> void:
	_clear_content()
	var q: Dictionary = _questions[_index]
	var correct := int(q["answer"])
	var right := chosen == correct
	var style: Dictionary = CARD_RIGHT if right else CARD_WRONG

	var col := UI.vbox(6)
	_content.add_child(col)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(CARD_W, 0)
	card.add_theme_stylebox_override("panel", _box(style["bg"], 12, CARD_PAD))
	col.add_child(card)

	var v := UI.vbox(6)
	card.add_child(v)

	# Judul: ikon (digambar, bukan glyph font) + teks.
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 7)
	title_row.add_child(MarkIcon.new(right, style["title"], 17.0))
	var title := UI.label("Jawaban Benar!" if right else "Jawaban Salah", 21, style["title"])
	title.theme_type_variation = &"TitleLabel"
	title_row.add_child(title)
	v.add_child(title_row)

	var line := ColorRect.new()
	line.color = style["line"]
	line.custom_minimum_size = Vector2(0, 2)
	v.add_child(line)

	# Isi: gambar objek kecil di kiri, teks di kanan.
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	v.add_child(body)

	var image_box := PanelContainer.new()
	image_box.custom_minimum_size = Vector2(CARD_IMAGE, CARD_IMAGE)
	image_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image_box.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.55), 8, 3.0, false))
	# Soal umum ("image" kosong) dan gambar objek yang filenya belum ada (mis.
	# menunggu desainer) memakai ikon zona bioma. Begitu file ada, langsung dipakai.
	var image_path := String(q.get("image", ""))
	if image_path == "" or not ResourceLoader.exists(image_path):
		image_path = String(biome.get("zone_icon", ""))
	image_box.add_child(_image(image_path, style["title"]))
	body.add_child(image_box)

	var text_w := CARD_W - 2.0 * CARD_PAD - CARD_IMAGE - 10.0
	var texts := UI.vbox(5)
	texts.custom_minimum_size = Vector2(text_w, 0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(texts)

	var shown := correct if not right else chosen
	var answer_text := "%s. %s" % [LETTERS[shown], String(q["options"][shown])]
	var lead := "Jawaban kamu:" if right else "Jawaban yang benar adalah"
	texts.add_child(_answer_line(lead, answer_text, style, text_w))
	texts.add_child(UI.label(
		String(q.get("explanation", "")), 13, style["text"], HORIZONTAL_ALIGNMENT_LEFT, int(text_w)
	))

	var next := _green_button("Lanjut", CARD_BUTTON_H)
	next.pressed.connect(_next_question)
	col.add_child(next)
	next.grab_focus.call_deferred()

	_reveal(col)


## "Jawaban kamu: [jawaban tebal]" dalam satu paragraf yang bisa pindah baris.
func _answer_line(lead: String, answer: String, style: Dictionary, width: float) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(width, 0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_color_override("default_color", style["text"])
	r.add_theme_font_size_override("normal_font_size", 13)
	r.add_theme_font_size_override("bold_font_size", 13)
	var bold := UI.bold_font()
	if bold != null:
		r.add_theme_font_override("bold_font", bold)
	r.text = "%s [b][color=#%s]%s[/color][/b]" % [
		lead, (style["answer"] as Color).to_html(false), answer.replace("[", "[lb]")
	]
	return r


# ------------------------------------------------------------ undian soal --

## Ambil soal untuk satu kuis dari bank soal bioma (`data` = BiomeData.get_biome()):
## - `count` soal berbeda dengan urutan acak;
## - pasangan di "quiz_exclusive_pairs" tidak pernah keluar bersamaan;
## - isi pilihan tiap soal diacak (huruf A-D tetap berurutan di layar).
## Caranya: urutan bank soal diacak, lalu soal diambil dari depan satu per satu;
## soal yang pasangannya sudah terambil dilewati. Hasilnya salinan (data
## BiomeData tidak berubah) dengan "answer" yang sudah menunjuk posisi baru
## jawaban benar. `rng` untuk tes (hasil bisa diulang); kosong = acak biasa.
static func draw_questions(data: Dictionary, count := QUESTIONS_PER_QUIZ,
		rng: RandomNumberGenerator = null) -> Array:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var bank: Array = data.get("quiz", [])
	var partners := exclusive_partners(data)
	var picked: Array[int] = []
	for i in shuffled_order(bank.size(), rng):
		if picked.size() >= count:
			break
		var clash := false
		for other in partners[i]:
			if other in picked:
				clash = true
				break
		if not clash:
			picked.append(i)
	if picked.size() < mini(count, bank.size()):
		push_warning("Kuis %s: hanya %d dari %d soal bisa diambil, cek quiz_exclusive_pairs." % [
			data.get("name", "?"), picked.size(), count])

	var out := []
	for i in picked:
		var q: Dictionary = bank[i]
		out.append(arrange_question(q, i, shuffled_order((q["options"] as Array).size(), rng)))
	return out


## Pasangan terlarang per soal: hasil[i] = indeks (0-based) soal yang tidak boleh
## keluar bersama soal i. Data memakai nomor soal (1 = soal pertama).
static func exclusive_partners(data: Dictionary) -> Array:
	var n := (data.get("quiz", []) as Array).size()
	var partners := []
	for i in n:
		partners.append([])
	for pair in data.get("quiz_exclusive_pairs", []):
		var a := int(pair[0]) - 1
		var b := int(pair[1]) - 1
		if a < 0 or b < 0 or a >= n or b >= n or a == b:
			push_warning("quiz_exclusive_pairs %s tidak valid (bank %d soal)." % [pair, n])
			continue
		partners[a].append(b)
		partners[b].append(a)
	return partners


## Salinan soal dengan pilihan disusun menurut `order`: order[k] = indeks pilihan
## di data yang tampil di posisi k (0 = A). "answer" ikut dipindah supaya tetap
## menunjuk teks jawaban yang benar; "bank_index" = posisi soal di bank (0-based).
static func arrange_question(q: Dictionary, bank_index: int, order: Array) -> Dictionary:
	var out := {}
	for key in q:
		out[key] = q[key]
	var source: Array = q["options"]
	var options := []
	for k in order:
		options.append(source[k])
	out["options"] = options
	out["answer"] = order.find(int(q["answer"]))
	out["bank_index"] = bank_index
	return out


## Urutan 0..n-1 yang diacak (Fisher-Yates) dengan `rng`.
static func shuffled_order(n: int, rng: RandomNumberGenerator) -> Array:
	var order := range(n)
	for i in range(n - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	return order


# ------------------------------------------------------------- pembantu --

## Gambar dari path (dijaga rasionya). File yang tidak ada = placeholder "?"
## (kartu jawaban sudah beralih ke ikon zona lebih dulu; "?" hanya bila ikon
## zona pun tidak ada).
func _image(path: String, mark_color: Color) -> Control:
	if path != "" and ResourceLoader.exists(path):
		var r := TextureRect.new()
		r.texture = load(path) as Texture2D
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return r
	var q := UI.label("?", 30, mark_color, HORIZONTAL_ALIGNMENT_CENTER)
	q.theme_type_variation = &"TitleLabel"
	q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q.modulate.a = 0.55
	return q


## Kotak membulat dengan bayangan lembut (kartu, panel).
func _box(bg: Color, radius: int, pad: float, shadow := true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if shadow:
		sb.shadow_color = SHADOW
		sb.shadow_size = 5
		sb.shadow_offset = Vector2(0, 2)
	return sb


## Tombol hijau tua lebar penuh dengan teks putih (Mulai Kuis, Lanjut, ...).
func _green_button(text: String, height: float) -> Button:
	var b := UI.button(text, 16, Vector2(0, height))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_constant_override("outline_size", 0)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		b.add_theme_color_override(state, Color.WHITE)
	_style_states(b, COLOR_DARK_GREEN, COLOR_DARK_GREEN_HOVER, COLOR_DARK_GREEN_PRESSED, 8,
		10.0, 10.0, 4.0)
	return b


func _style_states(b: Button, normal: Color, hover: Color, pressed: Color, radius: int,
		pad_left: float, pad_right: float, pad_v: float) -> void:
	var colors := {
		"normal": normal, "hover": hover, "pressed": pressed,
		"hover_pressed": pressed, "disabled": normal, "focus": Color(0, 0, 0, 0),
	}
	for state in colors:
		var sb := StyleBoxFlat.new()
		sb.bg_color = colors[state]
		sb.set_corner_radius_all(radius)
		sb.content_margin_left = pad_left
		sb.content_margin_right = pad_right
		sb.content_margin_top = pad_v
		sb.content_margin_bottom = pad_v
		if state != "focus":
			sb.shadow_color = SHADOW
			sb.shadow_size = 3
			sb.shadow_offset = Vector2(0, 2)
		b.add_theme_stylebox_override(state, sb)


## Tampilkan layar baru dengan pudar singkat. Sebelum tampil, kotak gambar soal
## dikecilkan bila isi lebih tinggi dari layar (mis. pilihan 3 baris).
func _reveal(root: Control, image_box: Control = null) -> void:
	root.modulate.a = 0.0
	for i in 2:
		await get_tree().process_frame
	if not is_instance_valid(root) or not root.is_inside_tree():
		return
	if image_box != null:
		var room := get_viewport_rect().size.y - 2.0 * SCREEN_MARGIN
		var over := root.get_combined_minimum_size().y - room
		if over > 0.0:
			image_box.custom_minimum_size.y = maxf(IMAGE_MIN_H, IMAGE_MAX_H - over)
	var tw := root.create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.15)


## Ikon centang / silang di judul kartu, digambar sebagai garis (font Hey Comic
## dan ZT Nature tidak punya karakter ✓ ✗).
class MarkIcon extends Control:
	var _check := true
	var _color := Color.BLACK

	func _init(is_check: bool, color: Color, side: float) -> void:
		_check = is_check
		_color = color
		custom_minimum_size = Vector2(side, side)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size
		var w := maxf(2.0, s.x * 0.2)
		var lines: Array = []
		if _check:
			lines.append(PackedVector2Array([
				Vector2(0.12, 0.55) * s, Vector2(0.4, 0.82) * s, Vector2(0.9, 0.18) * s,
			]))
		else:
			lines.append(PackedVector2Array([Vector2(0.18, 0.18) * s, Vector2(0.82, 0.82) * s]))
			lines.append(PackedVector2Array([Vector2(0.82, 0.18) * s, Vector2(0.18, 0.82) * s]))
		for pts in lines:
			draw_polyline(pts, _color, w, true)
			# Ujung dan sudut membulat.
			for p in pts:
				draw_circle(p, w / 2.0, _color, true, -1.0, true)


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
