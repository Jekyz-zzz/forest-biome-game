extends Node
## Script debug: screenshot semua layar yang punya tombol, plus lembar
## contoh state tombol (normal / hover / pressed / disabled).
##
## Jalankan dari folder proyek (JANGAN pakai --headless, butuh render):
##   <godot.exe> --path . res://tools/screenshot_ui.tscn -- --tag=after
##
## Tidak mengubah save: layar skor kuis tidak dibuka, dan bagian yang memang
## menulis save (mis. tes beli di toko) mencadangkan save lalu mengembalikannya.
## Hasil: screenshots/debug/ui_<tag>_<nama>.png, lalu game keluar sendiri.

const OUT_DIR := "res://screenshots/debug"
const WAIT_FRAMES := 12

var _tag := "shot"
## --only=explore,quiz : hanya jalankan bagian yang namanya disebut.
var _only: PackedStringArray = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	GameState.apply_game_window()
	await _settle()

	if _want("states"): await _shot_states()
	if _want("menu"):
		await _shot_main_menu()
		GameState.apply_game_window()
		await _shot_menu_to_intro()
	if _want("intro"):
		await _shot_simple("res://scenes/intro.tscn", "intro", 1.5)
		await _shot_intro_slides()
	if _want("intro") or _only.has("tunas"): await _shot_sprout()
	if _want("map"): await _shot_map()
	if _want("quiz"): await _shot_quiz()
	if _want("shop"): await _shot_shop()
	if _want("shop_spam"): await _check_shop_spam()
	if _want("results"): await _shot_results()
	if _want("explore"):
		await _shot_explore()
		await _shot_explore_objects("hujan")
		await _shot_explore_objects("sabana")
		await _shot_explore_objects("mangrove")
	if _want("bubble"): await _shot_bubbles()
	if _want("voice"): await _check_voice_walk()
	# Hanya bila disebut: memanggil "Keluar ke Peta" lalu langsung keluar dari game.
	if _only.has("bubble_keluar"): await _check_bubble_leave()
	if _want("runner"): await _shot_runner()
	if _want("fire"): await _shot_minigame("res://scenes/minigame_fire.tscn", "sabana", "fire")
	if _want("trash"): await _shot_minigame("res://scenes/minigame_trash.tscn", "mangrove", "trash")

	# Ringkasan cek menu utama 16:9, tombol peta, ikon Ulangi, menu Jeda,
	# tombol Mulai, papan hasil, dan tunas intro (lihat _ui_fail).
	for p in _ui_problems:
		print("[screenshot_ui] MASALAH: ", p)
	print("[screenshot_ui] rapikan ui: masalah layout: %d" % _ui_problems.size())

	# Tunggu sfx terakhir (mis. ui_modal popup konfirmasi) selesai berbunyi,
	# supaya tidak muncul peringatan "resources still in use" saat keluar.
	await get_tree().create_timer(1.0).timeout
	print("[screenshot_ui] selesai")
	get_tree().quit()


# ----------------------------------------------------------- lembar state --

func _want(part: String) -> bool:
	return _only.is_empty() or _only.has(part)


func _shot_states() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color("17301c")
	UI.full_rect(bg)
	root.add_child(bg)

	var box := UI.panel_box(Vector2(600, 0))
	box.position = Vector2(20, 14)
	root.add_child(box)
	var v := UI.vbox(10)
	box.add_child(v)
	v.add_child(UI.title("Contoh Tombol", 22))

	var row := UI.hbox(12)
	v.add_child(row)
	var normal := UI.button("Normal", 16, Vector2(130, 40))
	var hover := UI.button("Hover", 16, Vector2(130, 40))
	var pressed := UI.button("Pressed", 16, Vector2(130, 40))
	var disabled := UI.button("Disabled", 16, Vector2(130, 40))
	pressed.toggle_mode = true
	pressed.button_pressed = true
	disabled.disabled = true
	for b in [normal, hover, pressed, disabled]:
		row.add_child(b)

	var row2 := UI.hbox(12)
	v.add_child(row2)
	for t in ["Mulai", "Lanjut", "Kembali", "Beli", "Pasang", "Jeda"]:
		row2.add_child(UI.button(t, 14, Vector2(80, 32)))

	var long := UI.button("A. Kalimat pilihan jawaban yang panjang dan harus mudah dibaca", 13, Vector2(280, 34))
	long.theme_type_variation = &"ButtonLong"
	long.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	long.alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(long)

	var cb := CheckBox.new()
	cb.text = "Musik (CheckBox)"
	cb.button_pressed = true
	cb.add_theme_color_override("font_color", UI.CREAM)
	v.add_child(cb)

	v.add_child(UI.label("Label biasa: teks panjang tetap memakai font bawaan.", 13))

	await _settle()
	_hover(hover)
	await get_tree().create_timer(0.4).timeout
	await _shot("states")
	root.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- layar --

func _shot_main_menu() -> void:
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await _settle()
	await _shot("main_menu")
	_check_main_menu(menu)
	# Hover pada papan SETTING (membesar dari tengah teks).
	_hover(menu.get_node("Planks/SettingButton"))
	await get_tree().create_timer(0.5).timeout
	await _shot("main_menu_hover_setting")
	_hover(menu.get_node("CreditsButton"))
	await get_tree().create_timer(0.4).timeout
	# Tandai area klik tiap papan (hanya untuk pengecekan visual).
	var marks: Array[Node] = []
	for n in ["PlayButton", "SettingButton", "ExitButton"]:
		var b := menu.get_node("Planks/" + n) as Button
		var r := ColorRect.new()
		r.color = Color(1, 0, 0, 0.25)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.size = b.size
		b.add_child(r)
		marks.append(r)
	await _settle()
	await _shot("main_menu_hitareas")
	for r in marks:
		r.queue_free()
	await get_tree().process_frame

	# Popup Pengaturan diuji lengkap di tools/screenshot_settings.tscn.
	var popup: SettingsPopup = menu._open_settings()
	await _settle()
	await _shot("settings")
	popup.close()
	await _settle()
	menu._open_credits()
	await _settle()
	await _shot("main_menu_credits")
	menu.queue_free()
	await get_tree().process_frame

func _shot_simple(path: String, shot_name: String, wait := 0.0) -> void:
	var scene := (load(path) as PackedScene).instantiate()
	add_child(scene)
	await _settle()
	if wait > 0.0:
		await get_tree().create_timer(wait).timeout
	await _shot(shot_name)
	scene.queue_free()
	await get_tree().process_frame


func _shot_map() -> void:
	# Hanya di memori: cegah popup ending menutupi peta (tidak disimpan).
	GameState.ending_shown = true
	var map := (load("res://scenes/map.tscn") as PackedScene).instantiate()
	add_child(map)
	await _settle()
	await _shot("map")
	await _check_map_main_menu(map)
	_hover(map.get_node("TopBar/SettingButton"))
	await get_tree().create_timer(0.4).timeout
	await _shot("map_setting_hover")
	_hover(map.get_node("TitleArt"))  # lepas hover
	var popup: SettingsPopup = map._open_settings()
	await _settle()
	await _shot("map_settings")
	popup.close()
	await _settle()
	map._on_zone_pressed("hujan")
	await _settle()
	await _shot("map_popup")
	map.queue_free()
	await get_tree().process_frame


func _shot_quiz() -> void:
	GameState.current_biome = "sabana"
	var q := (load("res://scenes/quiz.tscn") as PackedScene).instantiate()
	add_child(q)
	await _settle()
	await _shot("quiz_intro")
	q._start_quiz()  # soal diundi saat kuis dimulai (draw_questions)
	await _settle()
	_hover(q._option_buttons[0])
	await get_tree().create_timer(0.4).timeout
	await _shot("quiz_question")
	var ans := int(q._questions[0]["answer"])
	var wrong := (ans + 1) % 4
	q._on_answer(wrong, q._option_buttons[wrong])
	await get_tree().create_timer(0.5).timeout
	await _settle()
	await _shot("quiz_answered")
	# Layar skor per jumlah benar (dari 5): 0-1 = 0 bintang (DEFEAT),
	# 2 = 1, 3 = 2, 4-5 = 3 bintang (VICTORY).
	q._scored = true  # cegah mark_quiz_done()/save
	for correct in [0, 1, 2, 3, 4, 5]:
		q._correct = correct
		q._show_score()
		await get_tree().create_timer(1.2).timeout
		_check_result_buttons(q, "quiz_score_%dbenar" % correct)
		await _shot("quiz_score_%dbenar" % correct)
	q.queue_free()
	await get_tree().process_frame


## Posisi barang di mockup docs/mockups/shop_full.png, dalam koordinat layar
## 640x360 (latar mode cover). Kompos sengaja dinaikkan ±10 px supaya tidak
## terpotong tepi bawah layar.
const SHOP_MOCKUP_RECTS := {
	"meranti": Rect2(262.2, 201.3, 114.7, 48.4),
	"super": Rect2(377.8, 192.4, 72.0, 57.8),
	"kompos": Rect2(198.2, 276.0, 124.0, 91.1),
}
const SHOP_MOCKUP_TOLERANCE := 3.0
const SHOP_KOMPOS_LIFT := 12.0
const SHOP_EMPTY_POINT := Vector2(600, 345)
var _shop_issues := 0


