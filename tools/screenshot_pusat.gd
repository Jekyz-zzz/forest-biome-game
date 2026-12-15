extends Node
## Cek elemen yang harus tepat di tengah area desain 640x360:
## tulisan transisi (GameState._tip_label, pusat piksel teks), toast peta
## (pusat x), popup konfirmasi (UI.center_control), banner nama biome explore.
## Jalankan (tanpa --headless):
##   <godot> --path . res://tools/screenshot_pusat.tscn -- --tag=<nama>
## Cetak "pusat: masalah: N" (target 0). Screenshot: screenshots/debug/pusat_<tag>_*.png.
## Toleransi vertikal teks 2 px: huruf berekor (g, p, y) ikut masuk kotak piksel
## sehingga pusat piksel turun ±1,6 px walau label tepat di tengah.
const D := "res://screenshots/debug/"
var tag := "x"
var root: Window
func _ready():
	root = get_tree().root
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="): tag = a.substr(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(D))
	_run.call_deferred()

func quit():
	get_tree().quit()


func _bbox(img: Image, pred: Callable) -> Rect2:
	var minx := img.get_width(); var miny := img.get_height(); var maxx := -1; var maxy := -1
	for y in img.get_height():
		for x in img.get_width():
			if pred.call(img.get_pixel(x, y)):
				minx = mini(minx, x); maxx = maxi(maxx, x); miny = mini(miny, y); maxy = maxi(maxy, y)
	return Rect2(minx, miny, maxx - minx + 1, maxy - miny + 1)

func _shot() -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img

func _run():
	var gs = GameState
	var problems := 0
	# 1) tulisan transisi: layar hitam penuh + label
	gs._fade_rect.modulate.a = 1.0
	gs._tip_label.modulate.a = 1.0
	for tip in gs.LOADING_TIPS:
		gs._tip_label.text = tip
		for i in 3: await get_tree().process_frame
		var img: Image = await _shot()
		var k := float(img.get_width()) / 640.0
		var bb := _bbox(img, func(c): return c.r + c.g + c.b > 0.3)
		var c := (bb.position + bb.size / 2.0) / k
		var off := c - Vector2(320, 180)
		var ok := absf(off.x) <= 1.0 and absf(off.y) <= 2.0
		if not ok: problems += 1
		print("transisi '%s': pusat teks (%.1f, %.1f), selisih (%.1f, %.1f) %s" % [tip, c.x, c.y, off.x, off.y, "OK" if ok else "MELESET"])
		img.save_png(D + "pusat_%s_%s.png" % [tag, tip.replace(" ", "_").replace(".", "")])
	gs._fade_rect.modulate.a = 0.0
	gs._tip_label.modulate.a = 0.0
	# 2) toast peta
	var map = load("res://scenes/map.tscn").instantiate()
	root.add_child(map)
	for i in 10: await get_tree().process_frame
	map._show_toast("Hutan Hujan Tropis kini mulai pulih!")
	for i in 60: await get_tree().process_frame  # tunggu tween turun selesai (0,5 dtk)
	var toasts := []
	for ch in map.get_children():
		if ch is PanelContainer: toasts.append(ch)
	var t: Control = toasts.back()
	var r := t.get_global_rect()
	var cx := r.position.x + r.size.x / 2.0
	var okt := absf(cx - 320.0) <= 1.0
	if not okt: problems += 1
	print("toast peta: x %.1f..%.1f (lebar %.1f), pusat x %.1f, selisih %.1f %s" % [r.position.x, r.end.x, r.size.x, cx, cx - 320.0, "OK" if okt else "MELESET"])
	(await _shot()).save_png(D + "pusat_%s_toast_peta.png" % tag)
	# 3) popup konfirmasi (UI.center_control, dipakai semua popup)
	var popup: Control = ConfirmPopup.open(map._overlay, "Kembali ke menu utama? Progresmu sudah tersimpan.", func(): pass)
	for i in 10: await get_tree().process_frame
	var best: Control = null
	for n in popup.find_children("*", "PanelContainer", true, false) + ([popup] if popup is PanelContainer else []):
		if best == null or (n as Control).size.x > best.size.x: best = n
	if best == null:
		for n in map._overlay.find_children("*", "PanelContainer", true, false):
			if best == null or (n as Control).size.x > best.size.x: best = n
	var pr := best.get_global_rect()
	var pc := pr.position + pr.size / 2.0
	var okp := absf(pc.x - 320.0) <= 1.0 and absf(pc.y - 180.0) <= 1.0
	if not okp: problems += 1
	print("popup konfirmasi: pusat (%.1f, %.1f) %s" % [pc.x, pc.y, "OK" if okp else "MELESET"])
	(await _shot()).save_png(D + "pusat_%s_popup.png" % tag)
	map.queue_free()
	# 4) banner nama biome explore (pusat x)
	for biome in ["hujan", "sabana"]:
		gs.current_biome = biome
		var ex = load("res://scenes/explore.tscn").instantiate()
		root.add_child(ex)
		for i in 30: await get_tree().process_frame
		var br: Rect2 = ex._name_banner.get_global_rect()
		var bc := br.position.x + br.size.x / 2.0
		var okb := absf(bc - 320.0) <= 1.0
		if not okb: problems += 1
		print("banner %s: pusat x %.1f %s" % [biome, bc, "OK" if okb else "MELESET"])
		ex.queue_free()
		for i in 3: await get_tree().process_frame
	print("pusat: masalah: %d" % problems)
	quit()
