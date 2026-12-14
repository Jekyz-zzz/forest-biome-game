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
