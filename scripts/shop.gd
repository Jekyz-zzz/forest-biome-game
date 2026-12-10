extends Control
## Toko hutan satu halaman: 1 jenis bibit + 2 pupuk dengan kekuatan berbeda.
## Setiap item punya batas minimal dan maksimal pembelian. Beli -> dapat
## kartu power-up acak. Koin kurang / batas penuh -> pesan + getar.

const ITEMS := [
	{
		"id": "meranti",
		"name": "Bibit Pohon",
		"price": 40,
		"desc": "Satu bibit untuk semua area hutan.",
		"color": Color("66bb6a"),
	},
	{
		"id": "kompos",
		"name": "Pupuk Kompos",
		"price": 60,
		"desc": "Kesuburan +1. Perawatan ringan.",
		"color": Color("8d6e63"),
	},
	{
		"id": "super",
		"name": "Super Pupuk",
		"price": 110,
		"desc": "Kesuburan +3. Pemulihan cepat.",
		"color": Color("7ed957"),
	},
]

var _coin_label: Label
## Posisi istirahat label koin. Dicatat setelah layout (saat dibuat dan setiap
## kali teks koin berubah, karena label melebar ke kiri), BUKAN di awal tiap
## goyangan: kalau diambil saat label masih bergoyang, geseran menumpuk.
var _coin_rest := Vector2.ZERO
var _coin_shake_tween: Tween
var _items_box: VBoxContainer
var _cards_box: VBoxContainer
var _equipped_label: Label
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_topbar()
	_build_panels()
	_build_toast()

	GameState.coins_changed.connect(_on_coins_changed)
	_refresh_items()
	_refresh_cards()


# ------------------------------------------------------------------ latar --
# Latar toko (base, rak, daun, glow) ada sebagai node di scenes/shop.tscn.


# ----------------------------------------------------------------- topbar --

func _build_topbar() -> void:
	var back := UI.button("Kembali", 14, Vector2(90, 30))
	back.position = Vector2(10, 10)
	back.pressed.connect(_on_back)
	add_child(back)

	var title := UI.title("Toko Hutan", 22)
	title.position = Vector2(0, 2)  # sedikit naik: beri ruang tab di bawahnya
	title.size = Vector2(640, 30)
	add_child(title)

	# Ditambatkan ke pojok kanan atas (margin 10) dan melebar ke kiri sesuai
	# panjang teks, jadi angka koin sebesar apa pun tetap terlihat utuh.
	_coin_label = UI.label(
		"Koin: %d" % GameState.coins, 15, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT
	)
	add_child(_coin_label)
	_coin_label.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE
	)
	_coin_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_coin_label.offset_right = -10
	_coin_label.offset_top = 14
	_remember_coin_rest()
	# Catat sekali lagi setelah layout pertama selesai (ukuran font dari theme).
	_remember_coin_rest.call_deferred()


func _on_coins_changed(total: int) -> void:
	_stop_coin_shake()
	_coin_label.text = "Koin: %d" % total
	# Lebar label baru diterapkan setelah layout: catat posisi sesudahnya.
	_remember_coin_rest.call_deferred()


func _remember_coin_rest() -> void:
	_coin_rest = _coin_label.position


func _on_back() -> void:
	GameState.change_scene("res://scenes/map.tscn")


# ---------------------------------------------------------------- panel --

func _build_panels() -> void:
	# Tinggi panel sama dengan Koleksi Kartu (bawah di y=346, margin 14).
	# Daftar item ada di ScrollContainer: kalau isinya bertambah, daftar
	# bisa digulir dan bingkai panel tetap di dalam layar.
	var left := UI.panel_box(Vector2(376, 258))
	left.position = Vector2(10, 88)
	add_child(left)

	var lv := UI.vbox(6)
	left.add_child(lv)

	var head := UI.hbox(8)
	lv.add_child(head)
	var head_label := UI.label("Belanja", 16, Color("bdf2a0"))
	head.add_child(head_label)
	var note := UI.label("Beli untuk dapat kartu acak", 10, Color(0.85, 0.9, 0.82, 0.8))
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(note)

	var items_scroll := ScrollContainer.new()
	items_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(items_scroll)

	_items_box = UI.vbox(5)
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_scroll.add_child(_items_box)

	var right := UI.panel_box(Vector2(234, 258))
	right.position = Vector2(396, 88)
	add_child(right)

	var rv := UI.vbox(6)
	right.add_child(rv)
	rv.add_child(UI.label("Koleksi Kartu", 15, Color("bdf2a0")))

	_equipped_label = UI.label("", 11, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 200)
	rv.add_child(_equipped_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(scroll)

	_cards_box = UI.vbox(6)
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_cards_box)


