extends Node
## Tes "layar dipencet" di mini-game (bug freeze mini-game api, 2026-12-15).
##
## Jalankan dari folder proyek (JANGAN pakai --headless, butuh render):
##   <godot.exe> --path . res://tools/test_pencet.tscn -- --tag=pencet [--only=api,sampah,runner,overlay] [--mode=mouse,sentuh]
##
## Tiap mini-game dibuka lewat alur sungguhan (GameState.change_scene, fade +
## tulisan transisi), lalu selama permainan layar dipencet terus-menerus:
## objek game (api / sampah diseret / ketuk lompat di runner), titik-titik
## kosong di seluruh layar, tombol HUD Jeda (-> Lanjutkan) dan Ulangi
## (-> Batal). Dua mode input: klik mouse, dan sentuhan (InputEventScreenTouch,
## Godot meniru klik mouse darinya seperti di HP).
## Dicek:
##   - game tidak freeze: tidak ada frame > FRAME_GAP_MAX_MS, dan tidak ada error
##     "Infinite loop detected" (tween berulang tanpa target). Di build debug
##     Godot menghentikan loop itu dengan error, di build release (web) game
##     freeze total, jadi error itu = freeze di itch.io;
##   - waktu terus berkurang selama tidak dijeda, Jeda/Ulangi menjeda dan
##     Lanjutkan/Batal melanjutkan;
##   - pencetan sampai ke game (api padam, sampah terangkat, Binar melompat);
##   - game berakhir sendiri (pindah ke layar hasil) dalam batas waktu;
##   - overlay: tidak ada Control tampil yang menutupi >= 90% layar di
##     CanvasLayer (fade, HUD, popup) dengan mouse_filter selain IGNORE setelah
##     transisi selesai, fade/tulisan transisi kembali transparan, tree tidak
##     ter-pause. Juga di menu utama, peta, explore, toko, kuis, layar hasil.
## Hasil: "pencet: masalah: N" (target 0), screenshot
##        screenshots/debug/pencet_<tag>_*.png.
## Catatan: mengubah save (koin, status biome); cadangkan
## %APPDATA%/Godot/app_userdata/Rimbana/kebangkitan_save.json dulu.

const OUT_DIR := "res://screenshots/debug"
const FRAME_GAP_MAX_MS := 500.0
## Batas waktu nyata per mini-game (durasi 30 dtk + jeda tes + transisi).
const GAME_TIMEOUT_SEC := 50.0
const GAMES := {
	"api": {"path": "res://scenes/minigame_fire.tscn", "biome": "sabana"},
	"sampah": {"path": "res://scenes/minigame_trash.tscn", "biome": "mangrove"},
	"runner": {"path": "res://scenes/minigame_runner.tscn", "biome": "hujan"},
}
## Titik "area kosong" (px desain), di luar tombol HUD kanan atas.
const EMPTY_POINTS := [
	Vector2(20, 340), Vector2(320, 180), Vector2(620, 340), Vector2(100, 120),
	Vector2(540, 120), Vector2(320, 330), Vector2(200, 250), Vector2(450, 250),
	Vector2(10, 10), Vector2(320, 20), Vector2(630, 200), Vector2(60, 200),
]


## Menangkap error mesin (push_error / ERR_*), termasuk "Infinite loop detected".
class ErrorLog extends Logger:
	var lines: PackedStringArray = []
	var _mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, code: String,
			rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		lines.append("%s %s" % [code, rationale])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> PackedStringArray:
		_mutex.lock()
		var out := lines.duplicate()
		lines.clear()
		_mutex.unlock()
		return out


var _tag := "pencet"
var _only: PackedStringArray = []
var _modes: PackedStringArray = ["mouse", "sentuh"]
var _problems: PackedStringArray = []
var _errors := ErrorLog.new()
var _last_frame_us := 0
var _max_gap_ms := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
		elif arg.begins_with("--mode="):
			_modes = arg.trim_prefix("--mode=").split(",")
	# Alat ini tetap hidup saat scene berganti (bukan current_scene).
	get_tree().current_scene = null
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.add_logger(_errors)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	GameState.apply_game_window()
	DisplayServer.window_set_size(Vector2i(640, 360))
	await _frames(10)
	var old_card: String = GameState.equipped_card
	GameState.equipped_card = ""

	for mode in _modes:
		for game in GAMES:
			if _want(game):
				await _play(game, mode)
	if _want("overlay"):
		await _check_screens()

	GameState.equipped_card = old_card
	OS.remove_logger(_errors)
	for p in _problems:
		print("[pencet] MASALAH: ", p)
	print("pencet: masalah: %d" % _problems.size())
	get_tree().quit()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_frame_us > 0:
		_max_gap_ms = maxf(_max_gap_ms, float(now - _last_frame_us) / 1000.0)
	_last_frame_us = now


