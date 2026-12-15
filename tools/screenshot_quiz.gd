extends Node
## Script debug: screenshot layar kuis + cek otomatis teks terpotong.
## Cek layout mencakup semua soal di bank (Hutan Hujan 10, Sabana 10, Mangrove 5):
## layar soal dalam 3 susunan baris grid 2x2 (isi pilihan diacak di game, jadi
## dua pilihan panjang bisa sebaris atau beda baris), kartu benar, kartu salah,
## dan Lewati. Pengacakan sendiri dites di tools/test_quiz_acak.tscn.
##
## Jalankan dari folder proyek (JANGAN pakai --headless, butuh render):
##   <godot.exe> --path . res://tools/screenshot_quiz.tscn
##
## Tidak menyimpan apa pun ke save: _scored diset true sebelum layar skor,
## jadi GameState.mark_quiz_done() / save_game() tidak terpanggil.
## Hasil (screenshots/debug/, .png): quiz_intro, quiz_soal_<bioma> (susunan
## tertinggi bioma itu), quiz_terpanjang (tertinggi dari semua bioma),
## quiz_kartu_terpanjang (kartu salah tertinggi), quiz_baru_<bioma>_<n>_soal dan
## _kartu (soal baru, pilihan diacak), quiz_benar, quiz_salah, quiz_lewati,
## quiz_score_0..5, lalu game keluar sendiri.

const Quiz := preload("res://scripts/quiz.gd")
const QUIZ_SCENE := "res://scenes/quiz.tscn"
const OUT_DIR := "res://screenshots/debug"
const WAIT_FRAMES := 12
const SCREEN := Rect2(0, 0, 640, 360)
const LETTERS := ["A", "B", "C", "D"]

## Susunan pilihan untuk cek layout: indeks pilihan data di posisi A, B, C, D.
## Kolom grid sama lebar, jadi tinggi hanya bergantung pada pilihan mana yang
## sebaris: AB|CD, AC|BD, AD|BC (semua kemungkinan).
const ARRANGEMENTS := [[0, 1, 2, 3], [0, 2, 1, 3], [0, 3, 1, 2]]
## Kartu (nomor soal, 1 = soal pertama di bank): benar (gambar objek), salah
## (soal umum = ikon zona), Lewati (sprite rumput_gajah.png belum ada = ikon zona).
const SHOT_RIGHT := ["hujan", 4]
const SHOT_WRONG := ["sabana", 1]
const SHOT_SKIP := ["sabana", 6]
## Soal baru (nomor 6-10) yang difoto: layar soal + kartu "benar"/"salah".
const SHOT_NEW := [["hujan", 7, "salah"], ["sabana", 10, "benar"], ["sabana", 6, "benar"]]
## Seed acak pilihan untuk foto soal baru (hasil sama setiap dijalankan).
const SHOT_SEED := 2026
## Tunggu pudar masuk layar (0,15 dtk) selesai sebelum memotret.
const FADE_WAIT := 0.35

var _problems := 0


