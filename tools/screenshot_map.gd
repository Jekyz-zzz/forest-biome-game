extends Node
## Script debug: mengambil screenshot peta dalam beberapa kondisi.
##
## Jalankan dari folder proyek (JANGAN pakai --headless, butuh render):
##   <godot.exe> --path . res://tools/screenshot_map.tscn
##
## Semua kondisi diatur di memori, TETAPI map.gd _ready() memanggil
## GameState.take_map_news(), yang menyimpan save bila tahap peta / bioma
## selesai berubah. Jadi save asli ikut tertimpa kondisi terakhir: cadangkan
## %APPDATA%/Godot/app_userdata/Rimbana/kebangkitan_save.json sebelum
## menjalankan dan kembalikan sesudahnya.
## Bayangan ikon zona (ArtShadow + GroundShadow, biome_zone.gd): ada, di
## belakang Art, zona tetap seukuran scene, dan dalam pose diam/hover/tekan
## bayangan maupun gambar tidak mengubah piksel label nama/status zona atau
## titik-titik jalur kuning (beda gambar dengan vs tanpa bayangan/gambar).
## Gambar pose: map_<kondisi>_<pose>.png.
## Juga mengecek tombol rumah "Menu Utama" (TopBar/MainMenuButton) dan nama
## zona di tiap kondisi, lalu mencetak "masalah layout: N" (target 0).
## Hasil: screenshots/debug/map_<kondisi>.png, lalu game keluar sendiri.

const MAP_SCENE := "res://scenes/map.tscn"
const OUT_DIR := "res://screenshots/debug"
## Frame yang ditunggu sebelum mengambil gambar (biar layout & texture siap).
const WAIT_FRAMES := 12

## jumlah bibit/pupuk menentukan tahap peta (lihat GameState).
## Peta baru menghijau setelah ada bibit DAN pupuk.
## completed = bioma yang dianggap sudah diselamatkan + kuis selesai.
const CASES := [
	{"name": "stage0", "seeds": 0, "kompos": 0, "super": 0, "completed": []},
	{"name": "seed_only", "seeds": 4, "kompos": 0, "super": 0, "completed": []},
	{"name": "stage1", "seeds": 3, "kompos": 1, "super": 0, "completed": []},
	{"name": "stage2", "seeds": 6, "kompos": 1, "super": 0, "completed": []},
	{"name": "stage3", "seeds": 18, "kompos": 4, "super": 2, "completed": []},
	{"name": "mangrove_locked", "seeds": 7, "kompos": 1, "super": 0,
		"completed": ["hujan"]},
	{"name": "mangrove_unlocked", "seeds": 7, "kompos": 1, "super": 0,
		"completed": ["hujan", "sabana"]},
]


func _ready() -> void:
	GameState.apply_game_window()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await get_tree().process_frame

	var map_scene := load(MAP_SCENE) as PackedScene
	for c in CASES:
		_apply_case(c)
		var map := map_scene.instantiate()
		add_child(map)
		for i in WAIT_FRAMES:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/map_%s.png" % [OUT_DIR, c["name"]]
		var err := get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
		print("[screenshot_map] %s  stage=%d  -> %s (%s)" % [
			c["name"], GameState.get_map_stage(), path, error_string(err)])
		_check_layout(map, String(c["name"]))
		await _check_zone_shadows(map, String(c["name"]))
		map.queue_free()
		await get_tree().process_frame

	print("[screenshot_map] masalah layout: %d" % _problems)
	get_tree().quit()


# ------------------------------------------------------------- cek tata letak --

var _problems := 0


## Nama zona yang diharapkan (ikon zona baru tanpa tulisan nama).
const ZONE_TITLES := {
	"hujan": "Hutan Hujan Tropis",
	"sabana": "Hutan Sabana",
	"mangrove": "Hutan Bakau",
}