## --only=shop : kios toko. Screenshot: awal, sorot tiap barang, popup tiap
## barang, koin kurang, barang habis (+ popup), beli berhasil (lompat + kartu),
## panel kartu, versi sentuh, dan mockup ditumpuk 50%. Dicek: semua di dalam
## layar, teks tidak terpotong, HUD/pita/panel/popup/label tidak menutupi
## barang, posisi barang vs mockup, area klik mengikuti gambar, barang kembali
## ke posisi istirahat. Save dicadangkan lalu dikembalikan (tes beli menulis save).
func _shot_shop() -> void:
	_shop_issues = 0
	var backup: Variant = _backup_save()
	var touch_before := SpeechBubble.touch_mode
	SpeechBubble.touch_mode = false

	# Keadaan tetap supaya hasil bisa dibandingkan: 150 koin, belum beli apa pun.
	_shop_reset_state(150)
	var shop: Node = await _shop_open()
	await _shot("shop_awal")
	_shop_check(shop, "awal")
	_shop_check_mockup(shop)
	await _shop_check_mask(shop)

	# Sorot tiap barang (mouse).
	for item: ShopItem in shop._shop_items:
		_mouse_move(_shop_opaque_point(item))
		await get_tree().create_timer(0.3).timeout
		await _shot("shop_sorot_%s" % item.item_id)
		var where := "sorot %s" % item.item_id
		if not shop._tip.visible or shop._tip_item != item:
			_shop_report(where, "label nama+harga tidak muncul")
		if absf(item.scale.x - ShopItem.HOVER_SCALE) > 0.01:
			_shop_report(where, "skala %.3f, harusnya %.2f" % [item.scale.x, ShopItem.HOVER_SCALE])
		_shop_check(shop, where)
	_mouse_move(SHOP_EMPTY_POINT)
	await get_tree().create_timer(0.3).timeout
	if shop._tip.visible:
		_shop_report("sorot", "label tidak hilang setelah mouse keluar")
	for item: ShopItem in shop._shop_items:
		if item.scale != Vector2.ONE:
			_shop_report("sorot", "%s masih membesar setelah mouse keluar" % item.item_id)

	# Popup tiap barang (klik).
	for item: ShopItem in shop._shop_items:
		await _click_at(_shop_opaque_point(item))
		await get_tree().create_timer(0.3).timeout
		await _shot("shop_popup_%s" % item.item_id)
		if shop._popup_item != item or not shop._popup.visible:
			_shop_report("popup %s" % item.item_id, "popup tidak terbuka")
		_shop_check(shop, "popup %s" % item.item_id)
	await _click_at(SHOP_EMPTY_POINT)
	if shop._popup.visible:
		_shop_report("popup", "klik area kosong tidak menutup popup")

	# Koin kurang: barang goyang + pesan, lalu kembali tepat ke posisinya.
	var bibit := _shop_item(shop, "meranti")
	var bibit_rest := bibit.position
	GameState.coins = 0
	shop._on_coins_changed(0)
	shop._open_item_popup(bibit)
	await _settle()
	shop._popup_buy.pressed.emit()
	await get_tree().create_timer(0.15).timeout  # pesan sudah tampil, barang masih goyang
	await _shot("shop_koin_kurang")
	if bibit.position == bibit_rest:
		_shop_report("koin kurang", "barang tidak bergoyang")
	_shop_check(shop, "koin kurang")
	await get_tree().create_timer(0.6).timeout
	if not bibit.is_at_rest() or bibit.position != bibit_rest:
		_shop_report("koin kurang", "barang tidak kembali ke posisi istirahat (%s vs %s)" % [bibit.position, bibit_rest])
	shop._close_item_popup()

	# Barang habis: Super Pupuk penuh. Tetap bisa diklik, tombol Beli nonaktif.
	GameState.purchase_counts["super"] = GameState.purchase_max("super")
	GameState.recompute_growth_totals()
	shop._refresh_items()
	_mouse_move(SHOP_EMPTY_POINT)
	await get_tree().create_timer(0.3).timeout
	await _shot("shop_habis")
	var sup := _shop_item(shop, "super")
	if not sup.sold_out or sup.badge_rect() == Rect2():
		_shop_report("habis", "Super Pupuk tidak redup / tanpa label Habis")
	_shop_check(shop, "habis")
	await _click_at(_shop_opaque_point(sup))
	await get_tree().create_timer(0.3).timeout
	await _shot("shop_popup_habis")
	if shop._popup_item != sup:
		_shop_report("popup habis", "barang habis tidak bisa diklik")
	if not shop._popup_buy.disabled or shop._popup_buy.text != "Habis" or not shop._popup_reason.visible:
		_shop_report("popup habis", "tombol Beli masih aktif atau alasan tidak tampil")
	_shop_check(shop, "popup habis")
	shop._close_item_popup()

	# Beli berhasil (bibit): lompat, lalu kartu acak muncul.
	GameState.coins = 9999
	shop._on_coins_changed(9999)
	var count_before := GameState.purchase_count("meranti")
	var cards_before := _shop_card_total()
	shop._open_item_popup(bibit)
	await _settle()
	shop._popup_buy.pressed.emit()
	await get_tree().create_timer(0.1).timeout
	var hop_y := bibit.position.y
	await _shot("shop_beli_lompat")
	await get_tree().create_timer(0.6).timeout
	await _shot("shop_beli_kartu")
	if hop_y >= bibit_rest.y:
		_shop_report("beli", "barang tidak melompat (y %.1f, istirahat %.1f)" % [hop_y, bibit_rest.y])
	if not bibit.is_at_rest():
		_shop_report("beli", "barang tidak kembali ke posisi istirahat")
	if GameState.purchase_count("meranti") != count_before + 1:
		_shop_report("beli", "jumlah bibit %d, harusnya %d" % [GameState.purchase_count("meranti"), count_before + 1])
	if _shop_card_total() != cards_before + 1:
		_shop_report("beli", "kartu tidak bertambah satu")
	if GameState.coins != 9999 - 40:
		_shop_report("beli", "koin %d, harusnya %d" % [GameState.coins, 9999 - 40])
	if not shop._reveal_open:
		_shop_report("beli", "kartu acak tidak muncul")
	if (shop._toast as Control).modulate.a > 0.01:
		_shop_report("beli", "pesan lama masih tampil setelah beli berhasil")
	var simpan := _find_button(shop, "Simpan")
	if simpan != null:
		simpan.pressed.emit()
	await get_tree().create_timer(0.2).timeout
	if shop._reveal_open:
		_shop_report("beli", "kartu tidak tertutup setelah Simpan")
	if not shop._popup.visible or shop._popup_count.text != "Dibeli %d dari %d" % [count_before + 1, GameState.purchase_max("meranti")]:
		_shop_report("beli", "popup tidak diperbarui: '%s'" % shop._popup_count.text)
	_shop_check(shop, "setelah beli")
	shop._close_item_popup()

	# Panel kartu: keenam kartu, satu terpasang.
	for card_id in GameState.CARDS:
		GameState.owned_cards[card_id] = 2
	GameState.equipped_card = "coin2x"
	shop._refresh_cards()
	shop._cards_button.pressed.emit()
	await get_tree().create_timer(0.4).timeout
	await _shot("shop_kartu")
	if not shop._card_panel.visible:
		_shop_report("panel kartu", "panel tidak terbuka")
	_shop_check(shop, "panel kartu")
	# Klik barang saat panel terbuka: panel tertutup, popup terbuka.
	await _click_at(_shop_opaque_point(bibit))
	await _settle()
	if shop._card_panel.visible or not shop._popup.visible:
		_shop_report("panel kartu", "popup dan panel terbuka bersamaan / popup tidak muncul")
	shop._close_item_popup()
	shop._cards_button.pressed.emit()
	await _settle()
	shop._cards_button.pressed.emit()
	await _settle()
	if shop._card_panel.visible:
		_shop_report("panel kartu", "tombol Kartu tidak menutup panel")
	shop.queue_free()
	await get_tree().process_frame

	# Versi sentuh: ketuk barang -> popup langsung, tanpa label sorot.
	_shop_reset_state(150)
	shop = await _shop_open()
	var bibit_t := _shop_item(shop, "meranti")
	await _tap_at(_shop_opaque_point(bibit_t))
	await get_tree().create_timer(0.3).timeout
	await _shot("shop_sentuh")
	if not SpeechBubble.touch_mode:
		_shop_report("sentuh", "mode sentuh tidak terdeteksi")
	if shop._hint_label.text != shop.HINT_TOUCH:
		_shop_report("sentuh", "petunjuk masih '%s'" % shop._hint_label.text)
	if shop._popup_item != bibit_t:
		_shop_report("sentuh", "ketukan tidak membuka popup")
	if shop._tip.visible:
		_shop_report("sentuh", "label sorot muncul di mode sentuh")
	_shop_check(shop, "sentuh")
	shop.queue_free()
	await get_tree().process_frame

	# Mockup ditumpuk 50% di atas kios, untuk perbandingan visual.
	SpeechBubble.touch_mode = false
	shop = await _shop_open()
	_shop_overlay_mockup(shop)
	await _settle()
	await _shot("shop_banding_mockup")
	shop.queue_free()
	await get_tree().process_frame

	print("[screenshot_ui] toko: masalah layout: %d" % _shop_issues)
	SpeechBubble.touch_mode = touch_before
	_restore_save(backup)


## --only=shop_spam : tombol Beli di popup ditekan beruntun saat koin 0.
## Barang dan kapsul koin harus kembali tepat ke posisi semula, barang tidak
## pernah bergeser lebih dari jarak goyang, pesan tidak menumpuk/berkedip.
## Koin hanya diubah di memori; save tetap dicadangkan dan dikembalikan.
func _check_shop_spam() -> void:
	var backup: Variant = _backup_save()
	var saved_coins := GameState.coins
	GameState.coins = 0
	var shop: Node = await _shop_open()
	await get_tree().create_timer(0.5).timeout
	var problems: PackedStringArray = []
	var item := _shop_item(shop, "meranti")
	shop._open_item_popup(item)
	await _settle()
	var rest := item.position
	var coin_rest: Vector2 = shop._coin_box.position
	print("[screenshot_ui] toko spam: barang %s, kapsul koin %s" % [rest, coin_rest])
	await _shot("shop_spam_awal")

	# A) 20 klik di frame yang sama (tanpa await).
	for i in 20:
		shop._popup_buy.pressed.emit()
	await get_tree().create_timer(1.0).timeout
	_shop_check_rest(shop, item, rest, coin_rest, "A", problems)

	# B) 20 klik di frame berturut-turut (satu klik per frame).
	var alphas := PackedStringArray()
	var prev_alpha := -1.0
	var drops := 0
	var max_drift := 0.0
	for i in 20:
		shop._popup_buy.pressed.emit()
		await get_tree().process_frame
		max_drift = maxf(max_drift, item.position.distance_to(rest))
		var a := _visible_alpha(shop._toast_label, shop)
		alphas.append("%.2f" % a)
		if prev_alpha >= 0.0 and a < prev_alpha - 0.05:
			drops += 1  # pesan meredup lagi padahal masih di-spam = berkedip
		prev_alpha = a
		if i == 10:
			await _shot("shop_spam_tengah")
	print("[screenshot_ui] B) pesan: alpha per frame %s" % ", ".join(alphas))
	print("[screenshot_ui] B) geseran barang terbesar %.2f px (batas %.1f)" % [max_drift, ShopItem.SHAKE_PX])
	if max_drift > ShopItem.SHAKE_PX + 0.01:
		problems.append("barang bergeser %.2f px (> %.1f)" % [max_drift, ShopItem.SHAKE_PX])
	if drops > 0:
		problems.append("pesan berkedip (meredup %d kali saat di-spam)" % drops)
	var toasts := 0
	for c in shop.find_children("*", "Label", true, false):
		if (c as Label).text == shop.NO_COINS_MSG:
			toasts += 1
	if toasts != 1:
		problems.append("pesan ada %d" % toasts)
	await get_tree().create_timer(1.0).timeout
	_shop_check_rest(shop, item, rest, coin_rest, "B", problems)
	await _shot("shop_spam_akhir")

	# C) Angka koin berubah (kapsul melebar ke kiri), lalu spam lagi: kapsul
	# harus kembali ke posisi istirahat yang baru, bukan yang lama.
	shop._on_coins_changed(12345)
	await _settle()
	var coin_rest_c: Vector2 = shop._coin_box.position
	for i in 20:
		shop._popup_buy.pressed.emit()
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_shop_check_rest(shop, item, rest, coin_rest_c, "C (Koin: 12345)", problems)
	shop._on_coins_changed(0)

	print("[screenshot_ui] toko spam: %s" % ("OK" if problems.is_empty() else "MASALAH: " + ", ".join(problems)))
	shop.queue_free()
	await get_tree().process_frame
	GameState.coins = saved_coins
	_restore_save(backup)


func _shop_check_rest(shop: Node, item: ShopItem, rest: Vector2, coin_rest: Vector2, tag: String, problems: PackedStringArray) -> void:
	var coin_pos: Vector2 = shop._coin_box.position
	var ok := item.is_at_rest() and item.position == rest and coin_pos == coin_rest
	print("[screenshot_ui] %s) barang %s (awal %s), kapsul koin %s (awal %s): %s" % [
		tag, item.position, rest, coin_pos, coin_rest, "SAMA" if ok else "BERGESER"])
	if not ok:
		problems.append("%s: barang/kapsul koin bergeser" % tag)


func _shop_reset_state(coins: int) -> void:
	GameState.coins = coins
	for item_id in GameState.PURCHASE_LIMITS:
		GameState.purchase_counts[item_id] = 0
	GameState.recompute_growth_totals()
	GameState.owned_cards = {}
	GameState.equipped_card = ""


func _shop_open() -> Node:
	var shop := (load("res://scenes/shop.tscn") as PackedScene).instantiate()
	add_child(shop)
	await _settle()
	return shop


