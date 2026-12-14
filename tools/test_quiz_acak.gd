extends Node
## Tes otomatis pengacakan kuis (quiz.gd: draw_questions()).
##
## Jalankan dari folder proyek (tidak butuh render, boleh --headless):
##   <godot.exe> --path . res://tools/test_quiz_acak.tscn
##   <godot.exe> --path . res://tools/test_quiz_acak.tscn -- --soal=C:/path/soal_kuis.txt
## Opsi: --soal=<path> cocokkan bank soal dengan dokumen teks soal dari tim;
##       --seed=<angka> ulangi undian yang sama (seed dicetak di awal).
##
## Yang dicek, per bioma:
## 1) Data: 4 pilihan berbeda, "answer" 0-3, soal tidak ganda, pasangan valid.
## 2) Semua kemungkinan (dihitung lengkap, bukan acak): setiap kumpulan soal yang
##    tidak bisa ditambah lagi tanpa melanggar pasangan berisi >= 5 soal, jadi
##    pengambilan 5 soal tidak pernah gagal apa pun hasil acaknya; setiap soal ada
##    di minimal satu kuis yang sah.
## 3) Undian UNDIAN kali: tepat 5 soal, tidak ganda, tanpa pasangan terlarang,
##    setiap soal pernah muncul (dan pernah di urutan 1-5), jawaban benar setelah
##    diacak menunjuk teks yang sama dengan data, isi pilihan tetap sama, posisi
##    jawaban benar tiap soal pernah di A, B, C, dan D. Sebaran kemunculan tiap
##    soal harus di antara BATAS_BAWAH dan BATAS_ATAS (rata-rata = 50%).
## 4) Scene kuis sungguhan: klik jawaban benar 5x = 5 benar (3 bintang), salah
##    semua = 0, "Ulangi" mengundi ulang. Tidak menyimpan save (_scored = true).
## Hasil akhir: "kuis acak: masalah: N" (target 0), lalu game keluar sendiri.

const QUIZ_SCENE := "res://scenes/quiz.tscn"
const Quiz := preload("res://scripts/quiz.gd")
const UNDIAN := 1000
## Batas sebaran kemunculan tiap soal (persen kuis yang memuat soal itu).
## Rata-rata = 5 dari 10 = 50%; soal boleh 0,5x-1,5x rata-rata.
const BATAS_BAWAH := 0.5
const BATAS_ATAS := 1.5
const LETTERS := ["A", "B", "C", "D"]

var _problems := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var seed_arg := _arg("seed")
	if seed_arg != "":
		_rng.seed = int(seed_arg)
	else:
		_rng.randomize()
	print("[kuis acak] seed = %d" % _rng.seed)

	for biome_id in BiomeData.biome_ids():
		var data := BiomeData.get_biome(biome_id)
		_check_data(biome_id, data)
		_check_all_combinations(biome_id, data)
		_check_draws(biome_id, data)

	var doc := _arg("soal")
	if doc != "":
		_check_against_doc(doc)

	for biome_id in ["hujan", "sabana"]:
		await _check_scene(biome_id)

	print("[kuis acak] selesai, kuis acak: masalah: %d" % _problems)
	# Tunggu SFX benar/salah dan tween bintang papan skor selesai; keluar
	# seketika kadang memunculkan peringatan "leaked"/"still in use".
	await get_tree().create_timer(1.5).timeout
	get_tree().quit()


# ------------------------------------------------------------------ data --

func _check_data(biome_id: String, data: Dictionary) -> void:
	var bank: Array = data["quiz"]
	var seen := {}
	for i in bank.size():
		var q: Dictionary = bank[i]
		var where := "%s soal %d" % [biome_id, i + 1]
		var opts: Array = q.get("options", [])
		if opts.size() != 4:
			_report(where, "pilihan %d, harus 4" % opts.size())
		var unique := {}
		for o in opts:
			unique[String(o)] = true
		if unique.size() != opts.size():
			_report(where, "ada pilihan dengan teks sama (penilaian setelah diacak jadi rancu)")
		var ans := int(q.get("answer", -1))
		if ans < 0 or ans >= opts.size():
			_report(where, "answer %d di luar pilihan" % ans)
		if String(q.get("q", "")) == "" or String(q.get("explanation", "")) == "":
			_report(where, "teks soal atau penjelasan kosong")
		if not q.has("image"):
			_report(where, "key \"image\" tidak ada")
		if seen.has(q.get("q", "")):
			_report(where, "teks soal sama dengan soal %d" % seen[q["q"]])
		seen[q.get("q", "")] = i + 1
	for pair in data.get("quiz_exclusive_pairs", []):
		var a := int(pair[0])
		var b := int(pair[1])
		if a < 1 or b < 1 or a > bank.size() or b > bank.size() or a == b:
			_report(biome_id, "pasangan terlarang %s tidak valid" % [pair])