## Tombol rumah "Menu Utama" (TopBar/MainMenuButton) = cermin tombol gerigi:
## ukuran sama, jarak ke tepi kiri = jarak gerigi ke tepi kanan, sejajar
## vertikal, ikon GearIcon dengan simbol rumah. Papan tombol (juga saat
## membesar 1,08x karena hover) utuh di layar dan tidak menimpa judul, ikon
## zona, koin, SHOP, atau gerigi. Lalu cek label nama zona.
func _check_layout(map: Node, case_name: String) -> void:
	var btn := map.get_node("TopBar/MainMenuButton") as Control
	var gear_btn := map.get_node("TopBar/SettingButton") as Control
	var r := btn.get_global_rect()
	var g := gear_btn.get_global_rect()
	var left_gap := r.position.x
	var right_gap := 640.0 - g.end.x
	if not r.size.is_equal_approx(g.size):
		_fail(case_name, "ukuran tombol rumah %s, gerigi %s" % [r.size, g.size])
	if absf(left_gap - right_gap) > 0.01:
		_fail(case_name, "jarak tepi kiri %.1f, gerigi ke tepi kanan %.1f" % [left_gap, right_gap])
	if absf(r.position.y - g.position.y) > 0.01:
		_fail(case_name, "tombol rumah y %.1f, gerigi y %.1f" % [r.position.y, g.position.y])
	var icon := btn.get_node_or_null("HomeIcon")
	if not (icon is GearIcon) or (icon as GearIcon).symbol != GearIcon.Symbol.HOME:
		_fail(case_name, "tombol rumah tanpa ikon rumah (HomeIcon, GearIcon symbol HOME)")
	var gear_icon := gear_btn.get_node_or_null("GearIcon")
	if gear_icon is GearIcon and icon is GearIcon and (icon as GearIcon)._texture == null \
			and (gear_icon as GearIcon)._texture != null:
		_fail(case_name, "gerigi memakai gambar, rumah masih digambar kode (gaya beda)")
	var board := _gear_rect(btn)
	var screen := Rect2(Vector2.ZERO, Vector2(640, 360))
	if not screen.encloses(board):
		_fail(case_name, "papan tombol rumah keluar layar %s" % board)
	var others := {
		"judul": _title_rect(map.get_node("TitleArt") as TextureRect),
		"koin": (map.get_node("TopBar/CoinIcon") as Control).get_global_rect().merge(
			(map.get_node("TopBar/CoinLabel") as Control).get_global_rect()),
		"SHOP": (map.get_node("TopBar/ShopButton") as Control).get_global_rect(),
		"gerigi": _gear_rect(gear_btn),
	}
	for zone in map.get_node("Zones").get_children():
		if zone is Control and (zone as Control).visible:
			others["zona " + str(zone.name)] = (zone as Control).get_global_rect()
	for part in others:
		var o: Rect2 = others[part]
		if board.intersects(o):
			_fail(case_name, "tombol rumah menimpa %s (%s vs %s)" % [part, board, o])
	print("[screenshot_map] %s: tombol rumah %s, gerigi %s, jarak tepi kiri %.1f / kanan %.1f, papan saat hover %s, judul %s" % [
		case_name, r, g, left_gap, right_gap, board, others["judul"]])
	_check_zone_titles(map, case_name)


