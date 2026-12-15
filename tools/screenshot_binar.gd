extends Node
## Tes ukuran Binar (BinarPlayer.VISUAL_SCALE).
##
## Jalankan dari folder proyek (JANGAN pakai --headless, butuh render):
##   <godot.exe> --path . res://tools/screenshot_binar.tscn -- --tag=binar [--only=filter,explore,runner,gapura,rintangan,tepi]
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
##             Tanah bergulir (GroundScroll, selama bot 30 dtk penuh): tiap frame
##             geseran tanah = geseran rintangan = _speed * delta, tidak pernah
##             mundur, selalu menutup lebar layar; tiap RUNNER_SEAM_EVERY dtk
##             pita tanah difoto dan kolom di sambungan ulangan gambar tidak boleh
##             beda dari tetangganya (garis tipis).
##   gapura  : Hutan Hujan dan Sabana, jalan dari awal ke gapura akhir level.
##             Dicek (ukuran dari alpha gambar): dasar gapura = tanah, atas
##             lubang cukup di atas kepala Binar, lubang lebih lebar dari badan,
##             Binar digambar di depan gapura dan cahaya, cahaya berdenyut,
##             warna per biome, gerbang terpicu (popup akhir level), "Siap, ayo!"
##             membuka briefing. Dilaporkan: tumpang-tindih gapura dengan HUD.
##             Gambar: depan, lompat_depan, akhir, lewat, lompat_lewat, briefing,
##             dan hujan_lewat_skala020 (pembanding skala GATE_COMPARE_SCALE).
##   rintangan: runner diam (proses dimatikan setelah Binar menapak). Dasar gambar
##             kayu dan batu, kaki Binar (tanpa bayangan) dan garis rumput tanah
##             diukur dari selisih piksel render dengan/tanpa objek itu. Dasar
##             gambar rintangan harus sejajar kaki Binar (toleransi RINTANGAN_TOL);
##             hitbox tetap obstacle_collision_size, dasarnya = ground_top.
##   tepi    : Hutan Hujan dan Sabana: batas kamera = CAMERA_EDGE_INSET, Binar
##             mulai di x maks(PlayerStart, PLAYER_START_X), menempel tembok kiri tanpa terpotong, lalu
##             jalan ke ujung kanan. Di tiap gambar, 3 kolom terluar kiri/kanan
##             di pita tanah tidak boleh hitam (sisi hitam gambar tanah Hujan).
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
	if _want("gapura"):
		for b in ["hujan", "sabana"]:
			await _check_gapura(b)
	if _want("rintangan"): await _check_rintangan()
	if _want("tepi"):
		for b in ["hujan", "sabana"]:
			await _check_tepi(b)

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
	var gcheck: Variant = {} if mode == "bot" and not old_size and not old_jump else null
	if gcheck != null:
		_ground_check_start(mg, gcheck)
	while mg.probe_result == null:
		await get_tree().physics_frame
		if mg._elapsed > 31.5:
			break
		if gcheck != null:
			await _ground_check_frame(mg, gcheck)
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
	if gcheck != null:
		_ground_check_report(gcheck)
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


# ------------------------------------------------------- tanah runner --

## Foto pita tanah tiap sekian detik selama bot berjalan.
const RUNNER_SEAM_EVERY := 2.5
## Pita tanah (px desain) di bawah rumput; tidak tertutup Binar/rintangan/harimau.
const RUNNER_SOIL_BAND := Vector2(334, 358)
## Beda warna kolom sambungan vs rata-rata tetangga (jumlah kanal) maksimal.
const RUNNER_SEAM_MAX := 0.04
## Toleransi beda geseran tanah vs rintangan per frame (px).
const RUNNER_SYNC_TOL := 0.001