func _shop_item(shop: Node, item_id: String) -> ShopItem:
	for item: ShopItem in shop._shop_items:
		if item.item_id == item_id:
			return item
	return null


func _shop_card_total() -> int:
	var total := 0
	for card_id in GameState.owned_cards:
		total += int(GameState.owned_cards[card_id])
	return total


## Titik layar yang mengenai bagian gambar barang (bukan piksel transparan),
## dicari melingkar dari tengah.
func _shop_opaque_point(item: ShopItem) -> Vector2:
	var c := item.rest_rect().get_center()
	var inv := item.get_global_transform().affine_inverse()
	for radius in range(0, 40, 2):
		for d in [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
				Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
			var gp: Vector2 = c + d * radius
			if item._has_point(inv * gp):
				return gp
	return c


func _shop_report(where: String, msg: String) -> void:
	_shop_issues += 1
	push_warning("[screenshot_ui] toko %s: %s" % [where, msg])
	print("[MASALAH] toko %s: %s" % [where, msg])


## Kotak yang tampil di atas latar: tidak boleh keluar layar, tidak boleh
## menutupi barang, dan tidak boleh saling tumpuk.
func _shop_overlays(shop: Node) -> Dictionary:
	var out := {
		"tombol Kembali": (shop._back as Control).get_global_rect(),
		"judul": (shop._title as Control).get_global_rect(),
		"kapsul koin": (shop._coin_box as Control).get_global_rect(),
		"tombol Kartu": (shop._cards_button as Control).get_global_rect(),
		"pita petunjuk": (shop._hint_panel as Control).get_global_rect(),
	}
	if shop._tip.visible:
		out["label sorot"] = (shop._tip as Control).get_global_rect()
	if shop._popup.visible:
		out["popup"] = (shop._popup as Control).get_global_rect()
	if shop._card_panel.visible:
		out["panel kartu"] = (shop._card_panel as Control).get_global_rect()
	if (shop._toast as Control).modulate.a > 0.01:
		out["pesan"] = (shop._toast as Control).get_global_rect()
	return out


func _shop_check(shop: Node, where: String) -> void:
	var screen := Rect2(0, 0, 640, 360).grow(0.5)
	var overlays := _shop_overlays(shop)
	var names: Array = overlays.keys()
	for i in names.size():
		var r: Rect2 = overlays[names[i]]
		if not screen.encloses(r):
			_shop_report(where, "%s keluar layar %s" % [names[i], r])
		for item: ShopItem in shop._shop_items:
			if r.intersects(item.rest_rect()):
				_shop_report(where, "%s menutupi %s %s" % [names[i], item.item_id, r])
		for j in range(i + 1, names.size()):
			if r.intersects(overlays[names[j]]):
				_shop_report(where, "%s menimpa %s" % [names[i], names[j]])
	for item: ShopItem in shop._shop_items:
		if not screen.encloses(item.rest_rect()):
			_shop_report(where, "barang %s keluar layar %s" % [item.item_id, item.rest_rect()])
		if item.sold_out and not item.rest_rect().grow(1.0).encloses(item.badge_rect()):
			_shop_report(where, "label Habis %s keluar dari barang" % item.item_id)
	# Kapsul koin tertambat 10 px dari tepi kanan (kecuali sedang bergoyang).
	var coin_rect: Rect2 = (shop._coin_box as Control).get_global_rect()
	var shaking: bool = shop._coin_shake_tween != null and shop._coin_shake_tween.is_valid()
	if not shaking and absf(coin_rect.end.x - 630.0) > 0.5:
		_shop_report(where, "kapsul koin tidak tertambat di kanan: tepi kanan %.1f (harus 630)" % coin_rect.end.x)
	# Popup tidak boleh naik ke pita pesan.
	if shop._popup.visible and (shop._popup as Control).position.y < shop.POPUP_MIN_TOP - 0.5:
		_shop_report(where, "popup naik ke pita pesan (atas %.1f < %.1f)" % [
			(shop._popup as Control).position.y, shop.POPUP_MIN_TOP])
	# Ekor popup harus menunjuk ke barangnya.
	if shop._popup.visible and shop._popup_item != null:
		var tip: Vector2 = shop.popup_tail_tip()
		var target: Rect2 = shop._popup_item.rest_rect()
		if tip.x < target.position.x or tip.x > target.end.x or absf(tip.y - target.position.y) > shop.POPUP_GAP:
			_shop_report(where, "ekor popup %s tidak menunjuk barang %s" % [tip, target])
	# Teks/tombol tidak boleh lebih kecil dari ukuran minimumnya (terpotong).
	# Isi daftar kartu digulir (ScrollContainer), jadi boleh lewat bawah layar.
	for c in _shop_controls(shop):
		if not c.is_visible_in_tree() or c is ShopItem or c is TextureRect:
			continue
		var min_size := c.get_combined_minimum_size()
		if c.size.x + 0.5 < min_size.x or c.size.y + 0.5 < min_size.y:
			_shop_report(where, "%s terpotong: size %s < min %s" % [_shop_desc(c), c.size, min_size])
		if not _shop_in_scroll(c) and (c is Label or c is Button) and not screen.encloses(c.get_global_rect()):
			_shop_report(where, "%s keluar layar %s" % [_shop_desc(c), c.get_global_rect()])


func _shop_controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	for child in root.get_children():
		if child is Control:
			out.append(child)
		out.append_array(_shop_controls(child))
	return out


func _shop_in_scroll(c: Node) -> bool:
	var n := c.get_parent()
	while n != null:
		if n is ScrollContainer:
			return true
		n = n.get_parent()
	return false


func _shop_desc(c: Control) -> String:
	var t := ""
	if c is Label:
		t = (c as Label).text
	elif c is Button:
		t = (c as Button).text
	return "%s '%s'" % [c.get_class(), t.left(40)]


## Posisi barang dibandingkan dengan mockup (toleransi 3 px tiap sisi; kompos
## boleh lebih tinggi sampai SHOP_KOMPOS_LIFT).
func _shop_check_mockup(shop: Node) -> void:
	for item: ShopItem in shop._shop_items:
		var want: Rect2 = SHOP_MOCKUP_RECTS.get(item.item_id, Rect2())
		var got := item.rest_rect()
		var dl := got.position.x - want.position.x
		var dr := got.end.x - want.end.x
		var dt := got.position.y - want.position.y
		var db := got.end.y - want.end.y
		print("[screenshot_ui] toko mockup %-8s kiri %+.1f kanan %+.1f atas %+.1f bawah %+.1f px" % [
			item.item_id, dl, dr, dt, db])
		var t := SHOP_MOCKUP_TOLERANCE
		var lift := SHOP_KOMPOS_LIFT if item.item_id == "kompos" else t
		if absf(dl) > t or absf(dr) > t or dt < -lift or dt > t or db < -lift or db > t:
			_shop_report("mockup", "%s bergeser dari mockup %s vs %s" % [item.item_id, got, want])


## Area klik mengikuti gambar: bagian buram bisa diklik, piksel transparan di
## dalam kotak gambar tidak (klik di sana tidak membuka popup).
func _shop_check_mask(shop: Node) -> void:
	for item: ShopItem in shop._shop_items:
		if item._mask == null:
			_shop_report("area klik", "%s: mask alpha tidak terbaca (seluruh kotak bisa diklik)" % item.item_id)
			continue
		var r: Rect2 = item._image_rect()
		var hole := Vector2(-1, -1)
		for p in [r.position + Vector2(2, 2), Vector2(r.end.x - 2, r.position.y + 2),
				Vector2(r.position.x + 2, r.end.y - 2), Vector2(r.end.x - 2, r.end.y - 2)]:
			if not item._has_point(p):
				hole = p
				break
		if hole.x < 0.0:
			print("[screenshot_ui] toko area klik %s: keempat sudut buram, dilewati" % item.item_id)
			continue
		var gp := item.get_global_transform() * hole
		await _click_at(gp)
		await _settle()
		var opened: bool = shop._popup.visible and shop._popup_item == item
		print("[screenshot_ui] toko area klik %s: sudut transparan %s -> popup %s" % [
			item.item_id, gp, "TERBUKA" if opened else "tidak"])
		if opened:
			_shop_report("area klik", "%s: klik di piksel transparan membuka popup" % item.item_id)
		shop._close_item_popup()


func _shop_overlay_mockup(shop: Node) -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://docs/mockups/shop_full.png"))
	if img == null or img.is_empty():
		push_warning("[screenshot_ui] mockup toko tidak terbaca")
		return
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate.a = 0.5
	UI.full_rect(tr)
	shop.add_child(tr)


func _find_button(root: Node, text: String) -> Button:
	for c in root.find_children("*", "Button", true, false):
		if (c as Button).text == text:
			return c
	return null


## Alpha yang terlihat (modulate node ini dikali semua induknya sampai stop).
func _visible_alpha(node: CanvasItem, stop: Node) -> float:
	var a := 1.0
	var n: Node = node
	while n != null and n != stop:
		if n is CanvasItem:
			a *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a


func _mouse_move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev, true)


func _click_at(pos: Vector2) -> void:
	_mouse_move(pos)
	await get_tree().process_frame
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		get_viewport().push_input(ev, true)
		await get_tree().process_frame


## Ketukan layar sentuh sungguhan (lewat Input, jadi Godot juga membuat klik
## tiruan seperti di perangkat sentuh). Posisi diubah ke koordinat jendela.
func _tap_at(pos: Vector2) -> void:
	var window_pos := get_tree().root.get_final_transform() * pos
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = pressed
		ev.position = window_pos
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame


## Layar hasil mini-game (komponen ResultBoard): menang 1-3 bintang,
## menang dengan bonus kartu, dan gagal (banner kalah, tetap bisa ke kuis).
func _shot_results() -> void:
	for stars in [1, 2, 3]:
		GameState.last_run = {"stars": stars, "coins": 12, "biome": "hujan", "won": true}
		await _shot_result_scene("results_%d" % stars)
	GameState.last_run = {
		"stars": 2, "coins": 24, "biome": "sabana", "won": true,
		"bonus_note": "Bonus x2 dari kartu aktif!",
	}
	await _shot_result_scene("results_bonus")
	GameState.last_run = {"stars": 0, "coins": 0, "biome": "hujan", "won": false}
	await _shot_result_scene("results_kalah")


## Layar hasil mini-game + cek jarak tombol papan (_check_result_buttons).
func _shot_result_scene(shot_name: String) -> void:
	var scene := (load("res://scenes/results.tscn") as PackedScene).instantiate()
	add_child(scene)
	await _settle()
	await get_tree().create_timer(1.5).timeout
	_check_result_buttons(scene, shot_name)
	await _shot(shot_name)
	scene.queue_free()
	await get_tree().process_frame


func _shot_intro_slides() -> void:
	var intro := (load("res://scenes/intro.tscn") as PackedScene).instantiate()
	add_child(intro)
	await _settle()
	intro._finished = true  # hentikan alur otomatis
	await get_tree().create_timer(0.8).timeout
	for i in intro.SLIDES.size():
		var slide: Dictionary = intro.SLIDES[i]
		intro._text.text = slide["text"]
		intro._text.modulate.a = 1.0
		intro._bg.art_modulate = intro.bg_tint(slide)
		if i == intro.SLIDES.size() - 1:
			intro._sprout.scale = Vector2.ONE
		await _settle()
		await _shot("intro_slide%d" % (i + 1))
	intro.queue_free()
	await get_tree().process_frame