func _ready() -> void:
	GameState.apply_game_window()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await get_tree().process_frame

	var scene := load(QUIZ_SCENE) as PackedScene

	# 1) Cek semua soal: layar soal (3 susunan baris), kartu benar, kartu salah, Lewati.
	var worst := {}  # bioma -> {"grid", "n", "order"}: grid pilihan tertinggi
	var worst_all := {"grid": -1.0}
	var worst_card := {"h": -1.0}
	var checked := 0
	for biome_id in BiomeData.biome_ids():
		var quiz := await _spawn(scene, biome_id)
		var bank: Array = quiz.biome["quiz"]
		for i in range(bank.size()):
			var label := "%s soal %d" % [biome_id, i + 1]
			for order in ARRANGEMENTS:
				await _open(quiz, Quiz.arrange_question(bank[i], i, order))
				var tag := "%s %s" % [label, _rows(order)]
				_check(quiz, tag)
				checked += 1
				var grid_h := _grid_height(quiz)
				print("[cek] %-34s grid pilihan = %.0f px, gambar = %.0f px" % [tag, grid_h, _image_height(quiz)])
				if grid_h > float(worst.get(biome_id, {"grid": -1.0})["grid"]):
					worst[biome_id] = {"grid": grid_h, "n": i + 1, "order": order}
				if grid_h > float(worst_all["grid"]):
					worst_all = {"grid": grid_h, "n": i + 1, "order": order, "biome": biome_id}

			var q0 := Quiz.arrange_question(bank[i], i, ARRANGEMENTS[0])
			var answer := int(q0["answer"])
			var wrong := (answer + 1) % 4
			await _open(quiz, q0)
			quiz._on_answer(answer, quiz._option_buttons[answer])
			await _settle()
			_check(quiz, "%s (kartu benar)" % label)
			await _open(quiz, q0)
			quiz._on_answer(wrong, quiz._option_buttons[wrong])
			await _settle()
			_check(quiz, "%s (kartu salah)" % label)
			_check_card_image(quiz, label, bank[i])
			var card_h := _content_height(quiz)
			if card_h > float(worst_card["h"]):
				worst_card = {"h": card_h, "n": i + 1, "biome": biome_id}
			await _open(quiz, q0)
			quiz._on_skip()
			await _settle()
			_check(quiz, "%s (Lewati)" % label)
			checked += 3
		quiz.queue_free()
		await get_tree().process_frame
	print("[cek] %d layar dicek" % checked)

	# 2) Lewati = salah: skor tidak bertambah, kartu salah, klik ganda diabaikan.
	var sk := await _spawn(scene, "hujan")
	sk._start_quiz()
	await _settle()
	sk._on_skip()
	sk._on_skip()
	sk._on_answer(int(sk._questions[0]["answer"]))
	await _settle()
	if sk._correct != 0:
		_report("Lewati", "skor bertambah jadi %d" % sk._correct)
	if _find_text(sk._content, "Jawaban Salah") == null:
		_report("Lewati", "kartu salah tidak tampil")
	if _find_text(sk._content, "Lanjut") == null:
		_report("Lewati", "tombol Lanjut tidak ada")
	sk._next_question()
	await _settle()
	if sk._index != 1 or sk._option_buttons.size() != 4:
		_report("Lewati", "Lanjut tidak membuka soal 2 (index %d)" % sk._index)
	print("[cek] Lewati: skor %d, index %d" % [sk._correct, sk._index])
	sk.queue_free()
	await get_tree().process_frame

	# 3) Screenshot: intro, soal tertinggi per bioma, soal baru, kartu, skor.
	var q := await _spawn(scene, "hujan")
	await get_tree().create_timer(FADE_WAIT).timeout
	await _shot("quiz_intro")

	var tallest := []
	for biome_id in worst:
		tallest.append(["quiz_soal_%s" % biome_id, biome_id, worst[biome_id]])
	tallest.append(["quiz_terpanjang", worst_all["biome"], worst_all])
	for shot in tallest:
		var w: Dictionary = shot[2]
		q.queue_free()
		q = await _spawn(scene, shot[1])
		var idx := int(w["n"]) - 1
		await _open(q, Quiz.arrange_question(q.biome["quiz"][idx], idx, w["order"]))
		await get_tree().create_timer(FADE_WAIT).timeout
		print("[screenshot_quiz] %s = %s soal %d, %s, grid pilihan %.0f px, gambar %.0f px" % [
			shot[0], shot[1], w["n"], _rows(w["order"]), w["grid"], _image_height(q)])
		await _shot(shot[0])

	# Kartu salah tertinggi (jawaban benar + penjelasan terpanjang).
	q.queue_free()
	q = await _spawn(scene, worst_card["biome"])
	var ci := int(worst_card["n"]) - 1
	await _open(q, Quiz.arrange_question(q.biome["quiz"][ci], ci, ARRANGEMENTS[0]))
	var ca := int(q._questions[0]["answer"])
	q._on_answer((ca + 1) % 4, q._option_buttons[(ca + 1) % 4])
	await _settle()
	await get_tree().create_timer(FADE_WAIT).timeout
	print("[screenshot_quiz] quiz_kartu_terpanjang = %s soal %d, tinggi %.0f px" % [
		worst_card["biome"], worst_card["n"], worst_card["h"]])
	await _shot("quiz_kartu_terpanjang")

	# Soal baru: pilihan diacak memakai kode game (arrange_question + shuffled_order).
	var rng := RandomNumberGenerator.new()
	rng.seed = SHOT_SEED
	for shot in SHOT_NEW:
		var biome_id: String = shot[0]
		var idx := int(shot[1]) - 1
		q.queue_free()
		q = await _spawn(scene, biome_id)
		var src: Dictionary = q.biome["quiz"][idx]
		var arranged := Quiz.arrange_question(src, idx, Quiz.shuffled_order(4, rng))
		await _open(q, arranged, 1)
		await get_tree().create_timer(FADE_WAIT).timeout
		var base := "quiz_baru_%s_%d" % [biome_id, idx + 1]
		var ans := int(arranged["answer"])
		print("[screenshot_quiz] %s: pilihan data %s jadi %s, jawaban benar di %s (data %s)" % [
			base, src["options"], arranged["options"], LETTERS[ans], LETTERS[int(src["answer"])]])
		await _shot(base + "_soal")
		var pick := ans if shot[2] == "benar" else (ans + 1) % 4
		q._on_answer(pick, q._option_buttons[pick])
		await _settle()
		await get_tree().create_timer(FADE_WAIT).timeout
		_check(q, base + " kartu")
		await _shot(base + "_kartu")

	for shot in [["quiz_benar", SHOT_RIGHT], ["quiz_salah", SHOT_WRONG], ["quiz_lewati", SHOT_SKIP]]:
		var where: Array = shot[1]
		q.queue_free()
		q = await _spawn(scene, where[0])
		var idx := int(where[1]) - 1
		await _open(q, Quiz.arrange_question(q.biome["quiz"][idx], idx, ARRANGEMENTS[0]))
		var ans := int(q._questions[0]["answer"])
		match shot[0]:
			"quiz_benar": q._on_answer(ans, q._option_buttons[ans])
			"quiz_salah": q._on_answer((ans + 1) % 4, q._option_buttons[(ans + 1) % 4])
			_: q._on_skip()
		await _settle()
		await get_tree().create_timer(FADE_WAIT).timeout
		await _shot(shot[0])

	# Layar skor untuk 0-5 benar dari kuis sungguhan (5 soal hasil undian).
	# Aturan: 0-1 = 0 bintang (kalah: 2 tombol + baris syarat lulus), 2-3 = 1,
	# 4 = 2, 5 = 3 bintang.
	q._start_quiz()
	q._scored = true
	for correct in range(0, q._questions.size() + 1):
		q._correct = correct
		q._show_score()
		await get_tree().create_timer(1.2).timeout
		await _settle()
		_check(q, "layar skor %d benar" % correct)
		print("[screenshot_quiz] %d benar -> %d bintang" % [
			correct, q._star_count(correct, q._questions.size())])
		await _shot("quiz_score_%d" % correct)

	print("[screenshot_quiz] selesai, masalah layout: %d" % _problems)
	get_tree().quit()


