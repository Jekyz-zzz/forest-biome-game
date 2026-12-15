extends Node
## Tes kontrol sentuh (branch zahy-kontrol-sentuh).
##
## Jalankan dari folder proyek (JANGAN pakai --headless, butuh render):
##   <godot.exe> --path . res://tools/test_sentuh.tscn -- --tag=sentuh [--only=jelajah,runner,layout,audit]
##
## Jendela dibuat 640x360 (layar desain 1:1). Simulasi sentuh dari mouse
## (Input.emulate_touch_from_mouse) aktif: semua ketukan dikirim sebagai klik
## mouse lewat Input.parse_input_event lalu Godot mengubahnya jadi sentuhan
## (indeks 0), persis seperti jari pertama di HP. Jari kedua (multitouch)
## dikirim langsung sebagai InputEventScreenTouch indeks 1.
##
## Bagian:
##   jelajah : Hutan Hujan dari start sampai gerbang HANYA lewat tombol sentuh.
##             Tombol muncul setelah sentuhan pertama dan hilang setelah tombol
##             keyboard; objek pertama tidak terpicu di start (x 200); tiap objek
##             membuka gelembung, gelembung dilanjutkan lewat tombol Lanjut dan
##             lewat ketukan di gelembung, lalu tertutup saat Binar pergi; jalan
##             sambil lompat (dua jari); jari digeser dari kanan ke kiri ikut
##             berbalik; tombol yang menimpa Binar transparan tapi tetap
##             berfungsi; Jeda / Lanjutkan / Pengaturan / Cara Main / X lewat
##             ketukan; gerbang membuka popup dan tombol sentuh disembunyikan.
##   runner  : menang di runner hanya dengan ketukan di area permainan (target
##             0 tabrakan); ketukan di tombol Jeda tidak membuat Binar melompat.
##   layout  : screenshot 640x360 (explore + tombol, gelembung, menu Jeda,
##             runner, Cara Main versi sentuh). Dicek: tombol di dalam layar,
##             cukup besar, tidak saling tumpang, tidak menutupi HUD, teks
##             petunjuk, gelembung, atau Binar (di start dan di tiap objek);
##             kamera di start tanpa sisi hitam; teks petunjuk versi sentuh.
##   respons : tombol sentuh harus terasa sama persis dengan keyboard. Per frame
##             fisika direkam jeda tekan -> Binar mulai bergerak / melompat dan
##             lepas -> Binar berhenti, untuk keyboard, sentuhan asli (jari), dan
##             sentuhan tiruan dari mouse. Juga tekanan 1 dan 2 frame, dan spam
##             10x tekan-lepas (selang 3-5 frame). Semua angka harus sama dengan
##             keyboard.
##   audit   : semua tombol yang tampil di tiap layar (explore + popup, mini-game,
##             peta, menu utama, toko, kuis, hasil, intro, Pengaturan) punya area
##             sentuh >= UI.TOUCH_MIN dan area itu tidak masuk ke tombol lain.
## Hasil: screenshots/debug/sentuh_<tag>_<nama>.png dan
##        "sentuh: masalah layout: N" (target 0).
## Catatan: mengubah save (bubble_tutorial_seen, kuis, peta); cadangkan
## %APPDATA%/Godot/app_userdata/Rimbana/kebangkitan_save.json dulu.

const OUT_DIR := "res://screenshots/debug"
const SCREEN := Rect2(0, 0, 640, 360)
## Ukuran gambar tombol jalan/lompat minimal (px desain): 44 dp di HP dengan
## faktor skala terkecil ±0,92 (tinggi layar 330 dp / 360).
const PAD_MIN := 48.0
const EDGE_MIN := 12.0

var _tag := "sentuh"
var _only: PackedStringArray = []
var _problems: PackedStringArray = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	GameState.apply_game_window()
	DisplayServer.window_set_size(Vector2i(640, 360))
	Input.emulate_touch_from_mouse = true
	for i in 12:
		await get_tree().process_frame
	var old_card: String = GameState.equipped_card
	var old_biome: String = GameState.current_biome
	var old_tutorial: bool = GameState.bubble_tutorial_seen
	GameState.equipped_card = ""

	if _want("jelajah"): await _check_jelajah()
	if _want("runner"): await _check_runner()
	if _want("layout"): await _check_layout()
	if _want("audit"): await _check_audit()
	if _want("respons"): await _check_respons()

	GameState.equipped_card = old_card
	GameState.current_biome = old_biome
	GameState.bubble_tutorial_seen = old_tutorial
	for p in _problems:
		print("[sentuh] MASALAH: ", p)
	print("sentuh: masalah layout: %d" % _problems.size())
	get_tree().quit()


func _want(part: String) -> bool:
	return _only.is_empty() or _only.has(part)


func _fail(msg: String) -> void:
	_problems.append(msg)
	print("[sentuh] ! ", msg)


func _shot(shot_name: String) -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/sentuh_%s_%s.png" % [OUT_DIR, _tag, shot_name]
	img.save_png(ProjectSettings.globalize_path(path))
	print("[sentuh] ", path, " ", img.get_size())
	return img


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _rs(r: Rect2) -> String:
	return "(%.0f,%.0f %.0fx%.0f)" % [r.position.x, r.position.y, r.size.x, r.size.y]


# ------------------------------------------------------------- input tiruan --

## Titik desain 640x360 -> titik jendela (stretch canvas_items, rasio dijaga).
func _to_win(p: Vector2) -> Vector2:
	var ws := Vector2(get_window().size)
	var s := minf(ws.x / 640.0, ws.y / 360.0)
	var off := (ws - Vector2(640, 360) * s) * 0.5
	return off + p * s


func _mouse(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = _to_win(pos)
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)


func _mouse_drag(from: Vector2, to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _to_win(to)
	e.global_position = e.position
	e.relative = _to_win(to) - _to_win(from)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)


## Satu ketukan (jari pertama) di titik desain.
func _tap(pos: Vector2) -> void:
	_mouse(pos, true)
	await _frames(2)
	_mouse(pos, false)
	await _frames(2)