func _shot_explore_objects(biome_id: String) -> void:
	# Bioma terkunci (mis. Mangrove dengan MANGROVE_ALWAYS_LOCKED) dilewati:
	# explore.gd akan memanggil change_scene_to_file ke peta, yang mengganti
	# scene screenshot ini sehingga bagian berikutnya tidak pernah jalan.
	if not GameState.is_biome_unlocked(biome_id):
		print("[screenshot_ui] explore %s dilewati (bioma terkunci)" % biome_id)
		return
	GameState.current_biome = biome_id
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _settle()
	var i := 1
	for x in [620.0, 1450.0, 2280.0]:
		ex._player.global_position = Vector2(x - 170.0, 280.0)
		await get_tree().create_timer(1.0).timeout
		await _shot("explore_%s_obj%d" % [biome_id, i])
		ex._open_dialog(i - 1)
		await _settle()
		await _shot("explore_%s_obj%d_dialog" % [biome_id, i])
		ex._close_dialog()
		i += 1
	ex.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------- gelembung bicara --

## --only=bubble : gelembung bicara info objek (Hujan dan Sabana). Tiap objek:
## di tengah layar (sedang mengetik, tiap halaman selesai diketik), dekat tepi
## kiri, dan dekat tepi kanan. Diperiksa: gelembung + ekor di dalam layar, tidak
## menimpa baris HUD, teks <= 3 baris, ujung ekor menunjuk ke objek.
## Lalu uji sinkron voice (pindah halaman otomatis, lompat voice, tanpa voice).
var _bubble_issues := 0


func _shot_bubbles() -> void:
	_bubble_issues = 0
	var save_backup: Variant = _backup_save()
	var touch_before := SpeechBubble.touch_mode
	SpeechBubble.touch_mode = false
	GameState.bubble_tutorial_seen = true  # layout di bawah tanpa tutorial
	for biome_id in ["hujan", "sabana"]:
		await _shot_bubble_biome(biome_id)
	print("[screenshot_ui] gelembung: masalah layout: %d" % _bubble_issues)
	await _shot_bubble_hints()
	await _check_pause_resume()
	SpeechBubble.touch_mode = touch_before
	_restore_save(save_backup)


## Isi file save sebelum tes (null = belum ada). Tes tutorial menulis save.
func _backup_save() -> Variant:
	if not FileAccess.file_exists(GameState.SAVE_PATH):
		return null
	return FileAccess.get_file_as_bytes(GameState.SAVE_PATH)


func _restore_save(backup: Variant) -> void:
	if backup == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	else:
		var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	GameState.load_game()
	print("[screenshot_ui] save dikembalikan seperti sebelum tes")


## Petunjuk tombol: tutorial pertama, mengetik, lanjut, halaman terakhir;
## versi keyboard ([E]) dan sentuh ("Ketuk ...").
func _shot_bubble_hints() -> void:
	GameState.current_biome = "hujan"
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _settle()
	var b: SpeechBubble = ex._bubble
	ex._player.global_position = Vector2(ex._object_tips[0].x - 170.0, 280.0)
	await get_tree().create_timer(1.0).timeout
	var problems: PackedStringArray = []

	# Tutorial pertama (save lama / New Game: belum pernah dilihat).
	GameState.bubble_tutorial_seen = false
	for touch in [false, true]:
		SpeechBubble.touch_mode = touch
		ex._close_dialog()
		await _settle()
		ex._open_dialog(0)
		AudioManager.stop_voice()
		await get_tree().create_timer(0.6).timeout
		_check_bubble(ex, "tutorial%s" % ("_sentuh" if touch else ""))
		await _shot("bubble_tutorial%s" % ("_sentuh" if touch else ""))
	if not b.is_tutorial_showing():
		problems.append("tutorial tidak tampil")
	b.advance()  # tekan pertama
	await _settle()
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(GameState.SAVE_PATH))
	var saved_flag := typeof(saved) == TYPE_DICTIONARY and bool(saved.get("bubble_tutorial_seen", false))
	if b.is_tutorial_showing() or not GameState.bubble_tutorial_seen or not saved_flag:
		problems.append("tutorial tidak hilang/tersimpan")
	ex._close_dialog()
	await _settle()
	ex._open_dialog(0)
	AudioManager.stop_voice()
	await _settle()
	if b.is_tutorial_showing():
		problems.append("tutorial muncul lagi")
	print("[screenshot_ui] tutorial: hilang setelah tekan pertama, tersimpan di save %s, tidak muncul lagi %s" % [
		saved_flag, not b.is_tutorial_showing()])

	# Mengetik -> lanjut -> halaman terakhir, keyboard lalu sentuh.
	for touch in [false, true]:
		var suffix := "_sentuh" if touch else ""
		SpeechBubble.touch_mode = touch
		ex._close_dialog()
		await _settle()
		ex._open_dialog(0)
		AudioManager.stop_voice()
		await get_tree().create_timer(0.6).timeout
		_check_bubble(ex, "petunjuk_mengetik" + suffix)
		await _shot("bubble_petunjuk_mengetik" + suffix)
		b.advance()  # selesaikan ketikan
		await _settle()
		_check_bubble(ex, "petunjuk_lanjut" + suffix)
		await _shot("bubble_petunjuk_lanjut" + suffix)
		b.advance()  # halaman 2
		b.advance()  # selesaikan ketikan
		await _settle()
		_check_bubble(ex, "petunjuk_terakhir" + suffix)
		await _shot("bubble_petunjuk_terakhir" + suffix)
	_bubble_issues += problems.size()
	print("[screenshot_ui] petunjuk tombol: %s; masalah layout total: %d" % [
		"OK" if problems.is_empty() else "MASALAH: " + ", ".join(problems), _bubble_issues])
	SpeechBubble.touch_mode = false
	ex._close_dialog()
	ex.queue_free()
	await get_tree().process_frame


## Jeda di tengah ketikan dan voice: 2 detik tidak boleh bergerak, setelah
## Jeda ditutup harus lanjut dari titik yang sama.
func _check_pause_resume() -> void:
	GameState.current_biome = "hujan"
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _settle()
	var b: SpeechBubble = ex._bubble

	# 1) Voice petunjuk awal (diputar explore saat mulai).
	await get_tree().create_timer(1.0).timeout
	await _pause_case(ex, "petunjuk_awal", null)

	# 2) Gelembung objek + voice objek.
	AudioManager.stop_voice()
	ex._player.global_position = Vector2(ex._object_tips[0].x - 170.0, 280.0)
	await get_tree().create_timer(1.0).timeout
	ex._close_dialog()
	await _settle()
	ex._open_dialog(0)
	ex._replay_dialog_voice()
	await get_tree().create_timer(1.0).timeout
	await _pause_case(ex, "objek", b)
	ex._close_dialog()
	ex.queue_free()
	await get_tree().process_frame


func _pause_case(ex: Node, label: String, b: SpeechBubble) -> void:
	var problems: PackedStringArray = []
	if not AudioManager.is_voice_playing():
		problems.append("voice tidak berjalan sebelum Jeda")
	var v0 := AudioManager.voice_position()
	var c0 := b.shown_characters() if b != null else 0.0
	ex._set_paused(true)
	await get_tree().create_timer(2.0).timeout
	var v1 := AudioManager.voice_position()
	var c1 := b.shown_characters() if b != null else 0.0
	await _shot("bubble_jeda_" + label)
	ex._set_paused(false)
	await get_tree().create_timer(0.5).timeout
	var v2 := AudioManager.voice_position()
	var c2 := b.shown_characters() if b != null else 0.0
	if absf(v1 - v0) > 0.1:
		problems.append("voice bergerak saat Jeda (%.2f -> %.2f)" % [v0, v1])
	if v2 < v1 or v2 - v1 > 0.8:
		problems.append("voice tidak lanjut dari titik yang sama (%.2f -> %.2f)" % [v1, v2])
	if not AudioManager.is_voice_playing() or AudioManager.is_voice_paused():
		problems.append("voice tidak berjalan setelah Jeda ditutup")
	if b != null:
		if absf(c1 - c0) > 1.0:
			problems.append("ketikan bergerak saat Jeda (%.1f -> %.1f)" % [c0, c1])
		if c2 <= c1 or c2 - c1 > 20.0:
			problems.append("ketikan tidak lanjut dari titik yang sama (%.1f -> %.1f)" % [c1, c2])
	_bubble_issues += problems.size()
	print("[screenshot_ui] Jeda %s: voice %.2f -> (2 dtk Jeda) %.2f -> (0,5 dtk lanjut) %.2f; huruf %.1f -> %.1f -> %.1f; %s" % [
		label, v0, v1, v2, c0, c1, c2,
		"OK" if problems.is_empty() else "MASALAH: " + ", ".join(problems)])


## --only=bubble_keluar : Jeda di tengah voice, lalu "Keluar ke Peta". Voice
## harus langsung berhenti. Game ditutup segera sesudahnya (scene berganti).
func _check_bubble_leave() -> void:
	GameState.current_biome = "hujan"
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _settle()
	await get_tree().create_timer(1.0).timeout
	ex._set_paused(true)
	var before := AudioManager.is_voice_playing()
	ex._leave_to_map()
	print("[screenshot_ui] keluar dari Jeda: voice sebelum %s, sesudah %s, masih dijeda %s -> %s" % [
		before, AudioManager.is_voice_playing(), AudioManager.is_voice_paused(),
		"OK" if before and not AudioManager.is_voice_playing() and not AudioManager.is_voice_paused() else "MASALAH"])
	get_tree().quit()


func _shot_bubble_biome(biome_id: String) -> void:
	GameState.current_biome = biome_id
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _settle()
	var places := [["tengah", 0.0], ["kiri", 280.0], ["kanan", -280.0]]
	for i in ex._object_tips.size():
		var obj_x: float = ex._object_tips[i].x
		for place in places:
			var where: String = place[0]
			var shot_name := "bubble_%s_obj%d_%s" % [biome_id, i + 1, where]
			ex._player.global_position = Vector2(obj_x + float(place[1]), 280.0)
			await get_tree().create_timer(1.0).timeout  # kamera menyusul pemain
			ex._close_dialog()
			await _settle()
			ex._open_dialog(i)
			AudioManager.stop_voice()  # voice sudah didengar/dihentikan: tidak pindah otomatis
			var b: SpeechBubble = ex._bubble
			if where == "tengah":
				print("[screenshot_ui] %s: %d halaman, awal voice %s" % [
					shot_name, b.page_count(), b.page_voice_starts()])
				for p in b.pages():
					print("    | %s" % p)
				await get_tree().create_timer(0.5).timeout
				await _shot(shot_name + "_mengetik")
			b.advance()  # selesaikan ketikan halaman ini
			await _settle()
			_check_bubble(ex, shot_name)
			await _shot(shot_name)
			if where == "tengah":
				for page in range(1, b.page_count()):
					b.advance()  # halaman berikutnya
					b.advance()  # selesaikan ketikan
					await _settle()
					_check_bubble(ex, "%s_hal%d" % [shot_name, page + 1])
					await _shot("%s_hal%d" % [shot_name, page + 1])
	if biome_id == "hujan":
		await _check_bubble_voice(ex)
	ex._close_dialog()
	ex.queue_free()
	await get_tree().process_frame


## --only=voice : seperti sesi baru (New Game tanpa menyimpan). Binar berjalan
## sungguhan (move_right) ke tiap objek Hutan Hujan dan Sabana. Diukur dari
## meter bus audio: voice objek benar-benar keluar, musik dikecilkan selama
## voice, voice tidak diputar otomatis dua kali, ikon suara memutar ulang, dan
## Jeda menghentikan lalu melanjutkan voice. Hasil: "voice: masalah: N".
const VOICE_PEAK_MIN_DB := -40.0
var _voice_issues := 0


func _check_voice_walk() -> void:
	_voice_issues = 0
	for biome_id in ["hujan", "sabana"]:
		await _check_voice_biome(biome_id)
	print("[screenshot_ui] voice: masalah: %d" % _voice_issues)