func _ground_check_start(mg: Node, st: Dictionary) -> void:
	var node: Node2D = mg._ground_scroll_node
	st["frames"] = 0
	st["sync_bad"] = 0
	st["sync_max"] = 0.0
	st["backward"] = 0
	st["cover_bad"] = 0
	st["obstacle_frames"] = 0
	st["seam_shots"] = 0
	st["seam_max"] = 0.0
	st["col_max"] = 0.0
	st["next_shot"] = RUNNER_SEAM_EVERY
	if node == null:
		_fail("runner: tanah bergulir (GroundScroll) tidak ada")
		st["missing"] = true
		return
	var ground_old := mg.get_node_or_null("Placeholders/Ground") as CanvasItem
	if ground_old != null and ground_old.visible:
		_fail("runner: tanah lama Placeholders/Ground masih tampil")
	var tile := node.get_node("Tile") as TextureRect
	print("[binar] tanah runner: %s, skala %.6f, node y %.3f (ground_top %.1f), ulangan %.3f px, lebar %.1f px, urutan di Placeholders %d" % [
		tile.texture.resource_path, node.scale.x, node.position.y, mg.ground_top, mg._ground_period,
		tile.size.x * node.scale.x, node.get_index()])
	st["prev"] = _ground_sample(mg)


func _ground_sample(mg: Node) -> Dictionary:
	var obs := {}
	for ob in mg._obstacles:
		if is_instance_valid(ob):
			obs[ob.get_instance_id()] = ob.position.x
	return {"scroll": mg._ground_scroll, "x": mg._ground_scroll_node.position.x, "obs": obs}


func _ground_check_frame(mg: Node, st: Dictionary) -> void:
	if st.has("missing"):
		return
	var node: Node2D = mg._ground_scroll_node
	var period: float = mg._ground_period
	var cur := _ground_sample(mg)
	var prev: Dictionary = st["prev"]
	st["prev"] = cur
	st["frames"] += 1
	var d_scroll: float = cur["scroll"] - prev["scroll"]
	var dx: float = cur["x"] - prev["x"]
	if dx > period / 2.0:
		dx -= period  # bungkus satu ulangan
	if d_scroll < 0.0 or dx > RUNNER_SYNC_TOL:
		st["backward"] += 1
	var err := absf(dx + d_scroll)
	var had_obs := false
	for id in cur["obs"]:
		if prev["obs"].has(id):
			had_obs = true
			var ob_dx: float = cur["obs"][id] - prev["obs"][id]
			err = maxf(err, absf(ob_dx - dx))
	if had_obs:
		st["obstacle_frames"] += 1
	st["sync_max"] = maxf(st["sync_max"], err)
	if err > RUNNER_SYNC_TOL:
		st["sync_bad"] += 1
	var tile := node.get_node("Tile") as TextureRect
	if node.position.x > 0.0 or node.position.x + tile.size.x * node.scale.x < 640.0:
		st["cover_bad"] += 1
	if mg._elapsed >= st["next_shot"]:
		st["next_shot"] += RUNNER_SEAM_EVERY
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		_seam_measure(img, mg, st)
		st["prev"] = _ground_sample(mg)


## Rata-rata warna tiap kolom di pita tanah; kolom sambungan ulangan gambar
## (x = node.x + k * ulangan) dibandingkan dengan rata-rata dua tetangganya.
func _seam_measure(img: Image, mg: Node, st: Dictionary) -> void:
	img.convert(Image.FORMAT_RGBA8)
	var k := img.get_width() / 640.0
	var y0 := int(RUNNER_SOIL_BAND.x * k)
	var y1 := int(RUNNER_SOIL_BAND.y * k)
	var cols: Array[Color] = []
	for x in img.get_width():
		var c := Color(0, 0, 0, 0)
		for y in range(y0, y1):
			c += img.get_pixel(x, y)
		cols.append(c / float(y1 - y0))
	var anomaly := func(x: int) -> float:
		if x <= 0 or x >= cols.size() - 1:
			return 0.0
		var m: Color = (cols[x - 1] + cols[x + 1]) / 2.0
		return absf(cols[x].r - m.r) + absf(cols[x].g - m.g) + absf(cols[x].b - m.b)
	var col_max := 0.0
	for x in range(1, cols.size() - 1):
		col_max = maxf(col_max, anomaly.call(x))
	var seam_max := 0.0
	var node_x: float = mg._ground_scroll_node.position.x
	var period: float = mg._ground_period
	var sx := node_x
	while sx < 640.0:
		if sx >= 0.0:
			var px := int(round(sx * k))
			for x in range(px - 1, px + 2):
				seam_max = maxf(seam_max, anomaly.call(x))
		sx += period
	st["seam_shots"] += 1
	st["seam_max"] = maxf(st["seam_max"], seam_max)
	st["col_max"] = maxf(st["col_max"], col_max)
	if seam_max > RUNNER_SEAM_MAX:
		_fail("runner: garis di sambungan tanah, dtk %.1f, beda %.3f" % [mg._elapsed, seam_max])