## Tampilkan satu soal sebagai soal ke-(slot+1) dari 5, sama seperti di game.
func _open(quiz: Control, question: Dictionary, slot := 0) -> void:
	var list := []
	list.resize(Quiz.QUESTIONS_PER_QUIZ)
	list.fill(question)
	quiz._questions = list
	quiz._index = slot
	quiz._show_question()
	await _settle()


## Kartu jawaban harus selalu bergambar: gambar objek bila filenya ada, selain
## itu ikon zona bioma (soal umum atau sprite yang belum ada). Tidak boleh "?".
func _check_card_image(quiz: Control, label: String, src: Dictionary) -> void:
	var path := String(src.get("image", ""))
	var want := path if path != "" and ResourceLoader.exists(path) else String(quiz.biome["zone_icon"])
	var shown := ""
	for c in _all_controls(quiz._content):
		if c is PanelContainer and c.get_child_count() > 0 and c.get_child(0) is TextureRect:
			shown = (c.get_child(0) as TextureRect).texture.resource_path
	if _find_text(quiz._content, "?") != null:
		_report(label, "kartu menampilkan \"?\"")
	elif shown != want:
		_report(label, "gambar kartu %s, harus %s" % [shown, want])
	elif path != "" and want != path:
		print("[cek] %-34s gambar %s belum ada -> ikon zona" % [label, path.get_file()])