func _check_voice_biome(biome_id: String) -> void:
	AudioManager._heard.clear()  # sesi baru: semua voice objek belum didengar
	GameState.bubble_tutorial_seen = false
	GameState.current_biome = biome_id
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	# Scene ditambahkan sebagai anak (bukan change_scene), jadi musik diputar manual.
	AudioManager.play_music(StringName("bgm_" + biome_id))
	await get_tree().create_timer(1.0).timeout
	_voice_case("%s petunjuk_awal" % biome_id, &"petunjuk_awal", await _bus_peaks())

	var objects: Array = ex.data["objects"]
	for i in objects.size():
		var want_id := StringName(objects[i].get("voice", ""))
		Input.action_press("move_right")
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 15000 and not (ex._dialog_open and ex._active_object == i):
			await get_tree().process_frame
		Input.action_release("move_right")
		await get_tree().create_timer(0.6).timeout
		var label := "%s objek %d (%s)" % [biome_id, i + 1, want_id]
		if not ex._dialog_open:
			_voice_fail(label, "gelembung tidak terbuka saat berjalan")
			continue
		_voice_case(label, want_id, await _bus_peaks())
		if i == 0:
			await _shot("voice_%s_obj1" % biome_id)

		# Jeda: voice diam di tempat, musik tetap dikecilkan; lanjut dari titik yang sama.
		var v0 := AudioManager.voice_position()
		ex._set_paused(true)
		await get_tree().create_timer(1.0).timeout
		var v1 := AudioManager.voice_position()
		var ducked_in_pause := AudioManager.is_music_ducked()
		ex._set_paused(false)
		await get_tree().create_timer(0.5).timeout
		var v2 := AudioManager.voice_position()
		var pause_ok := absf(v1 - v0) < 0.1 and v2 > v1 and v2 - v1 < 0.8 and ducked_in_pause
		if not pause_ok:
			_voice_issues += 1
		print("[screenshot_ui]   Jeda: voice %.2f -> %.2f -> %.2f, musik kecil saat Jeda %s -> %s" % [
			v0, v1, v2, ducked_in_pause, "OK" if pause_ok else "MASALAH"])

		# Ikon suara: voice diputar ulang dari awal.
		AudioManager.stop_voice()
		await get_tree().create_timer(0.5).timeout
		var bus_after_stop := _music_bus_db()
		var unducked := not AudioManager.is_music_ducked() and bus_after_stop > -1.0
		ex._bubble.replay_requested.emit()
		await get_tree().create_timer(0.4).timeout
		var replay_ok := AudioManager.is_voice_playing() and AudioManager.voice_position() < 1.0
		if not replay_ok or not unducked:
			_voice_issues += 1
		print("[screenshot_ui]   musik normal lagi setelah voice berhenti %s (bus %.1f dB); ikon suara memutar ulang %s -> %s" % [
			unducked, bus_after_stop, replay_ok, "OK" if replay_ok and unducked else "MASALAH"])

	# Kembali ke objek 1: voice tidak diputar otomatis lagi (sekali per sesi).
	AudioManager.stop_voice()
	ex._close_dialog()
	ex._player.global_position = Vector2(ex._object_tips[0].x, 280.0)
	await get_tree().create_timer(1.0).timeout
	var once_ok: bool = ex._dialog_open and not AudioManager.is_voice_playing()
	if not once_ok:
		_voice_issues += 1
	print("[screenshot_ui] %s kembali ke objek 1: gelembung %s, voice otomatis lagi %s -> %s" % [
		biome_id, ex._dialog_open, AudioManager.is_voice_playing(), "OK" if once_ok else "MASALAH"])
	ex._close_dialog()
	AudioManager.stop_voice()
	AudioManager.stop_music(0.0)
	ex.queue_free()
	await get_tree().process_frame


## Puncak (dB) bus Voice dan Music selama ~1 dtk.
func _bus_peaks() -> Vector2:
	var vi := AudioServer.get_bus_index("Voice")
	var mi := AudioServer.get_bus_index("Music")
	var out := Vector2(-200.0, -200.0)
	for i in 60:
		await get_tree().process_frame
		out.x = maxf(out.x, AudioServer.get_bus_peak_volume_left_db(vi, 0))
		out.y = maxf(out.y, AudioServer.get_bus_peak_volume_left_db(mi, 0))
	return out


func _music_bus_db() -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))


func _voice_case(label: String, want_id: StringName, peaks: Vector2) -> void:
	var v: AudioStreamPlayer = AudioManager._voice
	var playing_id := StringName(v.stream.resource_path.get_file().get_basename()) if v.stream != null else &""
	var problems: PackedStringArray = []
	if not AudioManager.is_voice_playing() or playing_id != want_id:
		problems.append("voice yang diputar: %s" % playing_id)
	if peaks.x < VOICE_PEAK_MIN_DB:
		problems.append("bus Voice diam")
	if not AudioManager.is_music_ducked() or _music_bus_db() > MUSIC_DUCKED_MAX_DB:
		problems.append("musik tidak dikecilkan")
	_voice_issues += problems.size()
	print("[screenshot_ui] %s: puncak Voice %.1f dB, Music %.1f dB, bus Music %.1f dB -> %s" % [
		label, peaks.x, peaks.y, _music_bus_db(),
		"OK" if problems.is_empty() else "MASALAH: " + ", ".join(problems)])


const MUSIC_DUCKED_MAX_DB := -5.0


func _voice_fail(label: String, why: String) -> void:
	_voice_issues += 1
	print("[screenshot_ui] %s: MASALAH: %s" % [label, why])


func _check_bubble(ex: Node, shot_name: String) -> void:
	var b: SpeechBubble = ex._bubble
	var problems: PackedStringArray = []
	var full: Rect2 = b.full_rect()
	if not Rect2(0, 0, 640, 360).encloses(full):
		problems.append("keluar layar %s" % full)
	var box := Rect2(b.position, b.size)
	for c in ex._hud.get_children():
		if c == b or c == ex._hint_label or not (c is Control):
			continue
		var r := (c as Control).get_global_rect()
		if r.size.x >= 640.0:
			continue  # menu Jeda / layar penuh
		if box.intersects(r):
			problems.append("menimpa HUD %s %s" % [c.name, r])
	if b.text_line_count() > SpeechBubble.MAX_LINES:
		problems.append("teks %d baris" % b.text_line_count())
	var obj: Vector2 = ex.get_viewport().get_canvas_transform() * ex._object_tips[ex._bubble_object]
	var tip := b.tail_tip()
	if absf(tip.x - obj.x) > 2.0 or tip.y < obj.y - 1.0 or tip.y > 330.0:
		problems.append("ekor %s, objek %s" % [tip, obj])
	_bubble_issues += problems.size()
	print("[screenshot_ui] %s: kotak %s, ekor %s, objek %s, baris %d, hal %d/%d %s" % [
		shot_name, box, tip, obj, b.text_line_count(), b.page_index() + 1, b.page_count(),
		"OK" if problems.is_empty() else "MASALAH: " + ", ".join(problems)])


## Uji perilaku voice di objek 1 Hutan Hujan (Meranti, 2 halaman).
func _check_bubble_voice(ex: Node) -> void:
	var b: SpeechBubble = ex._bubble
	ex._player.global_position = Vector2(ex._object_tips[0].x, 280.0)
	await get_tree().create_timer(1.0).timeout
	ex._close_dialog()
	await _settle()
	ex._open_dialog(0)

	# 1) Dengan voice: halaman pindah sendiri mengikuti voice.
	ex._replay_dialog_voice()
	var starts := b.page_voice_starts()
	var t0 := Time.get_ticks_msec()
	var changed_at := -1.0
	while Time.get_ticks_msec() - t0 < 16000 and AudioManager.is_voice_playing():
		await get_tree().process_frame
		if changed_at < 0.0 and b.page_index() > 0:
			changed_at = AudioManager.voice_position()
	print("[screenshot_ui] voice otomatis: awal halaman %s, pindah pada voice %.2f dtk, driven setelah selesai %s" % [
		starts, changed_at, b.is_voice_driven()])

	# 2) Lompat: tekan lanjut di halaman 1 saat voice berjalan.
	ex._replay_dialog_voice()
	await get_tree().create_timer(1.0).timeout
	b.advance()  # selesaikan ketikan
	b.advance()  # halaman 2 -> voice dilompatkan
	await get_tree().process_frame
	await get_tree().process_frame
	print("[screenshot_ui] lompat: halaman %d, voice di %.2f dtk (target %.2f), masih diputar %s" % [
		b.page_index() + 1, AudioManager.voice_position(),
		starts[1] if starts.size() > 1 else -1.0, AudioManager.is_voice_playing()])
	AudioManager.stop_voice()

	# 3) Efek Suara dimatikan: tidak pindah otomatis.
	var idx := AudioServer.get_bus_index("Voice")
	AudioServer.set_bus_mute(idx, true)
	ex._replay_dialog_voice()
	await get_tree().create_timer(starts[1] + 1.0 if starts.size() > 1 else 2.0).timeout
	print("[screenshot_ui] voice bisu: driven %s, halaman %d (harus 1)" % [
		b.is_voice_driven(), b.page_index() + 1])
	await _shot("bubble_hujan_obj1_bisu_panah")
	AudioManager.stop_voice()
	AudioManager.apply_settings()


func _shot_explore() -> void:
	GameState.current_biome = "hujan"
	var ex := (load("res://scenes/explore.tscn") as PackedScene).instantiate()
	add_child(ex)
	await _settle()
	await _shot("explore")
	# Banner nama biome: tampil penuh, lalu sudah memudar (lihat NAME_BANNER_HOLD).
	await get_tree().create_timer(0.5).timeout
	await _shot("explore_banner")
	print("[screenshot_ui] HUD explore: koin %s, banner %s, petunjuk y=%.0f" % [
		ex._coin_label.get_parent().get_parent().get_global_rect(),
		ex._name_banner.get_global_rect(), ex._hint_label.position.y])
	# Ikon Ulangi dicek saat banner nama biome dan teks petunjuk masih tampil.
	_check_retry_layout(ex, "explore")
	await get_tree().create_timer(3.2).timeout
	await _shot("explore_banner_hilang")
	await _shot_pause_and_confirm(ex, "explore")
	ex._open_dialog(0)
	await _settle()
	await _shot("explore_dialog")
	ex._close_dialog()
	ex._open_briefing()
	await _settle()
	await _shot("explore_briefing")
	await _check_start_button(ex)
	ex._open_card_picker()
	await _settle()
	await _shot("explore_card_picker")
	if ex._card_scroll != null:
		ex._card_scroll.scroll_vertical = 100000
		await _settle()
		await _shot("explore_card_picker_bottom")
	ex.queue_free()
	await get_tree().process_frame


func _shot_runner() -> void:
	GameState.current_biome = "hujan"
	var mg := (load("res://scenes/minigame_runner.tscn") as PackedScene).instantiate()
	add_child(mg)
	await _settle()
	await get_tree().create_timer(3.5).timeout
	await _shot("runner_play")
	await _shot_runner_scroll(mg)
	await _shot_pause_and_confirm(mg, "runner")
	await _shot_runner_seams(mg)
	# Gagal mini-game kini membuka layar hasil (lihat _shot_results: results_kalah).
	mg.queue_free()
	await get_tree().process_frame