func _ground_check_report(st: Dictionary) -> void:
	if st.has("missing"):
		return
	print("[binar] tanah runner: %d frame (%d dengan rintangan), beda geseran tanah vs rintangan maks %.6f px, frame tidak sinkron %d, mundur %d, tidak menutup layar %d" % [
		st["frames"], st["obstacle_frames"], st["sync_max"], st["sync_bad"], st["backward"], st["cover_bad"]])
	print("[binar] tanah runner: %d foto pita tanah, beda kolom sambungan maks %.4f (batas %.2f), beda kolom mana pun maks %.4f" % [
		st["seam_shots"], st["seam_max"], RUNNER_SEAM_MAX, st["col_max"]])
	if st["frames"] < 1000 or st["obstacle_frames"] < 500:
		_fail("runner: cek tanah terlalu sedikit frame (%d / %d)" % [st["frames"], st["obstacle_frames"]])
	if st["sync_bad"] > 0 or st["backward"] > 0 or st["cover_bad"] > 0:
		_fail("runner: tanah tidak sinkron/mundur/bolong (%d/%d/%d)" % [st["sync_bad"], st["backward"], st["cover_bad"]])
	if st["seam_shots"] < 10:
		_fail("runner: foto pita tanah hanya %d" % st["seam_shots"])


# ------------------------------------------------------------------ gapura --

## Skala gapura untuk gambar pembanding (hanya di tes; scene tidak diubah).
const GATE_COMPARE_SCALE := 0.20
## Jarak minimal (px) atas lubang gapura di atas kepala Binar saat berdiri.
const GATE_HEAD_CLEARANCE := 20.0
## Posisi x Binar "tepat di depan gapura" (sebelum area pemicu).
const GATE_FRONT_X := 2975.0


## Ukuran gapura dari alpha gambarnya, dalam piksel sumber. Titik node Gate
## = piksel sumber -offset (tengah lubang, dasar batu).
func _gate_geometry(art: Sprite2D) -> Dictionary:
	var img := art.texture.get_image()
	if img.is_compressed():
		img.decompress()
	var origin := -art.offset
	var cx := int(origin.x)
	var y := int(origin.y) - 100
	while y > 0 and img.get_pixel(cx, y).a < 0.5:
		y -= 1
	var hole_top := y + 1
	var base := img.get_height() - 1
	while base > 0:
		var n := 0
		for x in range(0, img.get_width(), 2):
			if img.get_pixel(x, base).a >= 0.5:
				n += 2
		if n >= 200:
			break
		base -= 1
	return {"img": img, "hole_top": hole_top, "base": base, "used": img.get_used_rect()}


## Titik piksel sumber gambar gapura -> koordinat dunia.
func _gate_to_world(art: Sprite2D, px: Vector2) -> Vector2:
	return art.get_global_transform() * (art.offset + px)


## Lebar lubang (px dunia) pada ketinggian dunia world_y, dari kolom tengah.
func _gate_hole_width(art: Sprite2D, geo: Dictionary, world_y: float) -> float:
	var img: Image = geo["img"]
	var local := art.get_global_transform().affine_inverse() * Vector2(0, world_y) - art.offset
	var sy := clampi(int(local.y), 0, img.get_height() - 1)
	var cx := int(-art.offset.x)
	var l := cx
	var r := cx
	while l > 0 and img.get_pixel(l, sy).a < 0.5:
		l -= 1
	while r < img.get_width() - 1 and img.get_pixel(r, sy).a < 0.5:
		r += 1
	return (r - l) * art.global_scale.x