## "baris AB|CD": huruf pilihan di DATA yang tampil sebaris.
func _rows(order: Array) -> String:
	return "baris %s%s|%s%s" % [LETTERS[order[0]], LETTERS[order[1]], LETTERS[order[2]], LETTERS[order[3]]]


## Tinggi kotak gambar soal (mengecil bila pilihan panjang).
func _image_height(quiz: Control) -> float:
	for c in _all_controls(quiz._content):
		if c is PanelContainer and c.get_child_count() > 0 and c.get_child(0) is TextureRect:
			return c.size.y
	return -1.0


## Tinggi grid 2x2 pilihan.
func _grid_height(quiz: Control) -> float:
	for c in _all_controls(quiz._content):
		if c is GridContainer:
			return c.size.y
	return -1.0


## Tinggi isi layar (kartu + tombol Lanjut).
func _content_height(quiz: Control) -> float:
	if quiz._content.get_child_count() == 0:
		return -1.0
	return (quiz._content.get_child(0) as Control).size.y


func _find_text(root: Node, text: String) -> Control:
	for c in _all_controls(root):
		if (c is Label and (c as Label).text == text) or (c is Button and (c as Button).text == text):
			return c
	return null


func _spawn(scene: PackedScene, biome_id: String) -> Control:
	GameState.current_biome = biome_id
	var quiz := scene.instantiate() as Control
	add_child(quiz)
	await _settle()
	return quiz


func _settle() -> void:
	for i in WAIT_FRAMES:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [OUT_DIR, shot_name]
	var err := get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("[screenshot_quiz] %s -> %s" % [path, error_string(err)])


## Laporkan kontrol yang keluar layar atau lebih kecil dari ukuran minimumnya.
func _check(quiz: Control, where: String) -> void:
	var bottom := 0.0
	var controls := _all_controls(quiz._content)
	# Layar skor dibangun di lapisan terpisah (ScoreLayer).
	if quiz._score_layer != null:
		controls.append_array(_all_controls(quiz._score_layer))
	for c in controls:
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		bottom = maxf(bottom, r.end.y)
		if r.position.x < -0.5 or r.position.y < -0.5 or r.end.x > SCREEN.end.x + 0.5 or r.end.y > SCREEN.end.y + 0.5:
			_report(where, "%s keluar layar %s" % [_desc(c), r])
		var min_size := c.get_combined_minimum_size()
		if c.size.x + 0.5 < min_size.x or c.size.y + 0.5 < min_size.y:
			_report(where, "%s terpotong: size %s < min %s" % [_desc(c), c.size, min_size])
	print("[cek] %-34s tepi bawah = %.0f px" % [where, bottom])


func _all_controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	for child in root.get_children():
		if child is Control:
			out.append(child)
		out.append_array(_all_controls(child))
	return out


func _desc(c: Control) -> String:
	var t := ""
	if c is Label:
		t = (c as Label).text
	elif c is Button:
		t = (c as Button).text
	return "%s '%s'" % [c.get_class(), t.left(40)]


func _report(where: String, msg: String) -> void:
	_problems += 1
	push_warning("[screenshot_quiz] %s: %s" % [where, msg])
	print("[MASALAH] %s: %s" % [where, msg])