# ---------------------------------------------------- semua kemungkinan --

## Hitung lengkap semua kumpulan soal (2^n). Undian mengambil soal dari depan
## urutan acak dan melewati soal yang pasangannya sudah terambil, jadi undian
## hanya bisa gagal bila ada kumpulan "mentok" (tidak bisa ditambah) yang isinya
## kurang dari 5. Setiap kumpulan mentok bisa terjadi dari urutan acak tertentu.
func _check_all_combinations(biome_id: String, data: Dictionary) -> void:
	var bank: Array = data["quiz"]
	var n := bank.size()
	var count := mini(Quiz.QUESTIONS_PER_QUIZ, n)
	var partners := Quiz.exclusive_partners(data)
	var clash_mask: Array[int] = []
	for i in n:
		var m := 0
		for p in partners[i]:
			m |= 1 << int(p)
		clash_mask.append(m)

	var valid_sets := 0
	var stuck_small := 0
	var smallest_stuck := n
	var covered := 0
	for mask in range(1 << n):
		var ok := true
		for i in n:
			if mask & (1 << i) and mask & clash_mask[i]:
				ok = false
				break
		if not ok:
			continue
		var size := _popcount(mask)
		if size == count:
			valid_sets += 1
			covered |= mask
		# Mentok = tidak ada soal di luar kumpulan yang bisa ditambahkan.
		var stuck := true
		for i in n:
			if not (mask & (1 << i)) and not (mask & clash_mask[i]):
				stuck = false
				break
		if stuck:
			smallest_stuck = mini(smallest_stuck, size)
			if size < count:
				stuck_small += 1
	if stuck_small > 0:
		_report(biome_id, "%d kombinasi membuat undian mentok di bawah %d soal" % [stuck_small, count])
	for i in n:
		if not (covered & (1 << i)):
			_report(biome_id, "soal %d tidak pernah bisa muncul" % (i + 1))
	print("[kuis acak] %s: %d soal, %d kuis sah (%d soal), kumpulan mentok terkecil = %d soal, gagal = %d" % [
		biome_id, n, valid_sets, count, smallest_stuck, stuck_small])


# ---------------------------------------------------------------- undian --

