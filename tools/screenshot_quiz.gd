extends Node
## Script debug: screenshot layar kuis + cek otomatis teks terpotong.
## Cek layout mencakup 15 soal x (layar soal, kartu benar, kartu salah, Lewati).
##
## Jalankan dari folder proyek (JANGAN pakai --headless, butuh render):
##   <godot.exe> --path . res://tools/screenshot_quiz.tscn
##
## Tidak menyimpan apa pun ke save: _scored diset true sebelum layar skor,
## jadi GameState.mark_quiz_done() / save_game() tidak terpanggil.
## Hasil: screenshots/debug/quiz_intro, quiz_soal_<bioma>, quiz_benar, quiz_salah,
## quiz_lewati, quiz_score_0..5 (.png), lalu game keluar sendiri.

const QUIZ_SCENE := "res://scenes/quiz.tscn"
const OUT_DIR := "res://screenshots/debug"
const WAIT_FRAMES := 12
const SCREEN := Rect2(0, 0, 640, 360)

## Soal yang difoto per bioma: pilihan terpanjang tiap bioma
## (sabana soal 1 = pilihan terpanjang dari 15 soal).
const SHOT_QUESTIONS := {"hujan": 3, "sabana": 0, "mangrove": 2}
## Kartu: benar (gambar objek), salah (soal umum = ikon zona), Lewati
## (sprite belum ada = placeholder "?").
const SHOT_RIGHT := ["hujan", 0]
const SHOT_WRONG := ["sabana", 0]
const SHOT_SKIP := ["mangrove", 1]
## Tunggu pudar masuk layar (0,15 dtk) selesai sebelum memotret.
const FADE_WAIT := 0.35

var _problems := 0


func _ready() -> void:
	GameState.apply_game_window()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await get_tree().process_frame

	var scene := load(QUIZ_SCENE) as PackedScene

	# 1) Cek semua 15 soal: layar soal, kartu benar, kartu salah, dan Lewati.
	for biome_id in BiomeData.biome_ids():
		var quiz := await _spawn(scene, biome_id)
		for i in range(quiz._questions.size()):
			var label := "%s soal %d" % [biome_id, i + 1]
			var answer := int(quiz._questions[i]["answer"])
			var wrong := (answer + 1) % 4
			await _open_question(quiz, i)
			_check(quiz, "%s" % label)
			print("[cek] %-32s tinggi gambar = %.0f px" % [label, _image_height(quiz)])
			quiz._on_answer(answer, quiz._option_buttons[answer])
			await _settle()
			_check(quiz, "%s (kartu benar)" % label)
			await _open_question(quiz, i)
			quiz._on_answer(wrong, quiz._option_buttons[wrong])
			await _settle()
			_check(quiz, "%s (kartu salah)" % label)
			await _open_question(quiz, i)
			quiz._on_skip()
			await _settle()
			_check(quiz, "%s (Lewati)" % label)
		quiz.queue_free()
		await get_tree().process_frame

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

	# 3) Screenshot: intro, soal per bioma, kartu benar/salah/Lewati, skor.
	var q := await _spawn(scene, "hujan")
	await get_tree().create_timer(FADE_WAIT).timeout
	await _shot("quiz_intro")
	for biome_id in SHOT_QUESTIONS:
		q.queue_free()
		q = await _spawn(scene, biome_id)
		await _open_question(q, SHOT_QUESTIONS[biome_id])
		await get_tree().create_timer(FADE_WAIT).timeout
		await _shot("quiz_soal_%s" % biome_id)

	for shot in [["quiz_benar", SHOT_RIGHT], ["quiz_salah", SHOT_WRONG], ["quiz_lewati", SHOT_SKIP]]:
		var where: Array = shot[1]
		q.queue_free()
		q = await _spawn(scene, where[0])
		await _open_question(q, where[1])
		var ans := int(q._questions[where[1]]["answer"])
		match shot[0]:
			"quiz_benar": q._on_answer(ans, q._option_buttons[ans])
			"quiz_salah": q._on_answer((ans + 1) % 4, q._option_buttons[(ans + 1) % 4])
			_: q._on_skip()
		await _settle()
		await get_tree().create_timer(FADE_WAIT).timeout
		await _shot(shot[0])

	# Layar skor untuk 0-5 benar. Aturan: 0-1 = 0 bintang (kalah: 2 tombol +
	# baris syarat lulus), 2-3 = 1, 4 = 2, 5 = 3 bintang.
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


func _open_question(quiz: Control, i: int) -> void:
	quiz._index = i
	quiz._show_question()
	await _settle()


## Tinggi kotak gambar soal (mengecil bila pilihan panjang).
func _image_height(quiz: Control) -> float:
	for c in _all_controls(quiz._content):
		if c is PanelContainer and c.get_child_count() > 0 and c.get_child(0) is TextureRect:
			return c.size.y
	return -1.0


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
	print("[cek] %-32s tepi bawah = %.0f px" % [where, bottom])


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