## Label nama zona: teks benar, tampil, di bawah gambar dan di atas status,
## muat di lebar zona (zona memotong isi di luar kotaknya), utuh di layar.
func _check_zone_titles(map: Node, case_name: String) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(640, 360))
	var parts: Array[String] = []
	for zone in map.get_node("Zones").get_children():
		if not (zone is BiomeZone):
			continue
		var z := zone as BiomeZone
		var title := z.get_node("Content/Title") as Label
		var status := z.get_node("Content/StatusRow/Status") as Label
		var art := z.get_node("Art") as TextureRect
		var want: String = ZONE_TITLES.get(z.biome_id, "")
		var tr := title.get_global_rect()
		var sr := status.get_global_rect()
		var zr := z.get_global_rect()
		var font := title.get_theme_font("font")
		var fs := title.get_theme_font_size("font_size")
		# Outline melebar setengah outline_size di tiap sisi.
		var text_w := font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x \
			+ title.get_theme_constant("outline_size")
		parts.append("%s \"%s\" y %.1f-%.1f, status y %.1f, lebar %.0f/%.0f" % [
			z.biome_id, title.text, tr.position.y, tr.end.y, sr.position.y, text_w, zr.size.x])
		if not title.is_visible_in_tree() or title.text != want:
			_fail(case_name, "nama zona %s \"%s\" (tampil %s), harusnya \"%s\"" % [
				z.biome_id, title.text, title.is_visible_in_tree(), want])
		if title.theme_type_variation != &"ZoneTitleLabel":
			_fail(case_name, "nama zona %s tidak memakai ZoneTitleLabel (Hey Comic tebal)" % z.biome_id)
		if tr.end.y > sr.position.y + 0.5:
			_fail(case_name, "nama zona %s tidak di atas status" % z.biome_id)
		if art.visible and tr.position.y < art.get_global_rect().end.y - 0.5:
			_fail(case_name, "nama zona %s menimpa gambar" % z.biome_id)
		if text_w > zr.size.x + 0.5:
			_fail(case_name, "nama zona %s selebar %.0f px, zona %.0f px (terpotong)" % [
				z.biome_id, text_w, zr.size.x])
		if sr.end.y > zr.end.y + 0.5 or not screen.encloses(tr) or not screen.encloses(sr):
			_fail(case_name, "nama/status zona %s keluar kotak zona atau layar" % z.biome_id)
	print("[screenshot_map] %s: nama zona: %s" % [case_name, "; ".join(parts)])


## Kotak zona di map.tscn (offset kiri, atas, kanan, bawah); tidak boleh berubah.
const ZONE_RECTS := {
	"ZoneHujan": Rect2(284, 38, 107, 102),
	"ZoneSabana": Rect2(148, 171, 92, 116),
	"ZoneMangrove": Rect2(431, 202, 100, 115),
}
## Kondisi yang dicek pikselnya dalam tiap pose (lambat), dan jarak px desain
## di sekeliling kotak zona yang dipindai.
const POSE_CASES := ["stage0", "stage3"]
const ZONE_SCAN_MARGIN := 24.0
## Warna titik-titik jalur di latar peta (#fde45a).
const PATH_COLOR := Color("fde45a")
## Pose zona: skala dan putaran (pengali _tilt) seperti animasi biome_zone.gd:
## hover 1,06 + miring, tekan (klik) 1,08.
const ZONE_POSES := [
	{"name": "diam", "scale": 1.0, "tilt": 0.0},
	{"name": "hover", "scale": 1.06, "tilt": 1.0},
	{"name": "tekan", "scale": 1.08, "tilt": 0.0},
]