## Posisi x tiap lapisan parallax runner, untuk dicetak ke konsol.
func _parallax_positions(mg: Node) -> String:
	var root := mg.get_node_or_null("Placeholders/Parallax") as Node2D
	if root == null:
		return "(tanpa Parallax)"
	var parts: PackedStringArray = []
	for layer in root.get_children():
		if layer is Node2D:
			parts.append("%s=%.1f" % [layer.name, (layer as Node2D).position.x])
	return " ".join(parts)


## Latar runner: 4 frame berurutan saat berlari (posisi harus berubah),
## lalu 2 frame saat Jeda (posisi harus tetap).
func _shot_runner_scroll(mg: Node) -> void:
	for i in 4:
		await _shot("runner_scroll_%d" % (i + 1))
		print("[screenshot_ui] runner_scroll_%d speed=%.1f %s" % [i + 1, mg._speed, _parallax_positions(mg)])
		await get_tree().create_timer(0.2).timeout
	mg._set_paused(true)
	for i in 2:
		await get_tree().create_timer(0.5).timeout
		await _shot("runner_paused_%d" % (i + 1))
		print("[screenshot_ui] runner_paused_%d %s" % [i + 1, _parallax_positions(mg)])
	mg._set_paused(false)
	await get_tree().create_timer(0.3).timeout
	print("[screenshot_ui] runner_resumed %s" % _parallax_positions(mg))


## Uji sambungan loop: game dihentikan, lalu sambungan A|B (lapisan di -320)
## dan B|A2 (lapisan di -960) tiap lapisan diletakkan di tengah layar (x=320).
## Dicetak: selisih warna kolom di sambungan vs rata-rata kolom sekitarnya.
func _shot_runner_seams(mg: Node) -> void:
	var root := mg.get_node_or_null("Placeholders/Parallax") as Node2D
	if root == null:
		return
	mg.set_process(false)
	for child in mg.get_children():
		if child is CanvasItem and child.name != "Placeholders":
			(child as CanvasItem).visible = false
		elif child is CanvasLayer:
			(child as CanvasLayer).visible = false
	for child in mg.get_node("Placeholders").get_children():
		(child as CanvasItem).visible = child == root
	var layers: Array[Node2D] = []
	for layer in root.get_children():
		if layer is Node2D:
			layers.append(layer)
	# "Semua" = komposit; lalu tiap lapisan sendiri (lapisan lain disembunyikan).
	var cases: Array = [["semua", layers]]
	for layer in layers:
		cases.append([str(layer.name), [layer]])
	for c in cases:
		for layer in layers:
			layer.visible = (c[1] as Array).has(layer)
		for seam in [["AB", -320.0], ["BA2", -960.0]]:
			for layer in layers:
				layer.position.x = seam[1]
			await _settle()
			var shot_name := "runner_seam_%s_%s" % [c[0], seam[0]]
			await _shot(shot_name)
			var img := get_viewport().get_texture().get_image()
			print("[screenshot_ui] %s %s" % [shot_name, _seam_score(img)])
			if c[0] == "semua":
				_save_seam_zoom(img, shot_name + "_zoom")


## Selisih warna antara dua kolom piksel bersebelahan tepat di sambungan
## (x desain 320), dibandingkan rata-rata pasangan kolom di sekitarnya.
func _seam_score(img: Image) -> String:
	var scale := img.get_width() / 640.0
	var sx := int(round(320.0 * scale))
	var y0 := int(20.0 * scale)
	var y1 := int(318.0 * scale)
	var col_diff := func(x: int) -> float:
		var d := 0.0
		for y in range(y0, y1):
			var p := img.get_pixel(x - 1, y)
			var q := img.get_pixel(x, y)
			d += absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)
		return d / float(y1 - y0)
	var seam: float = col_diff.call(sx)
	var around := 0.0
	var n := 0
	for off in [-12, -8, -4, 4, 8, 12]:
		around += col_diff.call(sx + off)
		n += 1
	return "sambungan=%.4f sekitar=%.4f" % [seam, around / n]


## Simpan potongan sekitar sambungan, diperbesar 4x (nearest).
func _save_seam_zoom(img: Image, shot_name: String) -> void:
	var scale := img.get_width() / 640.0
	var w := int(80.0 * scale)
	var h := int(150.0 * scale)
	var rect := Rect2i(int(320.0 * scale) - w / 2, int(60.0 * scale), w, h)
	var crop := img.get_region(rect)
	crop.resize(crop.get_width() * 4 / 2, crop.get_height() * 4 / 2, Image.INTERPOLATE_NEAREST)
	var path := "%s/ui_%s_%s.png" % [OUT_DIR, _tag, shot_name]
	var err := crop.save_png(ProjectSettings.globalize_path(path))
	print("[screenshot_ui] %s -> %s" % [path, error_string(err)])


## Mini-game api / sampah: layar main, menu jeda, dan konfirmasi keluar.
func _shot_minigame(path: String, biome_id: String, shot_name: String) -> void:
	GameState.current_biome = biome_id
	var mg := (load(path) as PackedScene).instantiate()
	add_child(mg)
	await _settle()
	await get_tree().create_timer(2.0).timeout
	await _shot(shot_name)
	await _shot_pause_and_confirm(mg, shot_name)
	mg.queue_free()
	await get_tree().process_frame


## Ikon Ulangi di HUD (konfirmasi, jeda, Batal, Esc), lalu menu jeda +
## konfirmasi "Menu Utama" dan "Keluar ke Peta" (popup sama).
## Tombol Ya tidak ditekan, jadi scene tidak berpindah.
func _shot_pause_and_confirm(scene: Node, prefix: String) -> void:
	await _check_retry(scene, prefix)
	scene._set_paused(true)
	await _settle()
	await _shot("%s_pause" % prefix)
	_check_pause_menu(scene, prefix)
	scene._confirm_leave(scene._leave_to_main_menu)
	await _settle()
	await _shot("%s_confirm_menu" % prefix)
	scene._confirm_popup.queue_free()
	await _settle()
	scene._confirm_leave(scene._leave_to_map)
	await _settle()
	await _shot("%s_confirm_map" % prefix)
	scene._confirm_popup.queue_free()
	await _settle()
	scene._set_paused(false)


# ------------------------------------------------- cek rapikan UI (16:9 dst) --

## Masalah dari cek di bawah; dicetak di akhir sebagai
## "rapikan ui: masalah layout: N" (target 0).
var _ui_problems: PackedStringArray = []

const SCREEN := Rect2(0, 0, 640, 360)
## Bagian penting yang sudah tergambar di main_menu_bg.png, dalam koordinat
## gambar diskalakan selebar 640 (640x455), diukur dari piksel gambar.
const MENU_BG_PARTS := {
	"logo RIMBANA": Rect2(64, 103, 344, 108),
	"papan petunjuk": Rect2(404, 160, 182, 219),
	"Binar": Rect2(285, 246, 76, 124),
}
## Sisa minimum bagian penting ke tepi layar (px desain).
const MENU_EDGE_MARGIN := 8.0
## Tombol menu Jeda yang tersisa, berurutan (Ulangi pindah ke ikon HUD).
const PAUSE_MENU_BUTTONS: Array[String] = ["Lanjutkan", "Pengaturan", "Keluar ke Peta", "Menu Utama"]
## Paku di result_board.png (piksel gambar papan): tepi kanan paku kiri dan
## tepi kiri paku kanan. Tombol harus di antara keduanya.
const BOARD_NAIL_LEFT_END_PX := 164.0
const BOARD_NAIL_RIGHT_START_PX := 1090.0


func _ui_fail(where: String, msg: String) -> void:
	_ui_problems.append("%s: %s" % [where, msg])


## Menu utama 16:9: area desain 640x360, latar "cover" tanpa gepeng, logo /
## papan / Binar utuh, teks papan di atas papan gambar, KREDIT utuh.
func _check_main_menu(menu: Node) -> void:
	var w := get_window()
	if w.content_scale_size != Vector2i(640, 360):
		_ui_fail("menu utama", "area desain %s, harusnya 640x360" % w.content_scale_size)
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		var ws := DisplayServer.window_get_size()
		if absf(float(ws.x) / float(ws.y) - 16.0 / 9.0) > 0.01:
			_ui_fail("menu utama", "jendela %s bukan 16:9" % ws)
	var bg := menu.get_node("Background") as TextureRect
	var r := bg.get_global_rect()
	var tex := bg.texture.get_size()
	if absf(r.size.x / r.size.y - tex.x / tex.y) > 0.002:
		_ui_fail("menu utama", "latar gepeng (%s, gambar %s)" % [r.size, tex])
	if not r.encloses(SCREEN):
		_ui_fail("menu utama", "latar tidak menutupi layar (%s)" % r)
	var k := r.size.x / 640.0
	var parts := {}
	for part in MENU_BG_PARTS:
		var p: Rect2 = MENU_BG_PARTS[part]
		var on_screen := Rect2(r.position + p.position * k, p.size * k)
		parts[part] = on_screen
		if not SCREEN.grow(-MENU_EDGE_MARGIN).encloses(on_screen):
			_ui_fail("menu utama", "%s terpotong / terlalu mepet tepi (%s)" % [part, on_screen])
		print("[screenshot_ui] menu utama: %s y %.1f-%.1f (sisa atas %.1f, bawah %.1f)" % [
			part, on_screen.position.y, on_screen.end.y, on_screen.position.y, 360.0 - on_screen.end.y])
	var planks: Rect2 = parts["papan petunjuk"]
	var plank_boxes: Array[Rect2] = []
	for n in ["PlayButton", "SettingButton", "ExitButton"]:
		var b := menu.get_node("Planks/" + n) as Button
		var box := _rotated_bounds(b)
		plank_boxes.append(box)
		if not SCREEN.encloses(box):
			_ui_fail("menu utama", "%s keluar layar (%s)" % [n, box])
		if not planks.has_point(box.get_center()):
			_ui_fail("menu utama", "teks %s tidak di atas papan gambar (%s)" % [n, box])
	var credits := menu.get_node("CreditsButton") as Button
	var cr := credits.get_global_rect()
	if not SCREEN.grow(-4).encloses(cr):
		_ui_fail("menu utama", "KREDIT keluar layar (%s)" % cr)
	for part in parts:
		if cr.intersects(parts[part]):
			_ui_fail("menu utama", "KREDIT menimpa %s" % part)
	print("[screenshot_ui] menu utama: latar %s, papan %s, KREDIT %s" % [r, plank_boxes, cr])


## Kotak pembatas tombol yang diputar (rotation + pivot), koordinat layar.
func _rotated_bounds(c: Control) -> Rect2:
	var t := c.get_global_transform()
	var box := Rect2(t * Vector2.ZERO, Vector2.ZERO)
	for p in [Vector2(c.size.x, 0), c.size, Vector2(0, c.size.y)]:
		box = box.expand(t * p)
	return box


## Perpindahan menu utama -> intro. Tiruan GameState.change_scene() (scene uji
## ini tidak bisa diganti): fade hitam setengah di atas menu, ganti ke intro,
## fade setengah di atas intro, intro. Ukuran jendela dan area desain harus
## sama di kedua layar (dulu menu 1350x960 / 640x455, intro 1440x810 / 640x360).
func _shot_menu_to_intro() -> void:
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await _settle()
	var win_menu := DisplayServer.window_get_size()
	var area_menu := get_window().content_scale_size
	await _shot("menu_ke_intro_1_menu")
	var fade: ColorRect = GameState._fade_rect
	var tip: Label = GameState._tip_label
	tip.text = GameState.LOADING_TIPS[0]
	fade.modulate.a = 0.5
	tip.modulate.a = 0.5
	await _settle()
	await _shot("menu_ke_intro_2_pudar")
	GameState.apply_game_window()  # sama dengan change_scene() untuk scene non-menu
	menu.queue_free()
	var intro := (load("res://scenes/intro.tscn") as PackedScene).instantiate()
	add_child(intro)
	intro._finished = true  # jangan pindah ke peta setelah slide
	await _settle()
	var win_intro := DisplayServer.window_get_size()
	var area_intro := get_window().content_scale_size
	await _shot("menu_ke_intro_3_pudar")
	fade.modulate.a = 0.0
	tip.modulate.a = 0.0
	await get_tree().create_timer(1.0).timeout
	await _shot("menu_ke_intro_4_intro")
	print("[screenshot_ui] menu -> intro: jendela %s -> %s, area desain %s -> %s" % [
		win_menu, win_intro, area_menu, area_intro])
	if win_menu != win_intro or area_menu != area_intro:
		_ui_fail("menu -> intro", "ukuran berubah (jendela %s -> %s, area %s -> %s)" % [
			win_menu, win_intro, area_menu, area_intro])
	intro.queue_free()
	await get_tree().process_frame


