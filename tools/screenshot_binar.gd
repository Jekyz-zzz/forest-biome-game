extends Node
## Tes ukuran Binar (BinarPlayer.VISUAL_SCALE).
##
## Jalankan dari folder proyek (JANGAN pakai --headless, butuh render):
##   <godot.exe> --path . res://tools/screenshot_binar.tscn -- --tag=binar [--only=filter,explore,runner]
##
## Bagian:
##   filter  : potongan zoom Binar dengan filter Nearest / Linear / Linear+mipmap.
##   explore : Hutan Hujan dan Sabana dari awal sampai gerbang lewat input
##             sungguhan (move_right, jump). Dicek: kaki menapak tanah, puncak
##             lompatan tidak menabrak/tertutup HUD, tiap objek membuka gelembung,
##             gelembung di dalam layar dan tidak menutupi kepala Binar, gerbang
##             membuka popup.
##   runner  : bot melompati rintangan 30 detik (harus 0 tabrakan), lalu ukur
##             kapan harimau menangkap bila Binar tidak pernah melompat, dengan
##             badan baru vs badan lama (1.0). Runner sendiri tidak diubah;
##             _finish() diganti probe supaya save tidak tersentuh.
## Hasil: screenshots/debug/binar_<tag>_<nama>.png dan "binar: masalah: N".
## Catatan: explore bisa menyimpan bubble_tutorial_seen; cadangkan save dulu.

const OUT_DIR := "res://screenshots/debug"
## Jarak minimal (px) antara kepala Binar di puncak lompatan dan bawah HUD.
const HUD_CLEARANCE := 4.0

var _tag := "binar"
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
	for i in 12:
		await get_tree().process_frame
	var old_card: String = GameState.equipped_card
	var old_biome: String = GameState.current_biome
	var old_tutorial: bool = GameState.bubble_tutorial_seen
	GameState.equipped_card = ""
	print("[binar] VISUAL_SCALE=%.2f SPEED=%.1f JUMP=%.1f tinggi lompat=%.1f px" % [
		BinarPlayer.VISUAL_SCALE, BinarPlayer.SPEED, BinarPlayer.JUMP_VELOCITY,
		BinarPlayer.JUMP_VELOCITY * BinarPlayer.JUMP_VELOCITY / (2.0 * 980.0)])

	if _want("filter"): await _check_filter()
	if _want("explore"):
		for b in ["hujan", "sabana"]:
			await _check_explore(b)
	if _want("runner") or _only.has("runner_lompatlama"): await _check_runner()

	GameState.equipped_card = old_card
	GameState.current_biome = old_biome
	GameState.bubble_tutorial_seen = old_tutorial
	for p in _problems:
		print("[binar] MASALAH: ", p)
	print("[binar] binar: masalah: %d" % _problems.size())
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()


func _want(part: String) -> bool:
	return _only.is_empty() or _only.has(part)


func _fail(msg: String) -> void:
	_problems.append(msg)


func _shot(shot_name: String) -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/binar_%s_%s.png" % [OUT_DIR, _tag, shot_name]
	img.save_png(ProjectSettings.globalize_path(path))
	print("[binar] ", path)
	return img


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


## Kotak badan Binar (collision) di koordinat layar 640x360.
func _player_screen_rect(p: BinarPlayer) -> Rect2:
	var size := p.body_size()
	var world := Rect2(p.global_position + Vector2(-size.x / 2.0, BinarPlayer.FOOT_Y - size.y), size)
	return p.get_viewport().get_canvas_transform() * world


func _rect_str(r: Rect2) -> String:
	return "(%.0f,%.0f %.0fx%.0f)" % [r.position.x, r.position.y, r.size.x, r.size.y]


# ------------------------------------------------------------------ filter --

func _check_filter() -> void:
	GameState.current_biome = "hujan"
	GameState.bubble_tutorial_seen = true
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _wait(1.0)
	var p: BinarPlayer = ex._player
	var filters := {
		"nearest": CanvasItem.TEXTURE_FILTER_NEAREST,
		"linear": CanvasItem.TEXTURE_FILTER_LINEAR,
		"linear_mip": CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
	}
	for key in filters:
		p.sprite.texture_filter = filters[key]
		p.shadow.texture_filter = filters[key]
		for anim in ["idle", "run"]:
			p.sprite.play(anim)
			p.sprite.pause()
			p.sprite.frame = 1
			var img := await _shot("filter_%s_%s" % [key, anim])
			var k := img.get_width() / 640.0
			var r := _player_screen_rect(p).grow(14)
			var crop := img.get_region(Rect2i(int(r.position.x * k), int(r.position.y * k),
				int(r.size.x * k), int(r.size.y * k)))
			crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
			var path := "%s/binar_%s_zoom_%s_%s.png" % [OUT_DIR, _tag, key, anim]
			crop.save_png(ProjectSettings.globalize_path(path))
	p.sprite.play("idle")
	ex.queue_free()
	await get_tree().process_frame