func _check_zone_shadows(map: Node, case_name: String) -> void:
	var zones: Array[BiomeZone] = []
	for z in map.get_node("Zones").get_children():
		if z is BiomeZone:
			zones.append(z)
	var parts: Array[String] = []
	for z in zones:
		var want: Rect2 = ZONE_RECTS.get(str(z.name), Rect2())
		var zr := Rect2(z.position, z.size)
		if not zr.is_equal_approx(want):
			_fail(case_name, "kotak %s berubah: %s, scene %s" % [z.name, zr, want])
		var art := z.get_node("Art") as TextureRect
		var sh := z.get_node_or_null("ArtShadow") as TextureRect
		var gr := z.get_node_or_null("GroundShadow") as TextureRect
		if sh == null or gr == null or not sh.visible or not gr.visible:
			_fail(case_name, "%s tanpa bayangan (ArtShadow/GroundShadow)" % z.name)
			continue
		if not (gr.get_index() < sh.get_index() and sh.get_index() < art.get_index()):
			_fail(case_name, "%s: urutan bayangan salah (harus GroundShadow, ArtShadow, Art)" % z.name)
		if sh.mouse_filter != Control.MOUSE_FILTER_IGNORE or gr.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			_fail(case_name, "%s: bayangan menangkap mouse" % z.name)
		var title_top := (z.get_node("Content") as Control).position.y
		if sh.position.y + sh.size.y > title_top + 0.01 or gr.position.y + gr.size.y > title_top + 0.01:
			_fail(case_name, "%s: kotak bayangan turun ke judul (y %.1f / %.1f, judul %.1f)" % [
				z.name, sh.position.y + sh.size.y, gr.position.y + gr.size.y, title_top])
		var fade := 0.0
		if art.material is ShaderMaterial:
			fade = float((art.material as ShaderMaterial).get_shader_parameter("bottom_fade"))
		if (z.biome_id == "sabana") != (fade > 0.0):
			_fail(case_name, "%s: pudar bawah %.2f (hanya Sabana yang terpotong di tepi bawah)" % [z.name, fade])
		# Tabel cadangan (untuk web) harus sama dengan isi gambar sebenarnya.
		var img := art.texture.get_image()
		if img.is_compressed():
			img.decompress()
		var file := art.texture.resource_path.get_file()
		var table: Variant = BiomeZone.ART_USED_RECTS.get(file)
		if table == null or table != img.get_used_rect():
			_fail(case_name, "BiomeZone.ART_USED_RECTS[\"%s\"] = %s, gambar %s" % [file, table, img.get_used_rect()])
		parts.append("%s pudar %.2f elips %s" % [z.biome_id, fade, Rect2(gr.position, gr.size)])
	print("[screenshot_map] %s: bayangan zona: %s" % [case_name, "; ".join(parts)])

	# Cek piksel (lambat) hanya di peta gersang dan hijau penuh.
	if not case_name in POSE_CASES:
		return
	# Kursor mouse sungguhan bisa memicu animasi hover di tengah cek: matikan
	# input mouse zona dan hentikan tween-nya selama cek pose.
	for z in zones:
		z.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if z._anim_tween != null and z._anim_tween.is_valid():
			z._anim_tween.kill()
	for pose in ZONE_POSES:
		for z in zones:
			z.scale = Vector2.ONE * float(pose["scale"])
			z.rotation = z._tilt * float(pose["tilt"])
		var full := await _grab()
		# Skala dari gambar tangkapan (ukuran tekstur viewport tidak selalu sama).
		var k := full.get_width() / 640.0
		var regions: Array[Rect2i] = []
		for z in zones:
			var r := z.get_global_rect().grow(ZONE_SCAN_MARGIN)
			regions.append(Rect2i(Rect2(r.position * k, r.size * k)))
		_set_zone_parts(zones, ["ArtShadow", "GroundShadow"], false)
		var no_shadow := await _grab()
		_set_zone_parts(zones, ["Art"], false)
		var bare := await _grab()
		_set_zone_parts(zones, ["ArtShadow", "GroundShadow", "Art"], true)
		full.save_png(ProjectSettings.globalize_path("%s/map_%s_%s.png" % [OUT_DIR, case_name, pose["name"]]))
		var label_boxes: Array = []
		for z in zones:
			for path in ["Content/Title", "Content/StatusRow/Status"]:
				label_boxes.append(_label_box(z.get_node(path) as Control, k))
		# Bayangan: beda full vs no_shadow. Gambar + bayangan: beda full vs bare.
		var sh_hits := _diff_hits(full, no_shadow, no_shadow, label_boxes, regions)
		var all_hits := _diff_hits(full, bare, bare, label_boxes, regions)
		print("[screenshot_map] %s %s: bayangan kena label %d px, titik jalur %d px; gambar+bayangan kena label %d px, titik jalur %d px (titik jalur terpindai %d px)" % [
			case_name, pose["name"], sh_hits[0], sh_hits[1], all_hits[0], all_hits[1], all_hits[2]])
		if sh_hits[0] + sh_hits[1] + all_hits[0] + all_hits[1] > 0:
			_fail(case_name, "pose %s: bayangan/gambar zona menimpa label atau titik jalur" % pose["name"])
	for z in zones:
		z.scale = Vector2.ONE
		z.rotation = 0.0
		z.mouse_filter = Control.MOUSE_FILTER_STOP


func _grab() -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _set_zone_parts(zones: Array[BiomeZone], names: Array, on: bool) -> void:
	for z in zones:
		for n in names:
			var c := z.get_node_or_null(n) as CanvasItem
			if c != null:
				c.visible = on