func _check_draws(biome_id: String, data: Dictionary) -> void:
	var bank: Array = data["quiz"]
	var n := bank.size()
	var count := mini(Quiz.QUESTIONS_PER_QUIZ, n)
	var partners := Quiz.exclusive_partners(data)
	var appear: Array[int] = []
	appear.resize(n)
	appear.fill(0)
	var answer_pos := [0, 0, 0, 0]
	# Per soal: posisi jawaban benar (A-D) dan urutan soal (1-5) yang pernah terjadi.
	var pos_seen := []
	var slot_seen := []
	for i in n:
		pos_seen.append({})
		slot_seen.append({})
	var errors := 0

	for t in UNDIAN:
		var drawn := Quiz.draw_questions(data, Quiz.QUESTIONS_PER_QUIZ, _rng)
		if drawn.size() != count:
			errors += 1
			_report_once(errors, biome_id, "undian %d: %d soal, harus %d" % [t, drawn.size(), count])
			continue
		var idx := []
		for slot in drawn.size():
			var q: Dictionary = drawn[slot]
			var b := int(q["bank_index"])
			var src: Dictionary = bank[b]
			idx.append(b)
			appear[b] += 1
			slot_seen[b][slot] = true
			var ans := int(q["answer"])
			var opts: Array = q["options"]
			# Jawaban benar setelah diacak harus menunjuk teks yang sama.
			var want := String(src["options"][int(src["answer"])])
			if ans < 0 or ans >= opts.size() or String(opts[ans]) != want:
				errors += 1
				_report_once(errors, biome_id, "undian %d soal %d: jawaban menunjuk '%s', harus '%s'" % [
					t, b + 1, opts[ans] if ans >= 0 and ans < opts.size() else "?", want])
			# Isi pilihan sama (hanya urutan yang berubah).
			var a1: Array = opts.duplicate()
			var a2: Array = (src["options"] as Array).duplicate()
			a1.sort()
			a2.sort()
			if a1 != a2:
				errors += 1
				_report_once(errors, biome_id, "undian %d soal %d: isi pilihan berubah" % [t, b + 1])
			if String(q["q"]) != String(src["q"]) or String(q["explanation"]) != String(src["explanation"]):
				errors += 1
				_report_once(errors, biome_id, "undian %d soal %d: teks soal/penjelasan berubah" % [t, b + 1])
			if ans >= 0 and ans < 4:
				answer_pos[ans] += 1
				pos_seen[b][ans] = true
		# Tidak ganda.
		var uniq := {}
		for b in idx:
			uniq[b] = true
		if uniq.size() != idx.size():
			errors += 1
			_report_once(errors, biome_id, "undian %d: soal ganda %s" % [t, _numbers(idx)])
		# Tanpa pasangan terlarang.
		for b in idx:
			for p in partners[b]:
				if p in idx:
					errors += 1
					_report_once(errors, biome_id, "undian %d: pasangan terlarang (%d, %d) keluar bersamaan" % [
						t, b + 1, int(p) + 1])

	# Data asli tidak boleh ikut teracak.
	var fresh: Array = BiomeData.get_biome(biome_id)["quiz"]
	for i in n:
		if fresh[i]["options"] != bank[i]["options"] or fresh[i]["answer"] != bank[i]["answer"]:
			_report(biome_id, "data BiomeData soal %d berubah setelah undian" % (i + 1))

	var mean := float(count) / float(n) * 100.0
	print("[kuis acak] %s: %d undian, %d soal per kuis, masalah undian = %d" % [biome_id, UNDIAN, count, errors])
	print("[kuis acak] %s: kemunculan tiap soal (rata-rata %.0f%%, batas %.0f-%.0f%%):" % [
		biome_id, mean, mean * BATAS_BAWAH, mean * BATAS_ATAS])
	var lo := 100.0
	var hi := 0.0
	for i in n:
		var pct := float(appear[i]) / float(UNDIAN) * 100.0
		lo = minf(lo, pct)
		hi = maxf(hi, pct)
		var partner_txt := ""
		if not partners[i].is_empty():
			partner_txt = "  (tidak bersama soal %s)" % ", ".join(_numbers(partners[i]))
		print("    soal %2d  %5.1f%%  %s%s" % [i + 1, pct, "#".repeat(int(round(pct / 2.5))), partner_txt])
		if appear[i] == 0:
			_report(biome_id, "soal %d tidak pernah muncul" % (i + 1))
		elif pct < mean * BATAS_BAWAH or pct > mean * BATAS_ATAS:
			_report(biome_id, "soal %d muncul %.1f%%, di luar batas" % [i + 1, pct])
		if pos_seen[i].size() < 4:
			_report(biome_id, "jawaban soal %d tidak pernah di posisi %s" % [i + 1, _missing(pos_seen[i], 4, true)])
		if slot_seen[i].size() < count:
			_report(biome_id, "soal %d tidak pernah keluar di urutan %s" % [i + 1, _missing(slot_seen[i], count, false)])
	print("[kuis acak] %s: kemunculan terendah %.1f%%, tertinggi %.1f%% (%.2fx)" % [biome_id, lo, hi, hi / maxf(lo, 0.001)])
	var total_ans := float(answer_pos[0] + answer_pos[1] + answer_pos[2] + answer_pos[3])
	print("[kuis acak] %s: posisi jawaban benar A %.1f%%  B %.1f%%  C %.1f%%  D %.1f%%" % [
		biome_id, answer_pos[0] / total_ans * 100.0, answer_pos[1] / total_ans * 100.0,
		answer_pos[2] / total_ans * 100.0, answer_pos[3] / total_ans * 100.0])


# ------------------------------------------------------------- dokumen soal --