func _finger(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = _to_win(pos)
	Input.parse_input_event(e)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await _frames(1)


func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _find_button(root: Node, text: String) -> Button:
	for c in root.find_children("*", "Button", true, false):
		if (c as Button).text == text and (c as Button).is_visible_in_tree():
			return c as Button
	return null


## Ketuk tombol berteks `text` di bawah `root`. false bila tidak ada.
func _tap_button(root: Node, text: String) -> bool:
	var b := _find_button(root, text)
	if b == null:
		_fail("tombol \"%s\" tidak ditemukan" % text)
		return false
	await _tap(_center(b))
	return true


# ----------------------------------------------------------------- explore --

func _new_explore(biome_id: String) -> Node:
	GameState.current_biome = biome_id
	GameState.bubble_tutorial_seen = false
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _wait(1.2)
	return ex


func _pad(ex: Node, kind: String) -> Control:
	return (ex._touch as TouchControls).pad(kind)


## Tahan tombol sentuh `kind` dengan jari pertama sampai cond() true atau
## batas waktu habis.
func _hold_pad(ex: Node, kind: String, cond: Callable, timeout_sec := 20.0) -> void:
	var pos := _center(_pad(ex, kind))
	_mouse(pos, true)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(timeout_sec * 1000.0):
		await get_tree().physics_frame
		if cond.call():
			break
	_mouse(pos, false)
	await _frames(3)


func _check_jelajah() -> void:
	SpeechBubble.touch_mode = false
	var ex := await _new_explore("hujan")
	var p: BinarPlayer = ex._player
	var touch: TouchControls = ex._touch

	# Start: x 200, objek pertama belum terpicu.
	print("[sentuh] start x %.1f, gelembung terbuka %s" % [p.global_position.x, ex._dialog_open])
	if absf(p.global_position.x - ex.PLAYER_START_X) > 0.5:
		_fail("jelajah: Binar mulai di x %.1f, seharusnya %.0f" % [p.global_position.x, ex.PLAYER_START_X])
	if ex._dialog_open:
		_fail("jelajah: objek pertama langsung terpicu di start")

	# Mode keyboard: tombol tidak tampil. Sentuhan pertama memunculkan tombol.
	if touch.is_shown():
		_fail("jelajah: tombol sentuh tampil sebelum ada sentuhan")
	await _tap(Vector2(320, 150))
	if not touch.is_shown():
		_fail("jelajah: tombol sentuh tidak muncul setelah layar disentuh")
	if ex._hint_label.text != ex.HINT_TOUCH:
		_fail("jelajah: teks petunjuk bukan versi sentuh: %s" % ex._hint_label.text)
	# Tombol keyboard menyembunyikan lagi, sentuhan memunculkan lagi.
	await _key(KEY_SHIFT)
	await _frames(2)
	if touch.is_shown():
		_fail("jelajah: tombol sentuh tidak hilang setelah keyboard dipakai")
	if ex._hint_label.text == ex.HINT_TOUCH:
		_fail("jelajah: teks petunjuk tidak kembali ke versi keyboard")
	await _tap(Vector2(320, 150))
	if not touch.is_shown():
		_fail("jelajah: tombol sentuh tidak muncul lagi")

	# Tahan kanan: Binar jalan.
	var x0 := p.global_position.x
	await _hold_pad(ex, "right", func() -> bool: return p.global_position.x > x0 + 120.0, 3.0)
	print("[sentuh] tahan kanan: x %.1f -> %.1f" % [x0, p.global_position.x])
	if p.global_position.x < x0 + 100.0:
		_fail("jelajah: tahan tombol kanan tidak menjalankan Binar (%.1f -> %.1f)" % [x0, p.global_position.x])

	# Jalan sambil lompat: jari 0 di kanan, jari 1 ketuk Lompat.
	await _wait(0.3)
	var right_pos := _center(_pad(ex, "right"))
	var jump_pos := _center(_pad(ex, "jump"))
	_mouse(right_pos, true)
	await _frames(6)
	var xa := p.global_position.x
	_finger(1, jump_pos, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_finger(1, jump_pos, false)
	var min_y := p.global_position.y
	var t0 := Time.get_ticks_msec()
	var y_start := p.global_position.y
	while Time.get_ticks_msec() - t0 < 1500:
		await get_tree().physics_frame
		min_y = minf(min_y, p.global_position.y)
		if min_y < y_start - 20.0 and p.is_on_floor():
			break
	var xb := p.global_position.x
	print("[sentuh] jalan+lompat: naik %.0f px, maju %.0f px" % [y_start - min_y, xb - xa])
	if y_start - min_y < 100.0:
		_fail("jelajah: jari kedua di tombol Lompat tidak melompatkan Binar (naik %.0f px)" % (y_start - min_y))
	if xb - xa < 150.0:
		_fail("jelajah: Binar berhenti jalan saat jari kedua menekan Lompat (maju %.0f px)" % (xb - xa))

	# Jari digeser dari kanan ke kiri: arah ikut berbalik.
	var left_pos := _center(_pad(ex, "left"))
	_mouse_drag(right_pos, left_pos)
	await _wait(0.4)
	var vx := p.velocity.x
	_mouse(left_pos, false)
	await _frames(3)
	print("[sentuh] geser ke kiri: kecepatan x %.1f" % vx)
	if vx > -100.0:
		_fail("jelajah: jari digeser ke tombol kiri tidak membalik arah (vx %.1f)" % vx)
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right"):
		_fail("jelajah: aksi jalan masih tertahan setelah jari diangkat")

	# Tombol transparan saat menimpa Binar, tetap berfungsi: jalan ke tembok kiri.
	await _hold_pad(ex, "left", func() -> bool:
		return (ex._touch.pad("left") as Control).modulate.a < 0.35, 6.0)
	var left_pad := _pad(ex, "left")
	var faded_a := left_pad.modulate.a
	var xf0 := p.global_position.x
	await _hold_pad(ex, "left", func() -> bool: return false, 0.4)
	print("[sentuh] tombol kiri menimpa Binar: alpha %.2f, x %.1f -> %.1f" % [faded_a, xf0, p.global_position.x])
	if faded_a > 0.35:
		_fail("jelajah: tombol kiri tidak transparan saat menimpa Binar (alpha %.2f)" % faded_a)
	if p.global_position.x > xf0 - 5.0 and xf0 > 60.0:
		_fail("jelajah: tombol kiri transparan tidak berfungsi (x %.1f -> %.1f)" % [xf0, p.global_position.x])
	await _shot("jelajah_tombol_transparan")
	await _wait(0.5)
	if left_pad.modulate.a < 0.5 and not ex._touch._avoid.intersects(left_pad.get_global_rect()):
		_fail("jelajah: tombol kiri tetap transparan setelah Binar menjauh")

	# Jeda -> Pengaturan -> Cara Main -> tutup -> X -> Lanjutkan, semuanya diketuk.
	await _check_pause_by_touch(ex)

	# Tiap objek: jalan pakai tombol kanan sampai gelembung terbuka.
	var objects: Array = ex.data["objects"]
	for i in objects.size():
		await _hold_pad(ex, "right", func() -> bool:
			return ex._dialog_open and ex._active_object == i, 20.0)
		if not (ex._dialog_open and ex._active_object == i):
			_fail("jelajah objek %d: gelembung tidak terbuka" % (i + 1))
			continue
		await _wait(0.3)
		var bubble: SpeechBubble = ex._bubble
		var inter := _pad(ex, "interact")
		print("[sentuh] objek %d: halaman %d, tombol Lanjut tampil %s (%s)" % [
			i + 1, bubble.page_count(), inter.visible, inter.get("label")])
		if not inter.visible:
			_fail("jelajah objek %d: tombol Lanjut tidak tampil" % (i + 1))
		if i == 0:
			await _shot("jelajah_gelembung_tutorial")
		# Lanjut lewat tombol (dan sekali lewat ketukan di gelembung).
		var guard := 0
		while bubble.next_action() != SpeechBubble.NextAction.NONE and guard < 20:
			guard += 1
			var page := bubble.page_index()
			var shown := bubble.shown_characters()
			if guard == 2:
				await _tap(Rect2(bubble.position, bubble.size).get_center() + Vector2(0, 14))
			else:
				await _tap(_center(inter))
			await _frames(2)
			if bubble.page_index() == page and bubble.shown_characters() == shown \
					and bubble.next_action() != SpeechBubble.NextAction.NONE:
				_fail("jelajah objek %d: ketukan tidak melanjutkan gelembung" % (i + 1))
				break
		if bubble.page_index() != bubble.page_count() - 1:
			_fail("jelajah objek %d: tidak sampai halaman terakhir" % (i + 1))
		await _frames(2)
		if inter.visible:
			_fail("jelajah objek %d: tombol Lanjut masih tampil di halaman terakhir" % (i + 1))
		if not GameState.bubble_tutorial_seen:
			_fail("jelajah: tutorial gelembung tidak tertutup lewat sentuhan")
		# Pergi: gelembung tertutup.
		await _hold_pad(ex, "right", func() -> bool: return not ex._dialog_open, 10.0)
		await _wait(0.3)
		if ex._dialog_open or bubble.visible:
			_fail("jelajah objek %d: gelembung tidak tertutup saat Binar pergi" % (i + 1))

	# Gerbang.
	await _hold_pad(ex, "right", func() -> bool:
		return ex._gate_popup != null and is_instance_valid(ex._gate_popup), 20.0)
	if ex._gate_popup == null or not is_instance_valid(ex._gate_popup):
		_fail("jelajah: gerbang tidak terpicu (x %.0f)" % p.global_position.x)
	else:
		print("[sentuh] gerbang terpicu di x %.0f" % p.global_position.x)
		await _frames(3)
		if touch.is_shown():
			_fail("jelajah: tombol sentuh tampil di atas popup gerbang")
		if Input.is_action_pressed("move_right"):
			_fail("jelajah: aksi jalan tertahan saat popup gerbang terbuka")
		await _shot("jelajah_gerbang")
		await _tap_button(ex._gate_popup, "Siap, ayo!")
		await _wait(0.4)
		if ex._briefing == null or not is_instance_valid(ex._briefing):
			_fail("jelajah: ketuk \"Siap, ayo!\" tidak membuka briefing")
		elif touch.is_shown():
			_fail("jelajah: tombol sentuh tampil di atas briefing")
	AudioManager.stop_voice()
	ex.queue_free()
	await _wait(0.3)


func _check_pause_by_touch(ex: Node) -> void:
	var pause_btn := _find_button(ex._hud, "Jeda")
	# Ketuk di area sentuh tambahan (di bawah gambar tombol), bukan di gambarnya.
	var r := pause_btn.get_global_rect()
	await _tap(Vector2(r.get_center().x, r.end.y + 4.0))
	await _frames(3)
	if not ex._paused:
		_fail("jeda: ketukan di area sentuh tombol Jeda tidak membuka menu Jeda")
		return
	if ex._touch.is_shown():
		_fail("jeda: tombol sentuh tampil di atas menu Jeda")
	await _tap_button(ex._pause_menu, "Pengaturan")
	await _wait(0.4)
	var sp: SettingsPopup = ex._settings_popup
	if sp == null or not is_instance_valid(sp):
		_fail("jeda: Pengaturan tidak terbuka lewat ketukan")
		return
	await _tap_button(sp, "Cara Main")
	await _wait(0.4)
	if not sp.info_open():
		_fail("jeda: Cara Main tidak terbuka lewat ketukan")
	else:
		await _tap_button(sp._info, "Tutup")
		await _wait(0.3)
	# X: ketuk di tepi area sentuh (di luar gambar 28 px).
	var x_btn := sp.find_child("CloseButton", true, false) as Control
	var xr := UI.touch_rect(x_btn)
	await _tap(Vector2(xr.position.x + 2.0, xr.get_center().y))
	await _wait(0.4)
	if is_instance_valid(sp) and sp.is_inside_tree() and sp.visible:
		_fail("jeda: tombol X Pengaturan tidak bisa diketuk di tepi area sentuhnya")
	await _tap_button(ex._pause_menu, "Lanjutkan")
	await _frames(3)
	if ex._paused:
		_fail("jeda: Lanjutkan tidak menutup menu Jeda")
	if not ex._touch.is_shown():
		_fail("jeda: tombol sentuh tidak muncul lagi setelah Lanjutkan")


# ------------------------------------------------------------------ runner --

const PROBE_SRC := """
extends "res://scripts/minigame_runner.gd"
var probe_result = null
func _finish(won: bool, stars := 1, score := 0.0) -> void:
	if _paused:
		return
	_paused = true
	probe_result = {"won": won, "hits": _hits, "time": _elapsed, "passed": _passed}
"""


func _make_runner() -> Node:
	var probe := GDScript.new()
	probe.source_code = PROBE_SRC
	probe.reload()
	GameState.current_biome = "hujan"
	var mg := (load("res://scenes/minigame_runner.tscn") as PackedScene).instantiate()
	mg.set_script(probe)
	return mg


func _check_runner() -> void:
	seed(12345)
	var mg := _make_runner()
	add_child(mg)
	await _wait(0.5)
	var p: BinarPlayer = mg._player

	# Ketuk Jeda: game berhenti, Binar tidak melompat; Lanjutkan juga tidak.
	var pause_btn := _find_button(mg._hud_layer, "Jeda")
	await _tap(_center(pause_btn))
	await _frames(2)
	if not mg._paused:
		_fail("runner: ketuk Jeda tidak menjeda")
	if mg._pointer_jump:
		_fail("runner: ketukan di tombol Jeda dihitung sebagai lompat")
	await _shot("runner_jeda")
	await _tap_button(mg._pause_menu, "Lanjutkan")
	for i in 8:
		await get_tree().physics_frame
	if not p.is_on_floor():
		_fail("runner: Binar melompat karena ketukan di menu Jeda")

	# Bot: ketuk area permainan tepat waktu.
	var t_apex: float = absf(mg.jump_velocity) / 980.0
	var shot_times := [5.0, 15.0]
	var held := 0
	var taps := 0
	while mg.probe_result == null:
		await get_tree().physics_frame
		if mg._elapsed > 31.5:
			break
		if held > 0:
			held -= 1
			if held == 0:
				_mouse(Vector2(400, 200), false)
			continue
		if p.is_on_floor():
			for ob in mg._obstacles:
				var dx: float = ob.position.x - p.position.x
				if dx > 0.0 and dx < mg._speed * t_apex:
					_mouse(Vector2(400, 200), true)
					held = 3
					taps += 1
					break
		if not shot_times.is_empty() and mg._elapsed >= shot_times[0]:
			shot_times.pop_front()
			await _shot("runner_%ds" % int(mg._elapsed))
	_mouse(Vector2(400, 200), false)
	var res: Dictionary = mg.probe_result if mg.probe_result != null else {"won": false, "hits": -1}
	print("[sentuh] runner dengan ketukan: %s, %d ketukan" % [res, taps])
	if not res.get("won", false):
		_fail("runner: tidak menang dengan ketukan %s" % [res])
	elif int(res.get("hits", -1)) != 0:
		_fail("runner: menang tapi %d tabrakan" % int(res.get("hits", -1)))
	mg.queue_free()
	await _wait(0.3)


# ------------------------------------------------------------------ layout --

## Kotak HUD explore yang tidak boleh ditutup tombol sentuh.
func _hud_rects(ex: Node) -> Dictionary:
	var out := {}
	for c in ex._hud.get_children():
		if c == ex._touch or c == ex._bubble or not (c is Control):
			continue
		var ctl := c as Control
		if not ctl.is_visible_in_tree():
			continue
		var r := ctl.get_global_rect()
		if r.size.x >= 600.0 and r.size.y >= 300.0:
			continue
		out[str(ctl.name)] = r
	return out


func _check_pads(ex: Node, where: String, check_player := true) -> void:
	var touch: TouchControls = ex._touch
	if not touch.is_shown():
		_fail("%s: tombol sentuh tidak tampil" % where)
		return
	var pads: Array[Control] = []
	for k in ["left", "right", "jump", "interact"]:
		var pd := touch.pad(k)
		if pd.visible:
			pads.append(pd)
	var hud := _hud_rects(ex)
	var body: Rect2 = ex.player_screen_rect()
	for pd in pads:
		var r := pd.get_global_rect()
		var hit := touch.pad_hit_rect(pd)
		if r.size.x < PAD_MIN or r.size.y < PAD_MIN:
			_fail("%s: tombol %s terlalu kecil %s" % [where, pd.name, _rs(r)])
		if r.position.x < EDGE_MIN or r.position.y < EDGE_MIN \
				or r.end.x > 640.0 - EDGE_MIN or r.end.y > 360.0 - EDGE_MIN:
			_fail("%s: tombol %s terlalu dekat tepi layar %s" % [where, pd.name, _rs(r)])
		for n in hud:
			if (hud[n] as Rect2).intersects(hit):
				_fail("%s: tombol %s menutupi HUD %s %s" % [where, pd.name, n, _rs(hud[n])])
		if ex._bubble.visible and ex._bubble.full_rect().intersects(hit):
			_fail("%s: tombol %s menutupi gelembung" % [where, pd.name])
		if check_player and body.intersects(r):
			_fail("%s: tombol %s menutupi Binar %s" % [where, pd.name, _rs(body)])
		for other in pads:
			if other != pd and touch.pad_hit_rect(other).intersects(r):
				_fail("%s: area sentuh %s masuk ke tombol %s" % [where, other.name, pd.name])


## Kolom piksel terluar di pita tanah tidak boleh hitam (sisi hitam tanah Hujan).
func _edge_black(img: Image) -> int:
	var n := 0
	var sx := float(img.get_width()) / 640.0
	for y in range(int(330 * sx), int(356 * sx)):
		for x in [0, 1, 2]:
			var c := img.get_pixel(x, y)
			if c.r + c.g + c.b < 0.12:
				n += 1
	return n


func _check_layout() -> void:
	for biome_id in ["hujan", "sabana"]:
		SpeechBubble.touch_mode = true
		var ex := await _new_explore(biome_id)
		var p: BinarPlayer = ex._player
		await _wait(0.3)
		var img := await _shot("layout_%s_start" % biome_id)
		var cam := ex.get_viewport().get_camera_2d()
		var black := _edge_black(img)
		print("[sentuh] %s start: x %.0f, Binar layar %s, kamera kiri %d, piksel hitam tepi %d, objek terpicu %s" % [
			biome_id, p.global_position.x, _rs(ex.player_screen_rect()), cam.limit_left, black, ex._dialog_open])
		if black > 0:
			_fail("%s start: sisi hitam di tepi kiri layar (%d px)" % [biome_id, black])
		if ex._dialog_open:
			_fail("%s start: objek pertama langsung terpicu" % biome_id)
		if ex._hint_label.text != ex.HINT_TOUCH:
			_fail("%s: teks petunjuk bukan versi sentuh" % biome_id)
		# Teks petunjuk: kotak berisi teks tidak tertutup tombol.
		_check_pads(ex, "%s start" % biome_id)

		# Tiap objek: gelembung terbuka.
		var objects: Array = ex.data["objects"]
		for i in objects.size():
			Input.action_press("move_right")
			var t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < 15000 and not (ex._dialog_open and ex._active_object == i):
				await get_tree().process_frame
			Input.action_release("move_right")
			await _wait(0.8)
			_check_pads(ex, "%s objek %d" % [biome_id, i + 1])
			if biome_id == "hujan" and i == 1:
				await _shot("layout_gelembung")
			# Petunjuk gelembung versi sentuh.
			var hint_text: String = ex._bubble._hint_label.text
			if ex._bubble._hint.visible and hint_text not in [SpeechBubble.HINT_SKIP_TOUCH, SpeechBubble.HINT_NEXT_TOUCH]:
				_fail("%s objek %d: petunjuk gelembung bukan versi sentuh (%s)" % [biome_id, i + 1, hint_text])
			if ex._bubble._keycap.is_visible_in_tree():
				_fail("%s objek %d: ikon [E] tampil di mode sentuh" % [biome_id, i + 1])
		if biome_id == "hujan":
			# Menu Jeda: tombol sentuh disembunyikan.
			ex._set_paused(true)
			await _frames(3)
			if ex._touch.is_shown():
				_fail("menu Jeda: tombol sentuh masih tampil")
			await _shot("layout_jeda")
			ex._set_paused(false)
		AudioManager.stop_voice()
		ex.queue_free()
		await _wait(0.3)

	# Runner.
	SpeechBubble.touch_mode = true
	var mg := _make_runner()
	add_child(mg)
	await _wait(1.0)
	await _shot("layout_runner")
	mg.queue_free()
	await _wait(0.3)

	# Cara Main versi sentuh.
	var holder := Control.new()
	holder.size = Vector2(640, 360)
	add_child(holder)
	var sp := SettingsPopup.open(holder)
	await _wait(0.3)
	sp._open_howto()
	await _wait(0.4)
	var texts := PackedStringArray()
	for l in sp._info.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	var all := " | ".join(texts)
	print("[sentuh] Cara Main sentuh: ", all)
	if all.contains("keyboard"):
		_fail("Cara Main versi sentuh masih menyebut keyboard")
	for word in ["Jalan:", "Lompat:", "Lanjut"]:
		if not all.contains(word):
			_fail("Cara Main versi sentuh tidak menyebut \"%s\"" % word)
	for c in sp._info.find_children("*", "PanelContainer", true, false):
		var r := (c as Control).get_global_rect()
		if not SCREEN.encloses(r):
			_fail("Cara Main keluar layar %s" % _rs(r))
	await _shot("layout_cara_main")
	holder.queue_free()
	await _wait(0.3)


# ------------------------------------------------------------------- audit --

## Semua tombol yang tampil di bawah root: area sentuh >= UI.TOUCH_MIN dan
## tidak masuk ke gambar tombol lain.
func _audit(root: Node, where: String) -> void:
	await _frames(3)
	var buttons: Array[BaseButton] = []
	for c in root.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if b.is_visible_in_tree() and b.mouse_filter != Control.MOUSE_FILTER_IGNORE \
				and b.get_global_transform_with_canvas().get_scale().x > 0.01:
			buttons.append(b)
	var small := 0
	for b in buttons:
		var hit := UI.touch_rect(b)
		var hit_size := UI.touch_size(b)
		var label := "%s/%s%s" % [where, b.name, (" \"%s\"" % (b as Button).text) if b is Button and (b as Button).text != "" else ""]
		if hit_size.x < UI.TOUCH_MIN - 0.5 or hit_size.y < UI.TOUCH_MIN - 0.5:
			small += 1
			_fail("audit %s: area sentuh %.0fx%.0f di %s < %d px" % [label, hit_size.x, hit_size.y, _rs(hit), int(UI.TOUCH_MIN)])
		# Hanya tombol yang area sentuhnya diperluas (touch_hit.gd) yang bisa
		# "masuk" ke tombol lain; susunan asli scene tidak dinilai di sini.
		var expanded := b.has_method(&"touch_rect") \
			and not (b.call(&"touch_rect") as Rect2).is_equal_approx(Rect2(Vector2.ZERO, b.size))
		for o in buttons:
			if o == b or not expanded:
				continue
			var vis := Rect2(o.get_global_transform_with_canvas() * Vector2.ZERO, o.size * o.get_global_transform_with_canvas().get_scale())
			if hit.intersects(vis.grow(-0.5)) and not UI.touch_rect(o).encloses(hit):
				# Area sentuh masuk ke gambar tombol lain. Dibiarkan bila tombol
				# lain itu di atasnya (menang) DAN bukan perluasan (gambar
				# tombol ini sendiri tidak tertutup) - laporkan saja yang
				# gambarnya bertumpuk dengan area perluasan.
				var own := Rect2(b.get_global_transform_with_canvas() * Vector2.ZERO, b.size * b.get_global_transform_with_canvas().get_scale())
				if not own.intersects(vis.grow(-0.5)):
					_fail("audit %s: area sentuh masuk ke tombol %s" % [label, o.name])
	print("[sentuh] audit %s: %d tombol, %d kecil" % [where, buttons.size(), small])


func _check_audit() -> void:
	SpeechBubble.touch_mode = true
	# Explore + popup.
	var ex := await _new_explore("hujan")
	await _audit(ex, "explore")
	ex._set_paused(true)
	await _audit(ex._pause_menu, "jeda")
	ex._open_settings()
	await _wait(0.3)
	await _audit(ex._settings_popup, "pengaturan")
	ex._settings_popup._open_howto()
	await _wait(0.3)
	await _audit(ex._settings_popup._info, "cara_main")
	ex._settings_popup.queue_free()
	await _wait(0.2)
	ex._confirm_leave(func() -> void: pass)
	await _audit(ex._confirm_popup, "konfirmasi")
	ex._confirm_popup.queue_free()
	ex._set_paused(false)
	await _frames(2)
	# Gelembung (ikon suara).
	Input.action_press("move_right")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and not ex._dialog_open:
		await get_tree().process_frame
	Input.action_release("move_right")
	await _wait(0.5)
	await _audit(ex._bubble, "gelembung")
	ex._close_dialog()
	ex._open_gate_popup()
	await _audit(ex._gate_popup, "gerbang")
	_find_button(ex._gate_popup, "Siap, ayo!").pressed.emit()
	await _wait(0.3)
	await _audit(ex._briefing, "briefing")
	ex._open_card_picker()
	await _wait(0.3)
	# Panel briefing tertutup peredupan popup kartu (tidak bisa ditekan), dan
	# sejak kartu bergambar tombolnya jatuh tepat di bawah "Tutup". Nilai hanya
	# tombol popup yang sedang di atas.
	if ex._briefing != null:
		ex._briefing.hide()
	await _audit(ex._hud, "kartu")
	AudioManager.stop_voice()
	ex.queue_free()
	await _wait(0.3)

	# Mini-game.
	for path in ["res://scenes/minigame_runner.tscn", "res://scenes/minigame_fire.tscn"]:
		GameState.current_biome = "hujan" if path.contains("runner") else "sabana"
		var probe := GDScript.new()
		probe.source_code = PROBE_SRC.replace("minigame_runner.gd", path.get_file().replace(".tscn", ".gd")).replace(', "hits": _hits, "time": _elapsed, "passed": _passed', "")
		probe.reload()
		var mg := (load(path) as PackedScene).instantiate()
		mg.set_script(probe)
		add_child(mg)
		await _wait(0.5)
		await _audit(mg, path.get_file().get_basename())
		mg._set_paused(true)
		await _audit(mg._pause_menu, path.get_file().get_basename() + "_jeda")
		mg.queue_free()
		await _wait(0.3)

	# Layar lain (dibuat sebagai anak; save dicadangkan di luar alat ini).
	var scenes := {
		"menu_utama": "res://scenes/main_menu.tscn",
		"peta": "res://scenes/map.tscn",
		"toko": "res://scenes/shop.tscn",
		"intro": "res://scenes/intro.tscn",
	}
	for n in scenes:
		var sc := (load(scenes[n]) as PackedScene).instantiate()
		add_child(sc)
		await _wait(1.0)
		await _audit(sc, n)
		await _shot("audit_" + n)
		if n == "menu_utama":
			var sp := SettingsPopup.open(sc, SettingsPopup.Style.LENGKAP)
			await _wait(0.3)
			await _audit(sp, "pengaturan_lengkap")
			sp.queue_free()
		AudioManager.stop_voice()
		sc.queue_free()
		await _wait(0.3)

	# Kuis (soal) dan hasil.
	GameState.current_biome = "hujan"
	var qz := (load("res://scenes/quiz.tscn") as PackedScene).instantiate()
	add_child(qz)
	await _wait(0.8)
	await _audit(qz, "kuis_intro")
	qz._start_quiz()
	await _wait(0.8)
	await _audit(qz, "kuis_soal")
	await _shot("audit_kuis")
	AudioManager.stop_voice()
	qz.queue_free()
	await _wait(0.3)
	GameState.last_run = {"biome": "hujan", "won": true, "stars": 2, "score": 0.0,
		"raw_coins": 10, "coins": 10, "bonus_note": ""}
	var rs := (load("res://scenes/results.tscn") as PackedScene).instantiate()
	add_child(rs)
	await _wait(1.0)
	await _audit(rs, "hasil")
	await _shot("audit_hasil")
	rs.queue_free()
	await _wait(0.3)


# ----------------------------------------------------------------- respons --

const RESP_MODES := ["keyboard", "sentuh", "mouse_tiruan"]
const RESP_KEYS := {"right": KEY_RIGHT, "left": KEY_LEFT, "jump": KEY_SPACE}


## Tekan / lepas satu tombol lewat cara input `mode`.
func _resp_input(ex: Node, mode: String, kind: String, pressed: bool) -> void:
	match mode:
		"keyboard":
			var e := InputEventKey.new()
			e.physical_keycode = RESP_KEYS[kind]
			e.keycode = RESP_KEYS[kind]
			e.pressed = pressed
			Input.parse_input_event(e)
		"sentuh":
			_finger(0, _center(_pad(ex, kind)), pressed)
		"mouse_tiruan":
			_mouse(_center(_pad(ex, kind)), pressed)


## Jalankan jadwal tekan/lepas (frame -> true/false) selama `frames` frame
## fisika; kembalikan rekaman per frame (sebelum _physics_process frame itu).
func _resp_record(ex: Node, mode: String, kind: String, events: Dictionary, frames: int) -> Array:
	var p: BinarPlayer = ex._player
	var log := []
	for f in frames:
		await get_tree().physics_frame
		log.append({"x": p.global_position.x, "y": p.global_position.y,
			"vy": p.velocity.y, "floor": p.is_on_floor()})
		if events.has(f):
			var ev: Variant = events[f]
			for pressed in (ev if ev is Array else [ev]):
				_resp_input(ex, mode, kind, pressed)
	return log


## Kembalikan Binar ke titik uji, diam di tanah, tanpa aksi tertahan.
func _resp_reset(ex: Node, mode: String) -> void:
	var p: BinarPlayer = ex._player
	for a in ["move_left", "move_right", "jump"]:
		Input.action_release(a)
	(ex._touch as TouchControls).release_all()
	p.global_position = Vector2(300, ex.GROUND_TOP - BinarPlayer.FOOT_Y)
	p.velocity = Vector2.ZERO
	for i in 20:
		await get_tree().physics_frame
	# Mode sentuh: tombol harus tampil dulu (sentuhan pertama di area kosong).
	if mode != "keyboard" and not ex._touch.is_shown():
		await _tap(Vector2(320, 150))
		for i in 5:
			await get_tree().physics_frame


## Frame pertama (>= dari) di mana Binar bergeser (moving=true) / diam.
func _first_move(log: Array, from: int, moving: bool) -> int:
	for f in range(maxi(from, 1), log.size()):
		var dx := absf(float(log[f]["x"]) - float(log[f - 1]["x"]))
		if (dx > 0.01) == moving:
			return f
	return -1


## Jeda lepas -> berhenti: (frame terakhir Binar bergeser + 1) - frame lepas.
func _stop_after(log: Array, release: int) -> int:
	var last := release - 1
	for f in range(1, log.size()):
		if absf(float(log[f]["x"]) - float(log[f - 1]["x"])) > 0.01:
			last = f
	return last + 1 - release


func _first_jump(log: Array, from: int) -> int:
	for f in range(maxi(from, 1), log.size()):
		if float(log[f]["y"]) < float(log[f - 1]["y"]) - 0.01:
			return f
	return -1


## Ukur satu cara input. Kembalikan ringkasan angka (frame).
func _resp_measure(ex: Node, mode: String) -> Dictionary:
	var out := {}
	# Jalan: tekan di frame 5, tahan 20 frame, lepas di frame 25.
	await _resp_reset(ex, mode)
	var log := await _resp_record(ex, mode, "right", {5: true, 25: false}, 40)
	out["jalan_tekan"] = _first_move(log, 5, true) - 5
	out["jalan_lepas"] = _stop_after(log, 25)
	# Tekan dan lepas tiba di frame yang sama (ketukan cepat, fps turun).
	await _resp_reset(ex, mode)
	log = await _resp_record(ex, mode, "right", {5: [true, false]}, 20)
	out["jalan_0frame_px"] = snappedf(float(log[-1]["x"]) - float(log[0]["x"]), 0.1)
	await _resp_reset(ex, mode)
	log = await _resp_record(ex, mode, "jump", {5: [true, false]}, 30)
	var j0 := _first_jump(log, 5)
	out["lompat_0frame"] = j0 - 5 if j0 >= 0 else -1
	# Tekanan sangat singkat: 1 frame dan 2 frame.
	for n in [1, 2]:
		await _resp_reset(ex, mode)
		log = await _resp_record(ex, mode, "right", {5: true, 5 + n: false}, 20)
		var moved := float(log[-1]["x"]) - float(log[0]["x"])
		out["jalan_%dframe_px" % n] = snappedf(moved, 0.1)
	# Spam 10x: tekan 2 frame, lepas 3 frame (selang tekan 5 frame) dan
	# tekan 1 frame, lepas 3 frame (selang 4 frame).
	for pat in [[2, 3], [1, 3]]:
		await _resp_reset(ex, mode)
		var ev := {}
		var f0 := 5
		var presses: Array[int] = []
		for i in 10:
			ev[f0] = true
			ev[f0 + pat[0]] = false
			presses.append(f0)
			f0 += pat[0] + pat[1]
		var last_release: int = presses[-1] + pat[0]
		log = await _resp_record(ex, mode, "right", ev, last_release + 15)
		var hits := 0
		for i in presses.size():
			var end: int = presses[i + 1] if i + 1 < presses.size() else log.size() - 1
			var moved := false
			for f in range(presses[i] + 1, end + 1):
				if float(log[f]["x"]) - float(log[f - 1]["x"]) > 0.01:
					moved = true
			hits += 1 if moved else 0
		out["spam_%d_%d_bergerak" % pat] = hits
		out["spam_%d_%d_berhenti" % pat] = _stop_after(log, last_release)
		out["spam_%d_%d_jarak" % pat] = snappedf(float(log[-1]["x"]) - float(log[0]["x"]), 0.1)
	# Lompat: tekan 1, 2, dan 10 frame -> jeda sampai Binar naik.
	for n in [1, 2, 10]:
		await _resp_reset(ex, mode)
		log = await _resp_record(ex, mode, "jump", {5: true, 5 + n: false}, 30)
		var j := _first_jump(log, 5)
		out["lompat_%dframe" % n] = j - 5 if j >= 0 else -1
	# Spam lompat 10x selang 4 frame (tekan 2, lepas 2): jumlah lompatan.
	await _resp_reset(ex, mode)
	var jev := {}
	for i in 10:
		jev[5 + i * 4] = true
		jev[7 + i * 4] = false
	log = await _resp_record(ex, mode, "jump", jev, 120)
	var jumps := 0
	for f in range(1, log.size()):
		if float(log[f]["vy"]) < -100.0 and float(log[f - 1]["vy"]) >= -100.0:
			jumps += 1
	out["spam_lompat_jumlah"] = jumps
	# Mendarat lalu lompat lagi di frame pertama menapak (spam terus 1 frame).
	return out


## Ketukan jari yang tidak tepat di gambar tombol (hanya cara sentuh):
## di celah antara panah kiri dan kanan, sedikit di bawah/samping tombol, dan
## jari yang menyentuh di luar tombol lalu bergeser masuk. Kembalikan px gerak.
func _resp_sloppy(ex: Node, mode: String) -> Dictionary:
	var out := {}
	var l := _pad(ex, "left").get_global_rect()
	var r := _pad(ex, "right").get_global_rect()
	var j := _pad(ex, "jump").get_global_rect()
	var spots := {
		"celah_kiri_kanan": Vector2((l.end.x + r.position.x) * 0.5 + 2.0, r.get_center().y),
		"kanan_bawah_tombol": Vector2(r.get_center().x, r.end.y + 9.0),
		"kanan_atas_tombol": Vector2(r.get_center().x, r.position.y - 12.0),
		"kanan_sisi_kanan": Vector2(r.end.x + 14.0, r.get_center().y),
	}
	for n in spots:
		await _resp_reset(ex, mode)
		var p: BinarPlayer = ex._player
		var x0 := p.global_position.x
		if mode == "sentuh":
			_finger(0, spots[n], true)
		else:
			_mouse(spots[n], true)
		for i in 10:
			await get_tree().physics_frame
		if mode == "sentuh":
			_finger(0, spots[n], false)
		else:
			_mouse(spots[n], false)
		for i in 6:
			await get_tree().physics_frame
		out[n] = snappedf(absf(p.global_position.x - x0), 0.1)
	# Lompat: ketuk sedikit di kiri tombol Lompat.
	await _resp_reset(ex, mode)
	var y0: float = ex._player.global_position.y
	var spot := Vector2(j.position.x - 8.0, j.get_center().y)
	if mode == "sentuh": _finger(0, spot, true)
	else: _mouse(spot, true)
	var min_y := y0
	for i in 6:
		await get_tree().physics_frame
		min_y = minf(min_y, ex._player.global_position.y)
	if mode == "sentuh": _finger(0, spot, false)
	else: _mouse(spot, false)
	for i in 20:
		await get_tree().physics_frame
		min_y = minf(min_y, ex._player.global_position.y)
	out["lompat_kiri_tombol"] = snappedf(y0 - min_y, 0.1)
	# Jari menyentuh di atas tombol kanan (di luar area), lalu bergeser masuk.
	await _resp_reset(ex, mode)
	var x1: float = ex._player.global_position.x
	var above := Vector2(r.get_center().x, r.position.y - 40.0)
	if mode == "sentuh":
		_finger(0, above, true)
		await get_tree().physics_frame
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = _to_win(r.get_center())
		d.relative = _to_win(r.get_center()) - _to_win(above)
		Input.parse_input_event(d)
	else:
		_mouse(above, true)
		await get_tree().physics_frame
		_mouse_drag(above, r.get_center())
	for i in 10:
		await get_tree().physics_frame
	if mode == "sentuh":
		_finger(0, r.get_center(), false)
	else:
		_mouse(r.get_center(), false)
	for i in 6:
		await get_tree().physics_frame
	out["geser_masuk_kanan"] = snappedf(ex._player.global_position.x - x1, 0.1)
	return out


func _check_respons() -> void:
	# Satu langkah fisika per frame supaya urutan input <-> fisika tetap sama
	# di tiap putaran (kasus dua langkah per frame diuji lewat "0frame").
	var old_steps := Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1
	SpeechBubble.touch_mode = false
	var ex := await _new_explore("hujan")
	GameState.bubble_tutorial_seen = true
	var results := {}
	for mode in RESP_MODES:
		results[mode] = await _resp_measure(ex, mode)
		print("[sentuh] respons %s: %s" % [mode, results[mode]])
	var base: Dictionary = results["keyboard"]
	for mode in RESP_MODES:
		if mode == "keyboard":
			continue
		for k in base:
			# Tekan+lepas di frame yang sama: keyboard memang tidak bergerak
			# (Godot), tombol sentuh sengaja tetap melangkah 1 frame fisika.
			if k == "jalan_0frame_px":
				continue
			if results[mode].get(k) != base[k]:
				_fail("respons %s: %s = %s, keyboard = %s" % [mode, k, results[mode].get(k), base[k]])
	# Syarat mutlak (keyboard juga): tiap tekanan spam menghasilkan gerakan.
	for mode in RESP_MODES:
		var r: Dictionary = results[mode]
		for k in ["spam_2_3_bergerak", "spam_1_3_bergerak"]:
			if int(r[k]) != 10:
				_fail("respons %s: %s = %d dari 10" % [mode, k, int(r[k])])
		for k in ["jalan_1frame_px", "jalan_2frame_px"]:
			if float(r[k]) <= 0.0:
				_fail("respons %s: %s tidak menggerakkan Binar" % [mode, k])
		for k in ["lompat_0frame", "lompat_1frame", "lompat_2frame", "lompat_10frame"]:
			if int(r[k]) < 0:
				_fail("respons %s: %s tidak melompat" % [mode, k])
		if mode != "keyboard" and float(r["jalan_0frame_px"]) <= 0.0:
			_fail("respons %s: tekan+lepas di frame yang sama tidak menggerakkan Binar" % mode)
	# Ketukan jari yang tidak tepat (hanya sentuhan).
	for mode in ["sentuh", "mouse_tiruan"]:
		var sl := await _resp_sloppy(ex, mode)
		print("[sentuh] respons %s meleset: %s" % [mode, sl])
		for k in sl:
			if float(sl[k]) <= 0.0:
				_fail("respons %s: %s tidak terdaftar" % [mode, k])
	for a in ["move_left", "move_right", "jump"]:
		Input.action_release(a)
	Engine.max_physics_steps_per_frame = old_steps
	AudioManager.stop_voice()
	ex.queue_free()
	await _wait(0.3)