# ----------------------------------------------------------------- explore --

func _hud_rects(ex: Node) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c in ex._hud.get_children():
		if c is Control and (c as Control).is_visible_in_tree() and (c as Control).modulate.a > 0.1:
			var r := (c as Control).get_global_rect()
			if r.size.x >= 600.0 and r.size.y >= 300.0:
				continue  # lapisan layar penuh (peredup), bukan HUD
			out.append(r)
	return out


func _check_explore(biome_id: String) -> void:
	GameState.current_biome = biome_id
	GameState.bubble_tutorial_seen = true
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _wait(1.2)
	var p: BinarPlayer = ex._player

	# Kaki menapak: dasar collision = sisi atas tanah (324).
	var feet := p.global_position.y + BinarPlayer.FOOT_Y
	print("[binar] %s berdiri: kaki y=%.1f badan layar %s" % [biome_id, feet, _rect_str(_player_screen_rect(p))])
	if absf(feet - 324.0) > 1.0:
		_fail("%s: kaki tidak di tanah (y=%.1f)" % [biome_id, feet])
	await _shot("%s_berdiri" % biome_id)

	# Lompat di tempat, saat banner nama biome masih tampil (HUD paling penuh).
	var hud := _hud_rects(ex)
	var y0 := p.global_position.y
	Input.action_press("jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("jump")
	var min_y := y0
	var shot_done := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500:
		await get_tree().physics_frame
		min_y = minf(min_y, p.global_position.y)
		if not shot_done and p.velocity.y >= 0.0 and not p.is_on_floor():
			shot_done = true
			var head := _player_screen_rect(p)
			var hud_bottom := 0.0
			for r in hud:
				if r.intersects(head.grow_side(SIDE_TOP, HUD_CLEARANCE)):
					_fail("%s: puncak lompatan kena HUD %s vs kepala %s" % [biome_id, _rect_str(r), _rect_str(head)])
				hud_bottom = maxf(hud_bottom, r.end.y)
			print("[binar] %s puncak: kepala y=%.1f, bawah HUD terendah y=%.1f" % [biome_id, head.position.y, hud_bottom])
			await _shot("%s_lompat" % biome_id)
		if shot_done and p.is_on_floor():
			break
	var height := y0 - min_y
	print("[binar] %s tinggi lompat terukur %.1f px" % [biome_id, height])
	if absf(height - BinarPlayer.JUMP_VELOCITY ** 2 / 1960.0) > 8.0:
		_fail("%s: tinggi lompat %.1f tidak sesuai" % [biome_id, height])

	# Jalan ke tiap objek.
	var objects: Array = ex.data["objects"]
	for i in objects.size():
		Input.action_press("move_right")
		t0 = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 15000 and not (ex._dialog_open and ex._active_object == i):
			await get_tree().process_frame
		var enter_x := p.global_position.x
		Input.action_release("move_right")
		if not ex._dialog_open:
			_fail("%s objek %d: gelembung tidak terbuka" % [biome_id, i + 1])
			continue
		await _wait(0.9)
		var obj_node: Node2D = _object_node(ex, i)
		var dx := obj_node.global_position.x - enter_x if obj_node != null else 0.0
		var bubble: Rect2 = ex._bubble.full_rect()
		var box := Rect2(ex._bubble.position, ex._bubble.size)
		var body := _player_screen_rect(p)
		var want_tip: Vector2 = ex.get_viewport().get_canvas_transform() * ex._object_tips[i]
		var tip: Vector2 = ex._bubble.tail_tip()
		print("[binar] %s objek %d terpicu pada jarak %.0f px; gelembung %s, Binar %s, ekor %s -> objek %s" % [
			biome_id, i + 1, dx, _rect_str(box), _rect_str(body), tip.round(), want_tip.round()])
		# Objek tinggi (puncak di atas gelembung): gelembung dijepit di bawah HUD
		# dan ekor menunjuk badan objek (perilaku lama), jadi hanya dicek bila
		# puncak objek di bawah gelembung.
		if want_tip.y > box.end.y and tip.distance_to(want_tip) > 3.0:
			_fail("%s objek %d: ekor tidak menunjuk objek" % [biome_id, i + 1])
		if not Rect2(0, 0, 640, 360).encloses(bubble):
			_fail("%s objek %d: gelembung keluar layar %s" % [biome_id, i + 1, _rect_str(bubble)])
		if box.intersects(body):
			_fail("%s objek %d: gelembung menutupi Binar %s vs %s" % [biome_id, i + 1, _rect_str(box), _rect_str(body)])
		await _shot("%s_objek%d" % [biome_id, i + 1])

	# Ke gerbang.
	Input.action_press("move_right")
	var near_shot := false
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
		if not near_shot and p.global_position.x > ex.GATE_X - 150.0:
			near_shot = true
			await _shot("%s_dekat_gerbang" % biome_id)
		if ex._gate_popup != null and is_instance_valid(ex._gate_popup):
			break
	Input.action_release("move_right")
	if ex._gate_popup == null or not is_instance_valid(ex._gate_popup):
		_fail("%s: gerbang tidak terpicu (x=%.0f)" % [biome_id, p.global_position.x])
	else:
		print("[binar] %s gerbang terpicu pada x=%.0f (GATE_X %.0f)" % [biome_id, p.global_position.x, ex.GATE_X])
		await _wait(0.5)
		await _shot("%s_gerbang" % biome_id)
	ex.queue_free()
	await _wait(0.3)


func _object_node(ex: Node, index: int) -> Node2D:
	var group := ex.get_node_or_null("Placeholders/Props/" + String(ex.biome_id).capitalize())
	if group == null:
		return null
	var i := 0
	for c in group.get_children():
		if c is Node2D:
			if i == index:
				return c
			i += 1
	return null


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


## Kembalikan Binar ke ukuran lama (1.0) untuk pembanding.
func _apply_old_size(mg: Node) -> void:
	var p: BinarPlayer = mg._player
	p.sprite.scale = Vector2.ONE * BinarPlayer.BASE_SPRITE_SCALE
	p.sprite.position = Vector2(0, BinarPlayer.BASE_SPRITE_Y)
	var rect := RectangleShape2D.new()
	rect.size = BinarPlayer.BASE_BODY_SIZE
	p.body_shape.shape = rect
	p.body_shape.position = Vector2(0, BinarPlayer.FOOT_Y - rect.size.y / 2.0)
	mg.jump_velocity = BinarPlayer.BASE_JUMP_VELOCITY


## mode: "bot" melompat tepat waktu, "diam" tidak pernah melompat.
## old_jump: badan baru tapi lompat lama (-430), pembanding tanpa mengubah runner.
func _run_runner(mode: String, old_size: bool, shots: bool, old_jump := false) -> Dictionary:
	seed(12345)
	var mg := _make_runner()
	add_child(mg)
	if old_size:
		_apply_old_size(mg)
	if old_jump:
		mg.jump_velocity = BinarPlayer.BASE_JUMP_VELOCITY
	var p: BinarPlayer = mg._player
	var label := "%s_%s%s" % [mode, "lama" if old_size else "baru", "_lompatlama" if old_jump else ""]
	var shot_times := [4.0, 12.0] if shots else []
	var t_apex: float = absf(mg.jump_velocity) / 980.0
	var tiger_shot := false
	while mg.probe_result == null:
		await get_tree().physics_frame
		if mg._elapsed > 31.5:
			break
		if mode == "bot" and p.is_on_floor():
			for ob in mg._obstacles:
				var dx: float = ob.position.x - p.position.x
				if dx > 0.0 and dx < mg._speed * t_apex:
					p.velocity.y = mg.jump_velocity
					break
		if not shot_times.is_empty() and mg._elapsed >= shot_times[0]:
			shot_times.pop_front()
			await _shot("runner_%s_%ds" % [label, int(mg._elapsed)])
		if shots and not tiger_shot and mg._tiger_x > p.position.x - 140.0:
			tiger_shot = true
			await _shot("runner_%s_harimau" % label)
	var res: Dictionary = mg.probe_result if mg.probe_result != null else {"won": false, "hits": -1, "time": -1.0}
	print("[binar] runner %s: %s" % [label, res])
	mg.queue_free()
	await _wait(0.3)
	return res


func _check_runner() -> void:
	if _only.has("runner_lompatlama"):
		await _run_runner("bot", false, true, true)
		return
	var bot := await _run_runner("bot", false, true)
	if not bot.get("won", false) or int(bot.get("hits", -1)) != 0:
		_fail("runner: bot dengan badan baru tidak lolos tanpa tabrakan %s" % [bot])
	var bot_old := await _run_runner("bot", true, false)
	var still_new := await _run_runner("diam", false, true)
	var still_old := await _run_runner("diam", true, false)
	print("[binar] runner pembanding: bot lama %s | tanpa lompat baru %s vs lama %s" % [bot_old, still_new, still_old])