func _wrap_row(content: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UI.flat(Color(1, 1, 1, 0.06), 8)
	sb.set_content_margin_all(6)
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(content)
	return p


# ---------------------------------------------------------------- item --

func _refresh_items() -> void:
	for child in _items_box.get_children():
		_items_box.remove_child(child)
		child.queue_free()

	for item in ITEMS:
		_items_box.add_child(_make_item_row(item))

	var note := UI.label(
		"Beli 1 bibit dan 1 pupuk apa saja supaya peta mulai hijau!",
		9, Color(0.85, 0.9, 0.82, 0.7), HORIZONTAL_ALIGNMENT_CENTER
	)
	_items_box.add_child(note)


func _make_item_row(item: Dictionary) -> Control:
	var item_id := String(item["id"])
	var bought := GameState.purchase_count(item_id)
	var max_count := GameState.purchase_max(item_id)
	var full := bought >= max_count

	# Baris ringkas (2 baris teks): [warna] nama + jumlah dibeli / deskripsi,
	# lalu harga di kiri tombol Beli supaya 3 item muat di panel.
	var row := UI.hbox(8)

	var chip := ColorRect.new()
	chip.color = item["color"]
	chip.custom_minimum_size = Vector2(14, 14)
	row.add_child(chip)

	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_line := UI.hbox(6)
	var name_l := UI.label(String(item["name"]), 13)
	name_line.add_child(name_l)
	var count_l := UI.label(
		"Dibeli %d dari %d" % [bought, max_count],
		9, UI.GOLD if full else Color(0.85, 0.9, 0.82, 0.7)
	)
	count_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_line.add_child(count_l)
	info.add_child(name_line)
	var desc_l := UI.label(
		String(item["desc"]), 10, Color(0.85, 0.9, 0.82, 0.8)
	)
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc_l)
	row.add_child(info)

	var price := UI.label(
		"%d koin" % int(item["price"]), 11, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT
	)
	price.custom_minimum_size = Vector2(52, 0)
	price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(price)

	# Lebar 76 muat "Beli" maupun "Maks", jadi kolom harga tetap sejajar.
	var buy := UI.button("Maks" if full else "Beli", 12, Vector2(76, 24))
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.disabled = full
	buy.set_meta(&"sfx", &"")  # bunyi buy / buy_fail diputar di _on_buy
	buy.pressed.connect(_on_buy.bind(item))
	row.add_child(buy)

	return _wrap_row(row)


func _on_buy(item: Dictionary) -> void:
	var item_id := String(item["id"])
	var max_count := GameState.purchase_max(item_id)
	if not GameState.can_purchase(item_id, 1):
		AudioManager.play_sfx(&"buy_fail")
		_show_toast("Batas %s sudah penuh (%d/%d)." % [
			String(item["name"]), GameState.purchase_count(item_id), max_count,
		])
		_refresh_items()
		return

	var price := int(item["price"])
	if not GameState.spend_coins(price):
		AudioManager.play_sfx(&"buy_fail")
		_show_toast("Koin belum cukup. Selamatkan hutan dulu, ya!")
		_shake_coins()
		return

	# Catat bibit/pupuk supaya peta makin hijau. Kalau gagal, kembalikan koin.
	if not GameState.record_purchase(item_id):
		GameState.add_coins(price)
		AudioManager.play_sfx(&"buy_fail")
		_show_toast("Batas pembelian sudah penuh.")
		_refresh_items()
		return

	AudioManager.play_sfx(&"buy")
	_refresh_items()
	var card_id := GameState.random_card_id()
	GameState.add_card(card_id)
	_refresh_cards()
	_show_reveal(card_id)


# --------------------------------------------------------------- koleksi --

func _refresh_cards() -> void:
	for child in _cards_box.get_children():
		_cards_box.remove_child(child)
		child.queue_free()

	if GameState.equipped_card == "":
		_equipped_label.text = "Slot kosong - pilih satu kartu."
	else:
		var equipped: Dictionary = GameState.CARDS.get(GameState.equipped_card, {})
		_equipped_label.text = "Terpasang: %s" % String(
			equipped.get("name", GameState.equipped_card)
		)

	var owned_any := false
	for card_id in GameState.CARDS:
		var count := int(GameState.owned_cards.get(card_id, 0))
		if count <= 0:
			continue
		owned_any = true
		_cards_box.add_child(_make_card_row(String(card_id), count))

	if not owned_any:
		_cards_box.add_child(UI.label(
			"Belum ada kartu. Beli bibit atau pupuk untuk mendapatkannya.",
			11, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 190
		))


func _make_card_row(card_id: String, count: int) -> Control:
	var card: Dictionary = GameState.CARDS.get(card_id, {})

	var col := UI.vbox(4)
	var top := UI.hbox(6)

	var chip := ColorRect.new()
	chip.color = card.get("color", Color.WHITE)
	chip.custom_minimum_size = Vector2(12, 12)
	top.add_child(chip)

	var name_l := UI.label(String(card.get("name", card_id)), 11)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(name_l)

	top.add_child(UI.label("x%d" % count, 11, UI.GOLD))
	col.add_child(top)

	var equipped := GameState.equipped_card == card_id
	var btn := UI.button("Lepas" if equipped else "Pasang", 11, Vector2(0, 24))
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.set_meta(&"sfx", &"")  # bunyi card_equip / card_unequip di _on_equip
	btn.pressed.connect(_on_equip.bind(card_id))
	col.add_child(btn)

	return _wrap_row(col)