## Kotak label untuk cek piksel: [transform px gambar -> lokal label, kotak
## lokal]. Ikut skala/putaran zona. Kotak diciutkan LABEL_EDGE px desain
## supaya piksel tepi yang hanya tersentuh setengah (antialias) tidak dihitung.
const LABEL_EDGE := 0.5


func _label_box(c: Control, k: float) -> Array:
	# px gambar -> px desain (bagi k) -> lokal label (invers transform global).
	var to_local := c.get_global_transform().affine_inverse() \
		* Transform2D(0.0, Vector2.ONE / k, 0.0, Vector2.ZERO)
	return [to_local, Rect2(Vector2.ZERO, c.size).grow(-LABEL_EDGE)]


## [px berbeda di dalam kotak label, px berbeda yang di gambar dasar = titik
## jalur, jumlah px titik jalur di wilayah pindai (bukti cek peka)].
## Beda = selisih kanal > 2,5/255.
func _diff_hits(a: Image, b: Image, base: Image, label_boxes: Array, regions: Array[Rect2i]) -> Array[int]:
	var on_label := 0
	var on_path := 0
	var path_seen := 0
	var tol := 2.5 / 255.0
	# Wilayah zona tidak bertumpuk (zona berjauhan), jadi tiap piksel sekali.
	var img_rect := Rect2i(Vector2i.ZERO, a.get_size())
	for reg_raw in regions:
		var reg := reg_raw.intersection(img_rect)
		for y in range(reg.position.y, reg.end.y):
			for x in range(reg.position.x, reg.end.x):
				var cp := base.get_pixel(x, y)
				var is_path := absf(cp.r - PATH_COLOR.r) + absf(cp.g - PATH_COLOR.g) + absf(cp.b - PATH_COLOR.b) < 0.08
				if is_path:
					path_seen += 1
				var ca := a.get_pixel(x, y)
				var cb := b.get_pixel(x, y)
				if absf(ca.r - cb.r) <= tol and absf(ca.g - cb.g) <= tol and absf(ca.b - cb.b) <= tol:
					continue
				var pt := Vector2(x + 0.5, y + 0.5)
				for box in label_boxes:
					if (box[1] as Rect2).has_point((box[0] as Transform2D) * pt):
						on_label += 1
						break
				if is_path:
					on_path += 1
	return [on_label, on_path, path_seen]


## Bagian judul yang benar-benar tergambar (TextureRect keep aspect centered).
func _title_rect(t: TextureRect) -> Rect2:
	var r := t.get_global_rect()
	var tex := t.texture.get_size()
	var k := minf(r.size.x / tex.x, r.size.y / tex.y)
	var s := tex * k
	return Rect2(r.position + (r.size - s) / 2.0, s)


## Papan ikon yang tergambar (GearIcon gerigi/rumah: persegi 0,9 x sisi
## terpendek, atau gambar ikonnya), dibesarkan 1,08x seperti saat hover.
func _gear_rect(b: Control) -> Rect2:
	var r := b.get_global_rect()
	var side := minf(r.size.x, r.size.y) * 0.9
	var board := Rect2(r.get_center() - Vector2(side, side) / 2.0, Vector2(side, side))
	return board.grow(side * 0.04)


func _fail(case_name: String, msg: String) -> void:
	_problems += 1
	print("[screenshot_map] MASALAH %s: %s" % [case_name, msg])


## Atur GameState di memori saja.
func _apply_case(c: Dictionary) -> void:
	GameState.purchase_counts = {
		"meranti": int(c.get("seeds", 0)),
		"kompos": int(c.get("kompos", 0)),
		"super": int(c.get("super", 0)),
	}
	GameState.recompute_growth_totals()
	GameState.biome_progress = {}
	for biome_id in ["hujan", "sabana", "mangrove"]:
		var done: bool = biome_id in c["completed"]
		var p := GameState.get_progress(biome_id)
		p["saved"] = done
		p["quiz_done"] = done
	GameState.pending_map_toast = ""