## Tunas intro (--only=tunas): 4 tahap gambar (bila file ada) lalu placeholder.
## Dicek: semua tahap satu skala, dasar tanah tiap tahap tepat di titik node
## Sprout (tidak bergeser saat berganti), tahap 4 muat di SPROUT_BOX, tahap
## berganti tepat waktu (tahap terakhir utuh di akhir voice over slide 5),
## placeholder tumbuh ke ukuran kotaknya. Frame: ui_<tag>_intro_tunas_*.png.
func _shot_sprout() -> void:
	await _shot_sprout_case(false)
	await _shot_sprout_case(true)


func _shot_sprout_case(force_placeholder: bool) -> void:
	var intro := (load("res://scenes/intro.tscn") as PackedScene).instantiate()
	add_child(intro)
	await _settle()
	intro._finished = true  # hentikan alur otomatis
	intro._text.visible = false
	AudioManager.stop_voice()
	if force_placeholder:
		var none: Array[Dictionary] = []
		intro.use_sprout_stages(none)
	# Tunggu tween warna latar slide 1 (1,2 dtk) selesai, lalu pakai warna
	# slide terakhir (saat tunas muncul).
	await get_tree().create_timer(1.3).timeout
	var last: Dictionary = intro.SLIDES[intro.SLIDES.size() - 1]
	if intro._uses_art():
		intro._bg.art_modulate = intro.bg_tint(last)
	await _settle()
	var sprout: Node2D = intro._sprout
	var stages: Array = intro._sprout_stages
	var mode := "placeholder" if stages.is_empty() else "gambar"
	var where := "tunas " + mode
	if not force_placeholder:
		var on_disk := 0
		for spec: Dictionary in intro.SPROUT_STAGES:
			on_disk += 1 if ResourceLoader.exists(spec["path"]) else 0
		if stages.size() != on_disk:
			_ui_fail(where, "%d tahap dipasang, %d file ada" % [stages.size(), on_disk])
	var origin := sprout.global_position
	var voice_seconds := AudioManager.voice_length(StringName("intro_%d" % intro.SLIDES.size()))
	var slide_seconds: float = intro.slide_duration(last, voice_seconds)
	var finish: float = intro.sprout_finish_time(slide_seconds, voice_seconds)
	intro._show_sprout(finish)

	# Jadwal frame (dtk dari awal slide). Waktu dihitung dari delta game (sama
	# dengan tween), bukan jam dinding: menyimpan PNG membuat frame tersendat.
	var g: float = intro.SPROUT_GROW_TIME
	var cf: float = intro.SPROUT_CROSSFADE
	var plan: Array = [["1_awal", 0.1], ["1_tumbuh", 0.45], ["1_utuh", g + 0.05]]
	for i in range(1, stages.size()):
		var t: float = intro.sprout_stage_time(i, stages.size(), finish)
		plan.append(["%d_crossfade" % (i + 1), t - cf * 0.5])
		plan.append(["%d_utuh" % (i + 1), t + 0.05])
	var elapsed := 0.0
	for step in plan:
		var at: float = step[1]
		while elapsed < at:
			elapsed += get_process_delta_time()
			await get_tree().process_frame
		await _shot("intro_tunas_%s_%s" % [mode, step[0]])
		var alphas: Array[String] = []
		for st: Sprite2D in stages:
			alphas.append("%.2f" % st.modulate.a)
		print("[screenshot_ui] %s %s (%.2f dtk): skala %.3f, alpha tunas %.2f, alpha tahap [%s]" % [
			where, step[0], elapsed, sprout.scale.x, sprout.modulate.a, ", ".join(alphas)])
		var frame: String = step[0]
		if frame.ends_with("_utuh") and not stages.is_empty():
			var idx := int(frame.get_slice("_", 0)) - 1
			for j in stages.size():
				var want := 1.0 if j == idx else 0.0
				if absf((stages[j] as Sprite2D).modulate.a - want) > 0.02:
					_ui_fail(where, "saat %s alpha tahap %d = %.2f, harusnya %.0f" % [
						frame, j + 1, (stages[j] as Sprite2D).modulate.a, want])
	if absf(sprout.scale.x - 1.0) > 0.001:
		_ui_fail(where, "skala akhir %.3f, harusnya 1" % sprout.scale.x)
	print("[screenshot_ui] %s: voice slide 5 %.2f dtk, slide %.2f dtk, tahap terakhir utuh di %.2f dtk" % [
		where, voice_seconds, slide_seconds, finish])
	if voice_seconds > 0.0 and absf(finish - voice_seconds) > 0.01:
		_ui_fail(where, "tahap terakhir utuh di %.2f dtk, voice selesai %.2f dtk" % [finish, voice_seconds])

	var box_size: Vector2 = intro.SPROUT_BOX
	if stages.is_empty():
		var base := _stem_base(intro)
		if base.distance_to(origin) > 0.5:
			_ui_fail(where, "pangkal batang %s, harusnya %s" % [base, origin])
		var final_size := _placeholder_bounds(intro).size
		print("[screenshot_ui] %s: pangkal %s, ukuran akhir %s" % [where, base, final_size])
		if final_size.distance_to(box_size) > 2.0:
			_ui_fail(where, "ukuran akhir placeholder %s, harusnya sekitar %s" % [final_size, box_size])
	else:
		var k: float = (stages[0] as Sprite2D).scale.x
		for j in stages.size():
			var st: Sprite2D = stages[j]
			var base_px: Vector2 = st.get_meta(&"sprout_base")
			var top_px: float = float(st.get_meta(&"sprout_top"))
			var base := st.get_global_transform() * base_px
			var top := st.get_global_transform() * Vector2(base_px.x, top_px)
			var size := Vector2(st.texture.get_width(), st.texture.get_height()) * st.scale.x
			print("[screenshot_ui] %s tahap %d: skala %.5f, dasar tanah %s, tinggi di atas dasar %.1f px, kanvas %s px" % [
				where, j + 1, st.scale.x, base, base.y - top.y, size])
			if absf(st.scale.x - k) > 0.00001:
				_ui_fail(where, "skala tahap %d %.5f beda dengan tahap 1 %.5f" % [j + 1, st.scale.x, k])
			if base.distance_to(origin) > 0.05:
				_ui_fail(where, "dasar tanah tahap %d di %s, harusnya %s" % [j + 1, base, origin])
			if base.y - top.y > box_size.y + 0.05:
				_ui_fail(where, "tahap %d setinggi %.1f px, kotak %.0f" % [j + 1, base.y - top.y, box_size.y])
			if j == stages.size() - 1:
				var half := maxf(base_px.x, st.texture.get_width() - base_px.x) * k
				var fits_h := absf(base.y - top.y - box_size.y) < 0.05
				var fits_w := absf(half * 2.0 - box_size.x) < 0.05
				if not (fits_h or fits_w) or half * 2.0 > box_size.x + 0.05:
					_ui_fail(where, "tahap terakhir tidak pas di kotak %s (tinggi %.1f, lebar %.1f)" % [
						box_size, base.y - top.y, half * 2.0])
	intro.queue_free()
	await get_tree().process_frame


## Tengah bawah batang placeholder.
func _stem_base(intro: Node) -> Vector2:
	var stem := intro._sprout.get_node("Stem") as Control
	return stem.get_global_transform() * Vector2(stem.size.x / 2.0, stem.size.y)


## Kotak pembatas placeholder di layar (batang + dua daun yang diputar).
func _placeholder_bounds(intro: Node) -> Rect2:
	var box := Rect2()
	var first := true
	for part in ["Stem", "LeafL", "LeafR"]:
		var b := _rotated_bounds(intro._sprout.get_node(part) as Control)
		box = b if first else box.merge(b)
		first = false
	return box


## Tombol "Menu Utama" di peta: hover, konfirmasi Ya/Batal (pesan peta),
## Batal menutup tanpa pindah scene.
func _check_map_main_menu(map: Node) -> void:
	var btn := map.get_node("TopBar/MainMenuButton") as Button
	_hover(btn)
	await get_tree().create_timer(0.4).timeout
	await _shot("map_menu_utama_hover")
	if not btn.scale.is_equal_approx(Vector2(1.08, 1.08)):
		_ui_fail("peta", "tombol rumah tidak membesar saat hover (skala %s)" % btn.scale)
	_mouse_move(Vector2(320, 340))
	btn.pressed.emit()
	await _settle()
	await _shot("map_menu_utama_konfirmasi")
	var popup: Control = map._confirm_popup
	if popup == null or not _has_label(popup, map.MAIN_MENU_MESSAGE):
		_ui_fail("peta", "konfirmasi Menu Utama tidak tampil / pesannya beda")
	var batal := _find_button(popup, "Batal") if popup != null else null
	if batal == null or _find_button(popup, "Ya") == null:
		_ui_fail("peta", "konfirmasi Menu Utama tanpa tombol Ya / Batal")
	else:
		batal.pressed.emit()
		await _settle()
		if is_instance_valid(popup):
			_ui_fail("peta", "Batal tidak menutup konfirmasi Menu Utama")
	print("[screenshot_ui] peta: tombol rumah Menu Utama %s, gerigi %s" % [
		btn.get_global_rect(), (map.get_node("TopBar/SettingButton") as Control).get_global_rect()])


func _has_label(root: Node, text: String) -> bool:
	for c in root.find_children("*", "Label", true, false):
		if (c as Label).text == text:
			return true
	return false


func _hud_of(scene: Node) -> CanvasLayer:
	var hud: Variant = scene.get("_hud")
	if hud == null:
		hud = scene.get("_hud_layer")
	return hud as CanvasLayer