## Laporkan apakah bagian gapura yang terlihat menumpuk dengan kotak HUD.
func _gate_vs_hud(ex: Node, art: Sprite2D, geo: Dictionary, label: String) -> void:
	var img: Image = geo["img"]
	var to_tex := art.get_global_transform().affine_inverse() * ex.get_viewport().get_canvas_transform().affine_inverse()
	var used: Rect2i = geo["used"]
	var top_screen: Vector2 = ex.get_viewport().get_canvas_transform() * _gate_to_world(art, Vector2(used.position))
	var hud_bottom := 0.0
	var hits := 0
	for r in _hud_rects(ex):
		hud_bottom = maxf(hud_bottom, r.end.y)
		var n := 0
		var x := r.position.x
		while x < r.end.x:
			var yy := r.position.y
			while yy < r.end.y:
				var t: Vector2 = to_tex * Vector2(x, yy) - art.offset
				if t.x >= 0 and t.y >= 0 and t.x < img.get_width() and t.y < img.get_height() \
						and img.get_pixel(int(t.x), int(t.y)).a >= 0.5:
					n += 1
				yy += 1.0
			x += 1.0
		if n > 0:
			hits += 1
			print("[binar] gapura %s: menumpuk HUD %s, %d px" % [label, _rect_str(r), n])
	print("[binar] gapura %s: puncak gapura y=%.0f (layar), bawah HUD terendah y=%.0f, HUD tertumpuk: %d" % [
		label, top_screen.y, hud_bottom, hits])
	if hits > 0:
		print("[binar] PERHATIAN: gapura %s menumpuk HUD (dilaporkan, HUD tidak diubah)" % label)


func _walk_to(ex: Node, p: BinarPlayer, target_x: float, stop_on_popup := true) -> void:
	var action := "move_right" if target_x > p.global_position.x else "move_left"
	Input.action_press(action)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000:
		await get_tree().physics_frame
		var x := p.global_position.x
		if (action == "move_right" and x >= target_x) or (action == "move_left" and x <= target_x):
			break
		if stop_on_popup and ex._gate_popup != null and is_instance_valid(ex._gate_popup):
			break
	Input.action_release(action)
	await _wait(0.9)  # Binar berhenti, kamera selesai menyusul