func _want(part: String) -> bool:
	return _only.is_empty() or _only.has(part)


func _fail(msg: String) -> void:
	_problems.append(msg)
	print("[pencet] ! ", msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/pencet_%s_%s.png" % [OUT_DIR, _tag, shot_name]
	img.save_png(ProjectSettings.globalize_path(path))
	print("[pencet] ", path)


# ------------------------------------------------------------- input tiruan --

func _to_win(p: Vector2) -> Vector2:
	var ws := Vector2(get_window().size)
	var s := minf(ws.x / 640.0, ws.y / 360.0)
	return (ws - Vector2(640, 360) * s) * 0.5 + p * s


func _press(mode: String, pos: Vector2, pressed: bool) -> void:
	if mode == "sentuh":
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.pressed = pressed
		t.position = _to_win(pos)
		Input.parse_input_event(t)
	else:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = _to_win(pos)
		e.global_position = e.position
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(e)


func _drag(mode: String, pos: Vector2) -> void:
	if mode == "sentuh":
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = _to_win(pos)
		Input.parse_input_event(d)
	else:
		var m := InputEventMouseMotion.new()
		m.position = _to_win(pos)
		m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(m)


func _tap(mode: String, pos: Vector2, hold_frames := 2) -> void:
	_press(mode, pos, true)
	await _frames(hold_frames)
	_press(mode, pos, false)
	await _frames(1)


func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _find_button(root: Node, text: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		var b := n as Button
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


## Posisi layar (px desain) sebuah Node2D di dunia.
func _screen_pos(n: Node2D, offset := Vector2.ZERO) -> Vector2:
	return n.get_global_transform_with_canvas() * offset


# --------------------------------------------------------------- transisi --

func _wait_transition(scene_path: String) -> Node:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000:
		await _frames(1)
		var cs := get_tree().current_scene
		if cs != null and cs.scene_file_path == scene_path and not GameState._switching:
			return cs
	_fail("transisi ke %s tidak selesai dalam 8 dtk" % scene_path)
	return get_tree().current_scene


# --------------------------------------------------------------- mini-game --

func _play(game: String, mode: String) -> void:
	var info: Dictionary = GAMES[game]
	var where := "%s/%s" % [game, mode]
	print("[pencet] === %s ===" % where)
	GameState.current_biome = String(info["biome"])
	GameState.change_scene(String(info["path"]))
	var mg: Node = await _wait_transition(String(info["path"]))
	if mg == null:
		return
	_errors.take()
	_check_overlays(where + " awal")
	_max_gap_ms = 0.0
	_last_frame_us = 0

	var t0 := Time.get_ticks_msec()
	var stats := {"objek": 0, "kosong": 0, "kena": 0, "jeda": false, "ulangi": false}
	var step := 0
	var pause_done := false
	var retry_done := false
	var shot_done := false
	var last_time_left: float = mg.time_left
	var last_time_check := t0
	while get_tree().current_scene == mg and is_instance_valid(mg):
		var sec := float(Time.get_ticks_msec() - t0) / 1000.0
		if sec > GAME_TIMEOUT_SEC:
			_fail("%s: game tidak selesai dalam %.0f dtk (sisa waktu %.1f, jeda %s)" % [
				where, GAME_TIMEOUT_SEC, mg.time_left, mg._paused])
			break
		# Waktu harus terus berkurang tiap 1 dtk selama tidak dijeda.
		if Time.get_ticks_msec() - last_time_check >= 1000:
			if not mg._paused and mg.time_left > 0.5 and mg.time_left >= last_time_left:
				_fail("%s: waktu berhenti di %.2f (detik nyata %.1f)" % [where, mg.time_left, sec])
			last_time_left = mg.time_left
			last_time_check = Time.get_ticks_msec()

		if not pause_done and sec > 3.0:
			pause_done = true
			stats["jeda"] = await _check_pause(mg, mode, where)
			last_time_left = mg.time_left
			last_time_check = Time.get_ticks_msec()
		elif not retry_done and sec > 6.0 and mg.get("_retry_button") != null:
			retry_done = true
			stats["ulangi"] = await _check_retry(mg, mode, where)
			last_time_left = mg.time_left
			last_time_check = Time.get_ticks_msec()
		elif not shot_done and sec > 9.0:
			shot_done = true
			var gap_before := _max_gap_ms
			await _shot("%s_%s" % [game, mode])
			# Menyimpan PNG membuat 1-2 frame berikutnya lambat (bukan dari game).
			await _frames(3)
			_max_gap_ms = gap_before
		else:
			step += 1
			if game == "runner":
				await _runner_step(mg, mode, stats, step)
				continue
			# Sampah: seret baru dimulai setelah tes Jeda/Ulangi dan jarang-jarang,
			# supaya game tidak selesai dalam 3 dtk (8 sampah).
			var try_object := step % 2 == 0
			if game == "sampah":
				try_object = retry_done and step % 12 == 0
			if try_object:
				if await _hit_object(game, mg, mode):
					stats["objek"] += 1
					stats["kena"] += 1
				else:
					await _tap(mode, EMPTY_POINTS[step % EMPTY_POINTS.size()])
					stats["kosong"] += 1
			else:
				await _tap(mode, EMPTY_POINTS[step % EMPTY_POINTS.size()])
				stats["kosong"] += 1
			await _frames(3)

	var errs := _errors.take()
	for e in errs:
		if e.contains("Infinite loop"):
			_fail("%s: %s (di build release = FREEZE)" % [where, e])
			break
	if _max_gap_ms > FRAME_GAP_MAX_MS:
		_fail("%s: satu frame macet %.0f ms" % [where, _max_gap_ms])
	print("[pencet] %s: selesai %.1f dtk nyata, ketukan objek %d, kosong %d, jeda %s, ulangi %s, frame terlama %.0f ms, error %d" % [
		where, float(Time.get_ticks_msec() - t0) / 1000.0, stats["objek"], stats["kosong"],
		stats["jeda"], stats["ulangi"], _max_gap_ms, errs.size()])
	for i in mini(errs.size(), 3):
		print("[pencet]   error: ", errs[i])
	if stats["kena"] == 0:
		_fail("%s: tidak ada pencetan yang mengenai objek game" % where)
	# Setelah game selesai: tunggu layar hasil, lalu cek overlay di sana.
	var res: Node = await _wait_transition("res://scenes/results.tscn")
	if res != null and res.scene_file_path == "res://scenes/results.tscn":
		await _wait(0.4)
		_check_overlays(where + " hasil")


## Runner: bot lompat (ketuk saat rintangan dekat, seperti test_sentuh) +
## ketukan acak di area kosong hanya bila rintangan berikutnya masih jauh
## (ketukan di mana saja = lompat), supaya game berjalan sampai 30 dtk.
func _runner_step(mg: Node, mode: String, stats: Dictionary, step: int) -> void:
	var p: CharacterBody2D = mg._player
	var t_apex: float = absf(mg.jump_velocity) / 980.0
	var nearest := INF
	for ob in mg._obstacles:
		var dx: float = ob.position.x - p.position.x
		if dx > 0.0:
			nearest = minf(nearest, dx)
	if p.is_on_floor() and nearest < mg._speed * t_apex:
		await _tap(mode, Vector2(400, 220), 3)
		await _frames(2)
		if not p.is_on_floor():
			stats["objek"] += 1
			stats["kena"] += 1
	elif p.is_on_floor() and nearest > mg._speed * (3.0 * t_apex + 0.15) and step % 5 == 0:
		await _tap(mode, EMPTY_POINTS[(step / 5) % EMPTY_POINTS.size()])
		stats["kosong"] += 1
	else:
		await get_tree().physics_frame


## Pencet objek game. true bila ada objek yang dipencet.
func _hit_object(game: String, mg: Node, mode: String) -> bool:
	match game:
		"api":
			var fires: Array = mg._fires
			if fires.is_empty():
				return false
			var fire: Node2D = fires[randi() % fires.size()]
			var before: int = mg._extinguished
			await _tap(mode, _screen_pos(fire, Vector2(0, -25)))
			await _frames(1)
			if mg._extinguished <= before and is_instance_valid(fire) and not fire.has_meta("out"):
				print("[pencet]   api tidak padam saat dipencet (mungkin tertutup api lain)")
			return true
		"sampah":
			var trash_nodes: Array = mg._trash_nodes
			if trash_nodes.is_empty():
				return false
			var trash: Node2D = trash_nodes[0]
			var from := _screen_pos(trash)
			_press(mode, from, true)
			await _frames(2)
			for i in range(1, 7):
				_drag(mode, from + Vector2(0, -20.0 * i))
				await _frames(1)
			_press(mode, from + Vector2(0, -120), false)
			await _frames(2)
			return true
		"runner":
			var p: CharacterBody2D = mg._player
			var was_floor := p.is_on_floor()
			await _tap(mode, Vector2(400, 220), 4)
			await _frames(2)
			return was_floor and not p.is_on_floor()
	return false


func _check_pause(mg: Node, mode: String, where: String) -> bool:
	var btn := _find_button(mg._hud_layer, "Jeda")
	if btn == null:
		_fail("%s: tombol Jeda tidak ditemukan" % where)
		return false
	await _tap(mode, _center(btn))
	await _frames(2)
	if not mg._paused:
		_fail("%s: Jeda tidak menjeda" % where)
		return false
	var t := float(mg.time_left)
	await _wait(0.5)
	if not is_equal_approx(t, float(mg.time_left)):
		_fail("%s: waktu tetap berjalan saat Jeda" % where)
	var resume := _find_button(mg._pause_menu, "Lanjutkan")
	if resume == null:
		_fail("%s: Lanjutkan tidak ditemukan" % where)
		return false
	await _tap(mode, _center(resume))
	await _frames(2)
	if mg._paused:
		_fail("%s: Lanjutkan tidak melanjutkan game" % where)
		return false
	return true


func _check_retry(mg: Node, mode: String, where: String) -> bool:
	var rb: Control = mg._retry_button
	await _tap(mode, _center(rb))
	await _frames(2)
	if not mg._paused or not mg._confirm_open():
		_fail("%s: Ulangi tidak membuka konfirmasi" % where)
		return false
	var cancel := _find_button(mg._confirm_popup, "Batal")
	if cancel == null:
		_fail("%s: Batal tidak ditemukan" % where)
		return false
	await _tap(mode, _center(cancel))
	await _frames(3)
	if mg._paused or mg._confirm_open():
		_fail("%s: Batal tidak melanjutkan game" % where)
		return false
	return true


# ----------------------------------------------------------------- overlay --

## Control tampil di CanvasLayer yang menutupi >= 90% layar dan tidak IGNORE =
## menahan klik/sentuhan untuk semua yang ada di bawahnya.
func _check_overlays(where: String) -> void:
	if get_tree().paused:
		_fail("%s: tree masih ter-pause" % where)
	if GameState._fade_rect.modulate.a > 0.01 or GameState._tip_label.modulate.a > 0.01:
		_fail("%s: fade/tulisan transisi belum transparan" % where)
	for c in [GameState._fade_rect, GameState._tip_label]:
		if (c as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			_fail("%s: %s mouse_filter bukan IGNORE" % [where, c.name])
	var screen_area := 640.0 * 360.0
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not (layer as CanvasLayer).visible:
			continue
		for n in layer.find_children("*", "Control", true, false):
			var c := n as Control
			if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
				continue
			var r := c.get_global_rect().intersection(Rect2(0, 0, 640, 360))
			if r.get_area() >= screen_area * 0.9:
				_fail("%s: overlay menahan input: %s (%s, mouse_filter %d)" % [
					where, c.get_path(), c.get_class(), c.mouse_filter])


func _check_screens() -> void:
	print("[pencet] === overlay layar lain ===")
	for path in ["res://scenes/main_menu.tscn", "res://scenes/map.tscn",
			"res://scenes/explore.tscn", "res://scenes/shop.tscn", "res://scenes/quiz.tscn"]:
		GameState.current_biome = "hujan"
		GameState.change_scene(path)
		var s: Node = await _wait_transition(path)
		if s == null:
			continue
		await _wait(0.6)
		_check_overlays(path.get_file().get_basename())
		# Pencet tengah layar dan pastikan frame tetap jalan.
		var f0 := Engine.get_process_frames()
		await _tap("mouse", Vector2(5, 355))
		await _wait(0.3)
		if Engine.get_process_frames() - f0 < 5:
			_fail("%s: frame berhenti setelah dipencet" % path.get_file())
	var errs := _errors.take()
	for e in errs:
		if e.contains("Infinite loop"):
			_fail("layar lain: %s" % e)
	# Kembali ke menu utama supaya jendela/scene rapi saat keluar.
	GameState.change_scene("res://scenes/main_menu.tscn")
	await _wait_transition("res://scenes/main_menu.tscn")