## Cocokkan bank soal dengan dokumen teks soal: judul bioma = "name" di
## BiomeData, lalu per soal: "N. soal", "A. .. · B. .. · C. .. · D. ..",
## "Jawaban: X", penjelasan; baris "Pasangan ...: (a, b), ...".
func _check_against_doc(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_report("dokumen", "tidak bisa dibuka: %s" % path)
		return
	var lines := f.get_as_text().replace("\r", "").replace("\ufeff", "").split("\n")
	var by_name := {}
	for id in BiomeData.biome_ids():
		by_name[String(BiomeData.get_biome(id)["name"])] = id
	var re_q := RegEx.create_from_string("^(\\d+)\\. (.+)$")
	var re_opt := RegEx.create_from_string("^[A-D]\\. ")
	var re_ans := RegEx.create_from_string("^Jawaban: ([A-D])$")
	var re_pair := RegEx.create_from_string("\\((\\d+), (\\d+)\\)")
	var docs := {}
	var current := ""
	var i := 0
	while i < lines.size():
		var line := lines[i].strip_edges()
		var m := re_q.search(line)
		if by_name.has(line):
			current = by_name[line]
			docs[current] = {"questions": [], "pairs": []}
		elif line.begins_with("Pasangan") and current != "":
			for pm in re_pair.search_all(line):
				docs[current]["pairs"].append([int(pm.get_string(1)), int(pm.get_string(2))])
		elif m != null and current != "" and i + 3 < lines.size():
			var opts := []
			for part in lines[i + 1].strip_edges().split(" · "):
				opts.append(re_opt.sub(part.strip_edges(), ""))
			var am := re_ans.search(lines[i + 2].strip_edges())
			docs[current]["questions"].append({
				"number": int(m.get_string(1)),
				"q": m.get_string(2),
				"options": opts,
				"answer": LETTERS.find(am.get_string(1)) if am != null else -1,
				"explanation": lines[i + 3].strip_edges(),
			})
			i += 3
		i += 1

	if docs.is_empty():
		_report("dokumen", "tidak ada bioma yang dikenali di %s" % path)
	for biome_id in docs:
		var data := BiomeData.get_biome(biome_id)
		var bank: Array = data["quiz"]
		var qs: Array = docs[biome_id]["questions"]
		var same := 0
		if qs.size() != bank.size():
			_report("dokumen " + biome_id, "dokumen %d soal, data %d soal" % [qs.size(), bank.size()])
		for k in mini(qs.size(), bank.size()):
			var d: Dictionary = qs[k]
			var q: Dictionary = bank[k]
			var where := "dokumen %s soal %d" % [biome_id, k + 1]
			var before := _problems
			if int(d["number"]) != k + 1:
				_report(where, "nomor di dokumen %d" % d["number"])
			if d["q"] != q["q"]:
				_report(where, "teks soal beda:\n  dok : %s\n  data: %s" % [d["q"], q["q"]])
			if d["options"] != Array(q["options"]):
				_report(where, "pilihan beda:\n  dok : %s\n  data: %s" % [d["options"], q["options"]])
			if int(d["answer"]) != int(q["answer"]):
				_report(where, "kunci beda: dokumen %s, data %s" % [
					LETTERS[d["answer"]] if d["answer"] >= 0 else "?", LETTERS[int(q["answer"])]])
			if d["explanation"] != q["explanation"]:
				_report(where, "penjelasan beda:\n  dok : %s\n  data: %s" % [d["explanation"], q["explanation"]])
			if _problems == before:
				same += 1
		var data_pairs: Array = data.get("quiz_exclusive_pairs", [])
		var extra := PackedStringArray()
		for p in docs[biome_id]["pairs"]:
			if not (p in data_pairs or [p[1], p[0]] in data_pairs):
				_report("dokumen " + biome_id, "pasangan %s ada di dokumen tapi tidak di data" % [p])
		for p in data_pairs:
			if not (p in docs[biome_id]["pairs"] or [p[1], p[0]] in docs[biome_id]["pairs"]):
				extra.append("(%d, %d)" % [p[0], p[1]])
		var keys := ""
		for d in qs:
			keys += LETTERS[d["answer"]] if d["answer"] >= 0 else "?"
		print("[kuis acak] dokumen %s: %d/%d soal sama persis (soal, pilihan, kunci, penjelasan); kunci 1-%d = %s; pasangan dokumen %s ada di data%s" % [
			biome_id, same, qs.size(), qs.size(), keys, docs[biome_id]["pairs"],
			("; tambahan di data: " + ", ".join(extra)) if not extra.is_empty() else ""])


# ------------------------------------------------------------ scene kuis --

func _check_scene(biome_id: String) -> void:
	GameState.current_biome = biome_id
	var bank: Array = BiomeData.get_biome(biome_id)["quiz"]
	var quiz := (load(QUIZ_SCENE) as PackedScene).instantiate()
	add_child(quiz)
	await _frames(4)
	if _find_text(quiz, "%d soal singkat" % Quiz.QUESTIONS_PER_QUIZ) == null:
		_report("scene " + biome_id, "intro tidak menulis '%d soal singkat'" % Quiz.QUESTIONS_PER_QUIZ)

	# Putaran 1: klik tombol yang teksnya = jawaban benar menurut data asli.
	quiz._start_quiz()
	await _frames(3)
	var order_1 := _order(quiz)
	for k in quiz._questions.size():
		var q: Dictionary = quiz._questions[k]
		var src: Dictionary = bank[int(q["bank_index"])]
		var want := String(src["options"][int(src["answer"])])
		var hit := -1
		for j in quiz._option_buttons.size():
			if quiz._option_buttons[j].text == want:
				hit = j
		if hit != int(q["answer"]):
			_report("scene " + biome_id, "soal %d: tombol jawaban benar di %d, answer %d" % [k + 1, hit, q["answer"]])
		if hit < 0:
			continue
		quiz._option_buttons[hit].pressed.emit()
		await _frames(2)
		if _find_text(quiz, "Jawaban Benar!") == null:
			_report("scene " + biome_id, "soal %d: kartu 'Jawaban Benar!' tidak tampil" % (k + 1))
		if k == quiz._questions.size() - 1:
			quiz._scored = true  # cegah mark_quiz_done()/save_game()
		quiz._next_question()
		await _frames(2)
	if quiz._correct != Quiz.QUESTIONS_PER_QUIZ or quiz._star_count(quiz._correct, quiz._questions.size()) != 3:
		_report("scene " + biome_id, "jawab benar semua: %d benar" % quiz._correct)

	# Putaran 2 (Ulangi Kuis): klik pilihan yang salah di setiap soal.
	quiz._start_quiz()
	await _frames(3)
	if quiz._score_layer != null:
		_report("scene " + biome_id, "Ulangi: layar skor tidak hilang")
	var order_2 := _order(quiz)
	for k in quiz._questions.size():
		var wrong := (int(quiz._questions[k]["answer"]) + 1) % 4
		quiz._option_buttons[wrong].pressed.emit()
		await _frames(2)
		if _find_text(quiz, "Jawaban Salah") == null:
			_report("scene " + biome_id, "soal %d: kartu 'Jawaban Salah' tidak tampil" % (k + 1))
		if k == quiz._questions.size() - 1:
			quiz._scored = true
		quiz._next_question()
		await _frames(2)
	if quiz._correct != 0:
		_report("scene " + biome_id, "jawab salah semua: %d benar" % quiz._correct)

	# Ulangi lagi beberapa kali: susunan soal harus berganti.
	var orders := {order_1: true, order_2: true}
	for r in 8:
		quiz._start_quiz()
		orders[_order(quiz)] = true
	if orders.size() < 2:
		_report("scene " + biome_id, "Ulangi tidak mengundi ulang (10x susunan sama)")
	print("[kuis acak] scene %s: benar semua = 5/5 (3 bintang), salah semua = 0/5, 10x mulai = %d susunan berbeda, contoh %s | %s" % [
		biome_id, orders.size(), order_1, order_2])
	quiz.queue_free()
	await _frames(2)


## Susunan soal + posisi jawaban, mis. "7C 1A 3D 9B 5B".
func _order(quiz: Node) -> String:
	var parts := PackedStringArray()
	for q in quiz._questions:
		parts.append("%d%s" % [int(q["bank_index"]) + 1, LETTERS[int(q["answer"])]])
	return " ".join(parts)


# ------------------------------------------------------------- pembantu --

func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return ""


func _popcount(x: int) -> int:
	var c := 0
	while x != 0:
		x &= x - 1
		c += 1
	return c


func _numbers(indices: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for i in indices:
		out.append(str(int(i) + 1))
	return out


func _missing(seen: Dictionary, n: int, as_letter: bool) -> String:
	var out := PackedStringArray()
	for i in n:
		if not seen.has(i):
			out.append(LETTERS[i] if as_letter else str(i + 1))
	return ", ".join(out)


func _find_text(root: Node, text: String) -> Node:
	for c in root.get_children():
		if (c is Label and c.text == text) or (c is Button and c.text == text):
			return c
		var deeper := _find_text(c, text)
		if deeper != null:
			return deeper
	return null


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Batasi cetakan masalah undian yang sama (maks 5 baris per bioma).
func _report_once(count: int, where: String, msg: String) -> void:
	if count <= 5:
		_report(where, msg)
	else:
		_problems += 1


func _report(where: String, msg: String) -> void:
	_problems += 1
	push_warning("[kuis acak] %s: %s" % [where, msg])
	print("[MASALAH] %s: %s" % [where, msg])