## Lompat di tempat, foto di puncak lompatan.
func _jump_shot(p: BinarPlayer, shot_name: String) -> void:
	Input.action_press("jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("jump")
	var t0 := Time.get_ticks_msec()
	var shot_done := false
	while Time.get_ticks_msec() - t0 < 2500:
		await get_tree().physics_frame
		if not shot_done and p.velocity.y >= 0.0 and not p.is_on_floor():
			shot_done = true
			print("[binar] %s: kepala di puncak y=%.0f" % [shot_name, _player_screen_rect(p).position.y])
			await _shot(shot_name)
		if shot_done and p.is_on_floor():
			break
	if not shot_done:
		_fail("%s: Binar tidak melompat" % shot_name)
	await _wait(0.3)


func _press_button(root: Node, text: String) -> bool:
	for c in root.find_children("*", "Button", true, false):
		if (c as Button).text == text:
			(c as Button).pressed.emit()
			return true
	return false


func _check_gapura(biome_id: String) -> void:
	GameState.current_biome = biome_id
	GameState.bubble_tutorial_seen = true
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _wait(1.2)
	var p: BinarPlayer = ex._player
	var gate := ex.get_node_or_null("Placeholders/Gate") as Node2D
	var art := ex.get_node_or_null("Placeholders/Gate/ArtSprite") as Sprite2D
	var glow := ex.get_node_or_null("Placeholders/Gate/Glow") as Sprite2D
	if gate == null or art == null or glow == null:
		_fail("%s: node Gate/ArtSprite/Glow tidak lengkap" % biome_id)
		ex.queue_free()
		return
	for old in ["PoleL", "PoleR"]:
		if gate.get_node_or_null(old) != null:
			_fail("%s: placeholder %s masih ada" % [biome_id, old])
	if gate.position.x != ex.GATE_X:
		_fail("%s: Gate x %.0f != GATE_X %.0f" % [biome_id, gate.position.x, ex.GATE_X])

	# Urutan gambar: cahaya < gapura < Binar.
	var ph: Node = ex.get_node("Placeholders")
	if not (ph.get_index() < p.get_index() and p.z_index == 0 and art.z_index == 0 and glow.z_index == 0):
		_fail("%s: Binar tidak digambar di depan gapura" % biome_id)
	if glow.get_index() > art.get_index():
		_fail("%s: cahaya di depan gambar gapura" % biome_id)

	# Warna per biome.
	var want_tint: Color = ex.GATE_TINTS.get(biome_id, Color.WHITE)
	if not art.modulate.is_equal_approx(want_tint):
		_fail("%s: warna gapura %s, seharusnya %s" % [biome_id, art.modulate, want_tint])
	print("[binar] gapura %s: warna %s" % [biome_id, art.modulate.to_html(false)])

	# Ukuran dari alpha gambar.
	var geo := _gate_geometry(art)
	var base_y := _gate_to_world(art, Vector2(0, geo["base"])).y
	var hole_top_y := _gate_to_world(art, Vector2(0, geo["hole_top"])).y
	var head_y := p.global_position.y + BinarPlayer.FOOT_Y - p.body_size().y
	var used: Rect2i = geo["used"]
	var tl := _gate_to_world(art, Vector2(used.position))
	var br := _gate_to_world(art, Vector2(used.end))
	var waist_w := _gate_hole_width(art, geo, ex.GROUND_TOP - p.body_size().y / 2.0)
	var feet_w := _gate_hole_width(art, geo, ex.GROUND_TOP - 6.0)
	print("[binar] gapura %s: skala %.2f, tampil %.0fx%.0f (x %.0f..%.0f, atas y %.0f), dasar y %.1f (tanah %.0f)" % [
		biome_id, art.global_scale.x, br.x - tl.x, br.y - tl.y, tl.x, br.x, tl.y, base_y, ex.GROUND_TOP])
	print("[binar] gapura %s: lubang atas y %.1f (tinggi %.0f), kepala Binar y %.1f -> jarak %.1f; lebar lubang pinggang %.0f, kaki %.0f, badan %.0f" % [
		biome_id, hole_top_y, ex.GROUND_TOP - hole_top_y, head_y, head_y - hole_top_y, waist_w, feet_w, p.body_size().x])
	if absf(base_y - ex.GROUND_TOP) > 2.0:
		_fail("%s: dasar gapura y %.1f tidak di tanah" % [biome_id, base_y])
	if head_y - hole_top_y < GATE_HEAD_CLEARANCE:
		_fail("%s: atas lubang terlalu dekat kepala (%.1f px)" % [biome_id, head_y - hole_top_y])
	if minf(waist_w, feet_w) < p.body_size().x + 6.0:
		_fail("%s: lubang terlalu sempit (%.0f px)" % [biome_id, minf(waist_w, feet_w)])

	# Berjalan dari awal sampai tepat di depan gapura.
	await _walk_to(ex, p, GATE_FRONT_X)
	if ex._gate_popup != null and is_instance_valid(ex._gate_popup):
		_fail("%s: gerbang terpicu sebelum x %.0f" % [biome_id, GATE_FRONT_X])
	_gate_vs_hud(ex, art, geo, biome_id + " depan")
	await _shot("gapura_%s_depan" % biome_id)
	await _jump_shot(p, "gapura_%s_lompat_depan" % biome_id)

	# Cahaya berdenyut.
	var a_min := 1.0
	var a_max := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3600:
		await get_tree().process_frame
		a_min = minf(a_min, glow.modulate.a)
		a_max = maxf(a_max, glow.modulate.a)
	print("[binar] gapura %s: cahaya alpha %.2f..%.2f" % [biome_id, a_min, a_max])
	if a_max - a_min < 0.3:
		_fail("%s: cahaya tidak berdenyut (%.2f..%.2f)" % [biome_id, a_min, a_max])

	# Akhir level: area pemicu tidak diubah.
	await _walk_to(ex, p, ex.GATE_X + 100.0)
	if ex._gate_popup == null or not is_instance_valid(ex._gate_popup):
		_fail("%s: gerbang tidak terpicu (x=%.0f)" % [biome_id, p.global_position.x])
		ex.queue_free()
		await _wait(0.3)
		return
	print("[binar] gapura %s: gerbang terpicu pada x=%.0f (GATE_X %.0f)" % [biome_id, p.global_position.x, ex.GATE_X])
	await _shot("gapura_%s_akhir" % biome_id)

	# "Jelajahi lagi" lalu lewat lubang gapura (tidak memicu ulang selama di area).
	if not _press_button(ex._gate_popup, "Jelajahi lagi"):
		_fail("%s: tombol Jelajahi lagi tidak ada" % biome_id)
	await _wait(0.3)
	await _walk_to(ex, p, ex.GATE_X)
	_gate_vs_hud(ex, art, geo, biome_id + " lewat")
	await _shot("gapura_%s_lewat" % biome_id)
	if biome_id == "hujan":
		var s0 := art.scale
		var g0 := glow.scale
		var gp0 := glow.position
		var k := GATE_COMPARE_SCALE / s0.x
		art.scale = s0 * k
		glow.scale = g0 * k
		glow.position = gp0 * k
		_gate_vs_hud(ex, art, _gate_geometry(art), "hujan skala %.2f" % GATE_COMPARE_SCALE)
		await _shot("gapura_hujan_lewat_skala%03d" % int(round(GATE_COMPARE_SCALE * 100.0)))
		art.scale = s0
		glow.scale = g0
		glow.position = gp0
	await _jump_shot(p, "gapura_%s_lompat_lewat" % biome_id)

	# Keluar area lalu masuk lagi: popup muncul lagi, "Siap, ayo!" -> briefing.
	await _walk_to(ex, p, ex.GATE_X + 90.0, false)
	await _walk_to(ex, p, ex.GATE_X - 40.0)
	if ex._gate_popup == null or not is_instance_valid(ex._gate_popup):
		_fail("%s: gerbang tidak terpicu ulang" % biome_id)
	else:
		_press_button(ex._gate_popup, "Siap, ayo!")
		await _wait(0.5)
		if ex._briefing == null or not is_instance_valid(ex._briefing):
			_fail("%s: briefing tidak muncul" % biome_id)
		else:
			await _shot("gapura_%s_briefing" % biome_id)
	AudioManager.stop_voice()
	ex.queue_free()
	await _wait(0.3)


# -------------------------------------------------------------------- tepi --

## Jumlah piksel hitam di 3 kolom terluar kiri dan kanan, pada pita tanah
## (y desain 326..359). Hasil: [kiri, kanan].
func _edge_black(img: Image) -> Array[int]:
	var k := img.get_width() / 640.0
	var cols := int(ceil(3.0 * k))
	var out: Array[int] = [0, 0]
	for y in range(int(326.0 * k), img.get_height()):
		for i in cols:
			for side in 2:
				var x := i if side == 0 else img.get_width() - 1 - i
				var c := img.get_pixel(x, y)
				if c.r + c.g + c.b < 0.15:
					out[side] += 1
	return out


func _shot_edges(shot_name: String) -> void:
	var img := await _shot(shot_name)
	var black := _edge_black(img)
	print("[binar] %s: piksel hitam di tepi kiri %d, kanan %d" % [shot_name, black[0], black[1]])
	if black[0] > 0 or black[1] > 0:
		_fail("%s: tepi layar hitam (kiri %d, kanan %d)" % [shot_name, black[0], black[1]])


## Jalan ke satu arah sampai Binar berhenti (menempel tembok).
func _walk_until_blocked(p: BinarPlayer, action: String) -> void:
	Input.action_press(action)
	var last := p.global_position.x
	var still := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000 and still < 10:
		await get_tree().physics_frame
		still = still + 1 if absf(p.global_position.x - last) < 0.01 else 0
		last = p.global_position.x
	Input.action_release(action)
	await _wait(0.9)


func _check_tepi(biome_id: String) -> void:
	GameState.current_biome = biome_id
	GameState.bubble_tutorial_seen = true
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _wait(1.2)
	var p: BinarPlayer = ex._player
	var cam := ex.get_viewport().get_camera_2d()
	var inset: Array = ex.CAMERA_EDGE_INSET.get(biome_id, [0, 0])
	var want_l := int(inset[0])
	var want_r := int(ex.LEVEL_LENGTH) - int(inset[1])
	print("[binar] tepi %s: kamera %d..%d (seharusnya %d..%d)" % [biome_id, cam.limit_left, cam.limit_right, want_l, want_r])
	if cam.limit_left != want_l or cam.limit_right != want_r:
		_fail("%s: batas kamera %d..%d, seharusnya %d..%d" % [biome_id, cam.limit_left, cam.limit_right, want_l, want_r])

	# Posisi start tidak bergeser dan tidak terjepit tembok.
	var start := ex.get_node("PlayerStart") as Node2D
	var feet := p.global_position.y + BinarPlayer.FOOT_Y
	var body := Rect2(p.global_position + Vector2(-p.body_size().x / 2.0, BinarPlayer.FOOT_Y - p.body_size().y), p.body_size())
	var wall := ex.get_node("LeftWall") as Node2D
	var wall_shape := wall.get_node("CollisionShape2D") as CollisionShape2D
	var wall_right := wall.global_position.x + (wall_shape.shape as RectangleShape2D).size.x / 2.0
	print("[binar] tepi %s: start x %.1f (PlayerStart %.1f), kaki y %.1f, tepi kiri badan x %.1f, tembok kanan x %.1f" % [
		biome_id, p.global_position.x, start.global_position.x, feet, body.position.x, wall_right])
	# Sejak zahy-kontrol-sentuh: start = maks(PlayerStart, explore.PLAYER_START_X).
	var want_start := maxf(start.global_position.x, ex.PLAYER_START_X)
	if absf(p.global_position.x - want_start) > 0.5:
		_fail("%s: posisi start %.1f, seharusnya %.1f" % [biome_id, p.global_position.x, want_start])
	if absf(feet - ex.GROUND_TOP) > 1.0:
		_fail("%s: kaki di start tidak di tanah (y %.1f)" % [biome_id, feet])
	if body.position.x < wall_right + 10.0:
		_fail("%s: Binar di start terlalu dekat tembok" % biome_id)
	if absf(wall_right - want_l) > 0.5:
		_fail("%s: tembok kiri di x %.1f, seharusnya %d" % [biome_id, wall_right, want_l])
	await _shot_edges("tepi_%s_start" % biome_id)

	# Menempel tembok kiri: badan tidak terpotong tepi layar.
	await _walk_until_blocked(p, "move_left")
	var scr := _player_screen_rect(p)
	print("[binar] tepi %s: menempel tembok, x %.1f, badan di layar %s" % [biome_id, p.global_position.x, _rect_str(scr)])
	if scr.position.x < -0.5:
		_fail("%s: Binar terpotong tepi kiri layar (%s)" % [biome_id, _rect_str(scr)])
	await _shot_edges("tepi_%s_tembok_kiri" % biome_id)

	# Ujung kanan (lewat gerbang: "Jelajahi lagi").
	var target: float = ex.LEVEL_LENGTH - 40.0
	await _walk_to(ex, p, target)
	if ex._gate_popup != null and is_instance_valid(ex._gate_popup):
		_press_button(ex._gate_popup, "Jelajahi lagi")
		await _wait(0.3)
		await _walk_to(ex, p, target)
	print("[binar] tepi %s: ujung kanan x %.1f, kamera kiri layar x %.1f" % [
		biome_id, p.global_position.x, -ex.get_viewport().get_canvas_transform().origin.x])
	if p.global_position.x < target - 1.0:
		_fail("%s: Binar tidak sampai ujung kanan (x %.1f)" % [biome_id, p.global_position.x])
	await _shot_edges("tepi_%s_kanan" % biome_id)
	AudioManager.stop_voice()
	ex.queue_free()
	await _wait(0.3)


# ------------------------------------------------- rintangan runner --

## Selisih dasar gambar rintangan vs kaki Binar yang masih diterima (px desain).
const RINTANGAN_TOL := 0.5


## Render ulang lalu ambil gambar viewport.
func _grab() -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Kotak piksel (px desain) yang berubah saat node disembunyikan.
func _diff_rect(node: CanvasItem) -> Rect2:
	var a := await _grab()
	node.visible = false
	var b := await _grab()
	node.visible = true
	var k := float(a.get_width()) / 640.0
	var minx := 1 << 30
	var miny := 1 << 30
	var maxx := -1
	var maxy := -1
	for y in a.get_height():
		for x in a.get_width():
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.06:
				minx = mini(minx, x)
				maxx = maxi(maxx, x)
				miny = mini(miny, y)
				maxy = maxi(maxy, y)
	if maxx < 0:
		return Rect2()
	return Rect2(minx / k, miny / k, (maxx + 1 - minx) / k, (maxy + 1 - miny) / k)


## Baris teratas tanah (px desain) yang tertutup penuh di rentang kolom [x0, x1].
func _ground_line(mg: Node, x0: float, x1: float) -> Vector2:
	var node: CanvasItem = mg._ground_scroll_node
	var a := await _grab()
	node.visible = false
	var b := await _grab()
	node.visible = true
	var k := float(a.get_width()) / 640.0
	var top := INF
	var solid := INF
	for y in a.get_height():
		var hit := 0
		var n := 0
		for x in range(int(x0 * k), int(x1 * k)):
			n += 1
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.06:
				hit += 1
		if hit > 0 and top == INF:
			top = y / k
		if n > 0 and hit >= n * 0.9 and solid == INF:
			solid = y / k
	return Vector2(top, solid)


func _check_rintangan() -> void:
	seed(4242)
	var mg := _make_runner()
	add_child(mg)
	var p: BinarPlayer = mg._player
	for i in 90:
		await get_tree().physics_frame
		if p.is_on_floor() and i > 30:
			break
	# Bekukan runner: tidak ada spawn/geser/harimau lagi.
	for ob in mg._obstacles.duplicate():
		mg._remove_obstacle(ob)
	mg.process_mode = Node.PROCESS_MODE_DISABLED
	if mg._tiger != null:
		mg._tiger.visible = false
	# Satu batu dan satu kayu, dibuat lewat _spawn_obstacle() asli.
	var made := {}
	var tries := 0
	while made.size() < 2 and tries < 40:
		tries += 1
		mg._spawn_obstacle()
		var ob: Node2D = mg._obstacles.back()
		var visual: Node2D = null
		for c in ob.get_children():
			if c is Node2D and not (c is CollisionShape2D):
				visual = c
		var kind := "batu" if visual != null and String(visual.name).begins_with("Rock") else "kayu"
		if made.has(kind):
			mg._remove_obstacle(ob)
			continue
		ob.position.x = 330.0 if kind == "batu" else 470.0
		made[kind] = [ob, visual]
	await _wait(0.1)
	await _shot("rintangan")
	var feet := await _diff_rect(p.sprite)
	var shadow_node := p.get_node_or_null("Shadow") as CanvasItem
	var shadow := Rect2()
	if shadow_node != null:
		shadow = await _diff_rect(shadow_node)
	print("[binar] rintangan: ground_top %.1f, kaki Binar (gambar) bawah y %.2f, bayangan y %.2f..%.2f" % [
		mg.ground_top, feet.end.y, shadow.position.y, shadow.end.y])
	for kind in ["batu", "kayu"]:
		if not made.has(kind):
			_fail("rintangan: %s tidak muncul" % kind)
			continue
		var ob: Node2D = made[kind][0]
		var visual: Node2D = made[kind][1]
		var r := await _diff_rect(visual)
		var g := await _ground_line(mg, r.position.x + 2.0, r.end.x - 2.0)
		var cs := ob.get_child(0) as CollisionShape2D
		var box: Vector2 = (cs.shape as RectangleShape2D).size
		var hit_bottom := ob.position.y + cs.position.y + box.y / 2.0
		var gap := feet.end.y - r.end.y
		print("[binar] rintangan %s: gambar y %.2f..%.2f (offset gambar %.2f), dasar vs kaki Binar %+.2f px, rumput tanah mulai y %.2f / penuh y %.2f, hitbox %s dasar y %.2f" % [
			kind, r.position.y, r.end.y, visual.position.y, gap, g.x, g.y, box, hit_bottom])
		if absf(gap) > RINTANGAN_TOL:
			_fail("rintangan %s: dasar gambar %.2f px dari kaki Binar" % [kind, gap])
		if box != mg.obstacle_collision_size or absf(hit_bottom - mg.ground_top) > 0.01:
			_fail("rintangan %s: hitbox berubah (%s, dasar %.2f)" % [kind, box, hit_bottom])
	await _shot("rintangan_akhir")
	mg.queue_free()
	await _wait(0.3)