## Ikon Ulangi: kotak setinggi tombol Jeda, sejajar, GAP px di kirinya, dan
## (termasuk saat membesar karena hover) tidak menimpa isi HUD lain: kapsul
## koin, banner nama biome, teks petunjuk, label waktu/koin/kartu, dst.
func _check_retry_layout(scene: Node, prefix: String) -> void:
	var where := "ulangi " + prefix
	var hud := _hud_of(scene)
	var retry: TextureButton = scene.get("_retry_button")
	var jeda := _find_button(hud, "Jeda")
	if retry == null or jeda == null:
		_ui_fail(where, "ikon Ulangi atau tombol Jeda tidak ada")
		return
	var r := Rect2(retry.position, retry.size)
	var j := Rect2(jeda.position, jeda.size)
	if absf(r.size.y - j.size.y) > 0.5 or absf(r.size.x - r.size.y) > 0.5:
		_ui_fail(where, "ukuran ikon %s, harusnya %.0f x %.0f (tinggi Jeda)" % [r.size, j.size.y, j.size.y])
	if absf(r.get_center().y - j.get_center().y) > 0.5:
		_ui_fail(where, "ikon tidak sejajar Jeda (tengah y %.1f vs %.1f)" % [r.get_center().y, j.get_center().y])
	if absf(j.position.x - r.end.x - RetryButton.GAP) > 0.5:
		_ui_fail(where, "jarak ikon ke Jeda %.1f, harusnya %.1f" % [j.position.x - r.end.x, RetryButton.GAP])
	# Membesar karena hover (UI.add_hover_motion: maks. 6% / 6 px per sisi).
	var s := minf(UI.HOVER_MAX_SCALE, 1.0 + 2.0 * UI.HOVER_MAX_GROW_PX / maxf(r.size.y, 1.0))
	var hover := r.grow(r.size.x * (s - 1.0) / 2.0)
	var checked: PackedStringArray = []
	for c in hud.get_children():
		if c == retry or c == jeda or not c is Control or not (c as Control).visible:
			continue
		var cr := (c as Control).get_global_rect()
		# Lewati lapisan selebar layar (menu Jeda, popup, kilat) dan label kosong.
		if cr.size.x >= 600.0 and cr.size.y >= 300.0:
			continue
		if c is Label and (c as Label).text == "":
			continue
		checked.append("%s%s" % [c.name if not String(c.name).begins_with("@") else c.get_class(), cr])
		if hover.intersects(cr):
			_ui_fail(where, "ikon (hover) %s menimpa %s %s" % [hover, c.get_class(), cr])
	print("[screenshot_ui] %s: ikon %s, Jeda %s; dicek terhadap %s" % [where, r, j, ", ".join(checked)])


## Ikon Ulangi: hover, konfirmasi "Ulangi level ini?" (game dijeda, menu
## Jeda tidak tampil), Batal melanjutkan game, Esc juga. Ya tidak ditekan.
func _check_retry(scene: Node, prefix: String) -> void:
	var where := "ulangi " + prefix
	_check_retry_layout(scene, prefix)
	var retry: TextureButton = scene.get("_retry_button")
	if retry == null:
		return
	_hover(retry)
	await get_tree().create_timer(0.3).timeout
	await _shot("%s_ulangi_hover" % prefix)
	_mouse_move(Vector2(4, 356))
	var voice_before := AudioManager.is_voice_playing()

	scene._confirm_retry()
	await _settle()
	await _shot("%s_ulangi_konfirmasi" % prefix)
	var popup: Control = scene._confirm_popup
	if popup == null or not _has_label(popup, RetryButton.CONFIRM_MESSAGE):
		_ui_fail(where, "konfirmasi \"%s\" tidak tampil" % RetryButton.CONFIRM_MESSAGE)
		return
	if _find_button(popup, "Ya") == null or _find_button(popup, "Batal") == null:
		_ui_fail(where, "konfirmasi tanpa tombol Ya / Batal")
	if not scene._paused:
		_ui_fail(where, "game tidak dijeda selama konfirmasi")
	var pause_menu: Control = scene._pause_menu
	if pause_menu != null and pause_menu.visible:
		_ui_fail(where, "menu Jeda ikut tampil di belakang konfirmasi")
	var p1 := _game_probe(scene)
	await get_tree().create_timer(0.5).timeout
	var p2 := _game_probe(scene)
	if p1 != p2:
		_ui_fail(where, "game tetap berjalan selama konfirmasi (%s -> %s)" % [p1, p2])
	if voice_before and not AudioManager.is_voice_paused():
		_ui_fail(where, "voice tidak dijeda selama konfirmasi")

	# Batal = lanjut main.
	_find_button(popup, "Batal").pressed.emit()
	await _settle()
	if is_instance_valid(popup):
		_ui_fail(where, "Batal tidak menutup konfirmasi")
	if scene._paused:
		_ui_fail(where, "Batal tidak melanjutkan game")
	await get_tree().create_timer(0.2).timeout
	var p3 := _game_probe(scene)
	if p3 == p2:
		_ui_fail(where, "game tidak berjalan lagi setelah Batal (%s)" % p3)
	if voice_before and AudioManager.is_voice_paused():
		_ui_fail(where, "voice tidak lanjut setelah Batal")

	# Esc / P saat konfirmasi = Batal.
	scene._confirm_retry()
	await _settle()
	popup = scene._confirm_popup
	var ev := InputEventAction.new()
	ev.action = &"pause"
	ev.pressed = true
	get_viewport().push_input(ev)
	await _settle()
	if is_instance_valid(popup):
		_ui_fail(where, "Esc tidak menutup konfirmasi")
	if scene._paused or (pause_menu != null and pause_menu.visible):
		_ui_fail(where, "Esc pada konfirmasi tidak kembali ke permainan")
	print("[screenshot_ui] %s: konfirmasi %s, game %s -> (0,5 dtk) %s -> (Batal) %s" % [
		where, "jeda" if p1 == p2 else "BERJALAN", p1, p2, p3])


## Penanda game berjalan: mini-game = sisa waktu + sisa Freeze; explore =
## mode kendali Binar (LOCKED saat dijeda).
func _game_probe(scene: Node) -> String:
	if scene is MinigameBase:
		return "%.3f" % (float(scene.time_left) + float(scene._freeze_left))
	var player: BinarPlayer = scene.get("_player")
	return "kendali %d" % (player.control_mode if player != null else -1)


## Menu Jeda: tinggal Lanjutkan, Pengaturan, Keluar ke Peta, Menu Utama.
func _check_pause_menu(scene: Node, prefix: String) -> void:
	var texts: Array[String] = []
	for c in (scene._pause_menu as Node).find_children("*", "Button", true, false):
		if (c as Button).visible:
			texts.append((c as Button).text)
	if texts != PAUSE_MENU_BUTTONS:
		_ui_fail("menu Jeda " + prefix, "tombol %s, harusnya %s" % [texts, PAUSE_MENU_BUTTONS])
	print("[screenshot_ui] menu Jeda %s: %s" % [prefix, texts])


## Tombol "Mulai" di briefing (sebelum mini-game, mis. lari dari harimau):
## font, ukuran, dan gaya setara dengan "Ganti Kartu" dan "Kembali" di panel
## yang sama (papan kayu theme, Hey Comic, hover membesar).
func _check_start_button(ex: Node) -> void:
	var start := _find_button(ex._briefing, "Mulai")
	var peers: Array[Button] = [_find_button(ex._briefing, "Ganti Kartu"), _find_button(ex._briefing, "Kembali")]
	if start == null or peers.has(null):
		_ui_fail("tombol Mulai", "tombol Mulai / Ganti Kartu / Kembali tidak ditemukan")
		return
	var fs := start.get_theme_font_size("font_size")
	var sizes: Array[String] = []
	for b in [start] + peers:
		sizes.append("%s %d px %s" % [b.text, b.get_theme_font_size("font_size"), b.size])
	for ref in peers:
		var ref_fs := ref.get_theme_font_size("font_size")
		if fs != ref_fs:
			_ui_fail("tombol Mulai", "font %d, tombol %s %d" % [fs, ref.text, ref_fs])
		if start.custom_minimum_size != ref.custom_minimum_size or start.size.distance_to(ref.size) > 0.5:
			_ui_fail("tombol Mulai", "ukuran %s (min %s), tombol %s %s (min %s)" % [
				start.size, start.custom_minimum_size, ref.text, ref.size, ref.custom_minimum_size])
		if start.theme_type_variation != ref.theme_type_variation or start.flat != ref.flat:
			_ui_fail("tombol Mulai", "gaya theme berbeda dengan tombol " + ref.text)
	for state in ["normal", "hover", "pressed"]:
		if start.has_theme_stylebox_override(state):
			_ui_fail("tombol Mulai", "stylebox %s ditimpa (harusnya papan kayu theme)" % state)
	if not start.has_meta(&"ui_hover_motion"):
		_ui_fail("tombol Mulai", "tanpa efek hover membesar")
	_hover(start)
	await get_tree().create_timer(0.4).timeout
	await _shot("explore_briefing_mulai_hover")
	_mouse_move(Vector2(4, 356))
	await get_tree().create_timer(0.2).timeout
	print("[screenshot_ui] tombol briefing: %s" % ", ".join(sizes))


## Papan hasil: celah antar tombol = BUTTON_GAP_PX, baris simetris di tengah
## (BUTTON_ROW_CENTER_X_PX), tombol samping sama besar dan sejajar, semua di
## dalam papan dan di antara kedua paku.
func _check_result_buttons(root: Node, where: String) -> void:
	var rb: ResultBoard = null
	for c in root.find_children("*", "Control", true, false):
		if c is ResultBoard:
			rb = c
	if rb == null:
		_ui_fail(where, "ResultBoard tidak ditemukan")
		return
	var board: TextureRect = null
	for c in rb.find_children("*", "TextureRect", true, false):
		var t := (c as TextureRect).texture
		if t != null and t.resource_path.ends_with("result_board.png"):
			board = c
	var buttons: Array[TextureButton] = []
	for c in board.get_children():
		if c is TextureButton:
			buttons.append(c)
	buttons.sort_custom(func(a: TextureButton, b: TextureButton) -> bool: return a.position.x < b.position.x)
	var k: float = rb._k
	var gap_want := ResultBoard.BUTTON_GAP_PX * k
	var gaps: Array[float] = []
	for i in range(buttons.size() - 1):
		var g := buttons[i + 1].position.x - (buttons[i].position.x + buttons[i].size.x)
		gaps.append(g)
		if absf(g - gap_want) > 0.05:
			_ui_fail(where, "celah tombol %d-%d %.2f px, harusnya %.2f" % [i + 1, i + 2, g, gap_want])
	var left := buttons[0].position.x
	var right := buttons[-1].position.x + buttons[-1].size.x
	var center := ResultBoard.BUTTON_ROW_CENTER_X_PX * k
	if absf((left + right) / 2.0 - center) > 0.05:
		_ui_fail(where, "baris tombol tidak simetris (tengah %.2f, harusnya %.2f)" % [(left + right) / 2.0, center])
	if absf(buttons[0].size.x - buttons[-1].size.x) > 0.05 \
			or absf(buttons[0].position.y - buttons[-1].position.y) > 0.05:
		_ui_fail(where, "tombol kiri dan kanan tidak sama besar / sejajar")
	if left < BOARD_NAIL_LEFT_END_PX * k or right > BOARD_NAIL_RIGHT_START_PX * k:
		_ui_fail(where, "tombol menimpa paku (x %.1f-%.1f, paku %.1f / %.1f)" % [
			left, right, BOARD_NAIL_LEFT_END_PX * k, BOARD_NAIL_RIGHT_START_PX * k])
	var board_rect := Rect2(Vector2.ZERO, board.size)
	for b in buttons:
		if not board_rect.encloses(Rect2(b.position, b.size)):
			_ui_fail(where, "tombol %s keluar papan" % b.tooltip_text)
	print("[screenshot_ui] papan hasil %s: %d tombol, celah %s px (target %.2f), x %.1f-%.1f di papan %.1f, sisa ke paku kiri %.1f, kanan %.1f" % [
		where, buttons.size(), gaps, gap_want, left, right, board.size.x,
		left - BOARD_NAIL_LEFT_END_PX * k, BOARD_NAIL_RIGHT_START_PX * k - right])


# --------------------------------------------------------------- bantuan --

## Kirim gerakan mouse palsu ke tengah tombol supaya state hover aktif.
func _hover(b: Control) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = b.get_global_rect().get_center()
	ev.global_position = ev.position
	get_viewport().push_input(ev, true)


func _settle() -> void:
	for i in WAIT_FRAMES:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/ui_%s_%s.png" % [OUT_DIR, _tag, shot_name]
	var err := get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("[screenshot_ui] %s -> %s" % [path, error_string(err)])