func _on_equip(card_id: String) -> void:
	if GameState.equipped_card == card_id:
		GameState.equip_card("")
		AudioManager.play_sfx(&"card_unequip")
		_show_toast("Kartu dilepas dari slot.")
	else:
		GameState.equip_card(card_id)
		AudioManager.play_sfx(&"card_equip")
		var card: Dictionary = GameState.CARDS.get(card_id, {})
		_show_toast("%s terpasang." % String(card.get("name", card_id)))
	_refresh_cards()


# ---------------------------------------------------------------- reveal --

func _show_reveal(card_id: String) -> void:
	var card: Dictionary = GameState.CARDS.get(card_id, {})
	AudioManager.play_sfx(&"card_get", 0.2)

	var dim := UI.dim(Color(0, 0, 0, 0.75))
	add_child(dim)

	var box := UI.panel_box(Vector2(380, 0))
	UI.center_control(box)
	add_child(box)

	var v := UI.vbox(10)
	box.add_child(v)
	v.add_child(UI.label("Kamu mendapat kartu!", 15, Color("bdf2a0"), HORIZONTAL_ALIGNMENT_CENTER))

	var chip_holder := Control.new()
	chip_holder.custom_minimum_size = Vector2(0, 46)
	v.add_child(chip_holder)
	var chip := Panel.new()
	var sb := UI.flat(card.get("color", Color.WHITE), 10)
	sb.set_content_margin_all(0)
	chip.add_theme_stylebox_override("panel", sb)
	chip.position = Vector2(172, 4)
	chip.size = Vector2(38, 38)
	chip_holder.add_child(chip)

	v.add_child(UI.label(
		String(card.get("name", card_id)), 19, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 330
	))
	v.add_child(UI.label(
		String(card.get("desc", "")), 13, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 320
	))
	v.add_child(UI.label(
		"Kartu tersimpan di koleksi.", 11, Color(0.85, 0.9, 0.82, 0.8),
		HORIZONTAL_ALIGNMENT_CENTER, 320
	))

	var close := UI.button("Simpan", 16, Vector2(150, 38))
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close_popup.bind(dim, box))
	v.add_child(close)


func _close_popup(a: CanvasItem, b: CanvasItem) -> void:
	a.queue_free()
	b.queue_free()


# ----------------------------------------------------------------- toast --

## Titik tengah vertikal pesan: ruang kosong antara judul (bawah ±y=32) dan
## panel (atas y=88).
const TOAST_CENTER_Y := 62.0
const TOAST_BG := Color(0.05, 0.1, 0.06, 0.96)
const TOAST_BORDER := Color("f2ead8")
const TOAST_HOLD := 2.0


## Pesan singkat di tengah atas (ruang kosong antara judul dan panel), pil
## gelap pekat + teks krem supaya jelas terbaca dan tidak menimpa bingkai panel.
func _build_toast() -> void:
	_toast = PanelContainer.new()
	var sb := UI.flat(TOAST_BG, 12)
	sb.border_color = TOAST_BORDER
	sb.set_border_width_all(2)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	_toast.add_theme_stylebox_override("panel", sb)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	add_child(_toast)
	_toast_label = UI.label("", 14, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.add_child(_toast_label)


## Satu pesan saja: pesan baru mengganti teksnya. Kalau pesan sudah tampil
## (mis. tombol Beli di-spam), pesan tetap penuh dan hanya waktu tampilnya
## yang diperpanjang, jadi tidak berkedip dan tidak menumpuk.
func _show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast.reset_size()
	_toast.position = Vector2(
		roundf((640.0 - _toast.size.x) / 2.0), roundf(TOAST_CENTER_Y - _toast.size.y / 2.0)
	)
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	var fade_in := 0.2 * (1.0 - _toast.modulate.a)
	if fade_in > 0.0:
		_toast_tween.tween_property(_toast, "modulate:a", 1.0, fade_in)
	_toast_tween.tween_interval(TOAST_HOLD)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)


## Goyang label koin (koin tidak cukup). Tween sebelumnya dihentikan dulu dan
## goyangan selalu relatif terhadap _coin_rest, lalu label dikembalikan tepat
## ke _coin_rest.
func _shake_coins() -> void:
	_stop_coin_shake()
	_coin_label.add_theme_color_override("font_color", Color("e8a9a9"))
	_coin_shake_tween = create_tween()
	for i in range(3):
		_coin_shake_tween.tween_property(_coin_label, "position", _coin_rest + Vector2(6, 0), 0.05)
		_coin_shake_tween.tween_property(_coin_label, "position", _coin_rest - Vector2(6, 0), 0.05)
	_coin_shake_tween.tween_callback(_stop_coin_shake)


## Hentikan goyangan (bila ada) dan kembalikan label tepat ke posisi istirahat.
func _stop_coin_shake() -> void:
	if _coin_shake_tween != null and _coin_shake_tween.is_valid():
		_coin_shake_tween.kill()
	_coin_shake_tween = null
	_coin_label.position = _coin_rest
	_coin_label.add_theme_color_override("font_color", UI.GOLD)
