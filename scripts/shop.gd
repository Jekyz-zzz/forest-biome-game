extends Control
## Toko hutan berupa kios. Barang di kios (node `Items/*` dengan script
## shop_item.gd) bisa diklik/ketuk: muncul popup kecil berisi info dan tombol
## Beli. Beli -> dapat kartu power-up acak. Koin kurang -> barang bergoyang +
## pesan. Batas beli tercapai -> barang redup + label "Habis".
## Koleksi kartu ada di panel kecil yang dibuka-tutup lewat tombol Kartu.

const ITEMS := [
	{
		"id": "meranti",
		"name": "Bibit Pohon",
		"price": 40,
		"desc": "Satu bibit untuk semua area hutan.",
	},
	{
		"id": "kompos",
		"name": "Pupuk Kompos",
		"price": 60,
		"desc": "Kesuburan +1. Perawatan ringan.",
	},
	{
		"id": "super",
		"name": "Super Pupuk",
		"price": 110,
		"desc": "Kesuburan +3. Pemulihan cepat.",
	},
]

## Layar desain 640x360.
const SCREEN := Rect2(0, 0, 640, 360)
const MARGIN := 8.0
## Latar gelap semi-transparan supaya teks terbaca di atas latar kios yang ramai
## (sama dengan kapsul koin HUD explore).
const DARK_BG := Color(0.03, 0.06, 0.04, 0.78)
const DARK_BORDER := Color(0.949, 0.918, 0.847, 0.55)
const SOFT_TEXT := Color(0.85, 0.9, 0.82, 0.9)
const NOTE_GREEN := Color("bdf2a0")

const HINT_MOUSE := "Klik barang untuk membeli"
const HINT_TOUCH := "Ketuk barang untuk membeli"
const GREEN_NOTE := "Beli 1 bibit dan 1 pupuk apa saja supaya peta mulai hijau!"
const NO_COINS_MSG := "Koin belum cukup. Selamatkan hutan dulu, ya!"

## HUD kanan atas: kapsul koin, tombol Kartu di bawahnya.
const COIN_TOP := 10.0
const CARDS_BUTTON_TOP := 46.0

## Popup barang: muncul di atas barang, ekor menunjuk ke barang.
const POPUP_WIDTH := 196.0
## Batas atas popup: di bawah pita pesan (toast, tengah y=TOAST_CENTER_Y),
## supaya pesan "Koin belum cukup" tidak tertutup popup.
const POPUP_MIN_TOP := 60.0
const POPUP_BG := Color(0.06, 0.12, 0.08, 0.96)
const POPUP_BORDER := Color("f2ead8")
## Jarak popup/label ke barang (ruang untuk ekor dan efek membesar).
const POPUP_GAP := 10.0
const TIP_GAP := 6.0
const TAIL_HALF := 7.0
const TAIL_LEN := 9.0
## Jeda sebelum kartu acak muncul, supaya lompatan barang terlihat dulu.
const REVEAL_DELAY := 0.35

## Panel koleksi kartu: di kanan kios, tidak menutupi barang.
const CARD_PANEL_RECT := Rect2(466, 80, 164, 272)

var _shop_items: Array[ShopItem] = []

var _back: Button
var _title: PanelContainer
var _coin_box: PanelContainer
var _coin_label: Label
## Posisi istirahat kapsul koin. Dicatat setelah layout (saat dibuat dan setiap
## kali teks koin berubah, karena kapsul melebar ke kiri), BUKAN di awal tiap
## goyangan: kalau diambil saat kapsul masih bergoyang, geseran menumpuk.
var _coin_rest := Vector2.ZERO
var _coin_shake_tween: Tween

var _cards_button: Button
var _cards_flash_tween: Tween
var _card_panel: PanelContainer
var _cards_box: VBoxContainer
var _equipped_label: Label

var _hint_panel: PanelContainer
var _hint_label: Label

var _tip: PanelContainer
var _tip_item: ShopItem
var _tip_name: Label
var _tip_coin: CoinIcon
var _tip_price: Label

var _popup: PanelContainer
var _popup_item: ShopItem
var _popup_name: Label
var _popup_desc: Label
var _popup_price: Label
var _popup_count: Label
var _popup_reason: Label
var _popup_buy: Button
var _popup_tail: Polygon2D
var _popup_tail_line: Line2D
var _popup_tween: Tween

## Sedang menunggu kartu acak muncul setelah beli (klik Beli diabaikan).
var _reveal_pending := false
var _reveal_open := false

var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_collect_items()
	_build_topbar()
	_build_hint()
	_build_card_panel()
	_build_tip()
	_build_popup()
	_build_toast()

	GameState.coins_changed.connect(_on_coins_changed)
	_refresh_items()
	_refresh_cards()
	_refresh_hint()


func _item_data(item_id: String) -> Dictionary:
	for item in ITEMS:
		if String(item["id"]) == item_id:
			return item
	return {}


func _collect_items() -> void:
	for node in find_children("*", "TextureRect", true, false):
		var item := node as ShopItem
		if item == null:
			continue
		if _item_data(item.item_id).is_empty():
			push_warning("shop: barang '%s' punya item_id tidak dikenal '%s'" % [item.name, item.item_id])
			continue
		_shop_items.append(item)
		item.clicked.connect(_on_item_clicked)
		item.hover_changed.connect(_on_item_hover)


## Panel/pil gelap semi-transparan untuk teks di atas latar.
func _dark_panel(radius := 8, pad_x := 8.0, pad_y := 4.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UI.flat(DARK_BG, radius)
	sb.border_color = DARK_BORDER
	sb.set_border_width_all(1)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	p.add_theme_stylebox_override("panel", sb)
	return p


## Tombol papan kayu (gaya theme yang sama) dengan margin atas/bawah kecil,
## untuk popup dan panel kartu yang sempit.
func _compact_button(text: String, font_size: int, min_size: Vector2, pad_x := 8.0) -> Button:
	var b := UI.button(text, font_size, min_size)
	var theme := load(UI.THEME_PATH) as Theme
	if theme == null:
		return b
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		if not theme.has_stylebox(state, &"Button"):
			continue
		var sb := theme.get_stylebox(state, &"Button").duplicate() as StyleBox
		sb.content_margin_top = 2.0
		sb.content_margin_bottom = 2.0
		sb.content_margin_left = pad_x
		sb.content_margin_right = pad_x
		b.add_theme_stylebox_override(state, sb)
	return b


# ----------------------------------------------------------------- topbar --

func _build_topbar() -> void:
	_back = UI.button("Kembali", 14, Vector2(90, 30))
	_back.position = Vector2(10, 10)
	_back.pressed.connect(_on_back)
	add_child(_back)

	# Judul kecil di langit, di atas atap kios.
	_title = _dark_panel(10, 12.0, 0.0)
	var title := UI.title("Toko Hutan", 18)
	title.add_theme_constant_override("outline_size", 4)
	_title.add_child(title)
	add_child(_title)
	_title.reset_size()
	_title.position = Vector2(roundf((SCREEN.size.x - _title.size.x) / 2.0), 3)

	# Kapsul koin ditambatkan ke pojok kanan atas (margin 10) dan melebar ke kiri
	# sesuai panjang angka, jadi koin sebesar apa pun tetap terlihat utuh.
	_coin_box = _dark_panel(15, 6.0, 0.0)
	(_coin_box.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 12.0
	_coin_box.custom_minimum_size = Vector2(0, 30)
	var row := UI.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin_box.add_child(row)
	var icon := CoinIcon.new()
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	_coin_label = UI.label("%d" % GameState.coins, 16, UI.GOLD)
	_coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coin_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_coin_label)
	add_child(_coin_box)
	_anchor_top_right(_coin_box, COIN_TOP)
	_remember_coin_rest()
	# Catat sekali lagi setelah layout pertama selesai (ukuran font dari theme).
	_remember_coin_rest.call_deferred()

	# Tombol Kartu di bawah kapsul koin: membuka/menutup panel koleksi kartu.
	_cards_button = UI.button("Kartu", 13, Vector2(90, 26))
	_cards_button.pressed.connect(_toggle_card_panel)
	add_child(_cards_button)
	_anchor_top_right(_cards_button, CARDS_BUTTON_TOP)


## Tambatkan ke pojok kanan atas (margin 10), melebar ke kiri sesuai isi.
## Dihitung langsung dari ukuran minimum saat ini, jadi aman dipanggil lagi
## setiap kali teks berubah.
func _anchor_top_right(c: Control, top: float) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	c.offset_right = -10
	c.offset_top = top


func _on_coins_changed(total: int) -> void:
	_stop_coin_shake()
	_coin_label.text = "%d" % total
	# Tambatkan ulang SEKARANG (lebar kapsul ikut angka baru), lalu catat posisi
	# istirahatnya. Jangan menunggu layout tertunda: ukuran kapsul baru diterapkan
	# satu langkah lebih lambat (lewat container), sehingga posisi yang dicatat
	# bisa basi dan kapsul keluar dari tepi kanan layar.
	_anchor_top_right(_coin_box, COIN_TOP)
	_remember_coin_rest()


func _remember_coin_rest() -> void:
	_coin_rest = _coin_box.position


func _on_back() -> void:
	GameState.change_scene("res://scenes/map.tscn")


# ------------------------------------------------------------- petunjuk --

## Pita petunjuk di kiri bawah (kompos menempati tengah bawah sampai tepi layar).
func _build_hint() -> void:
	_hint_panel = _dark_panel(8, 8.0, 4.0)
	var v := UI.vbox(1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_child(v)
	_hint_label = UI.label(HINT_MOUSE, 12, UI.CREAM)
	v.add_child(_hint_label)
	v.add_child(UI.label(GREEN_NOTE, 10, NOTE_GREEN, HORIZONTAL_ALIGNMENT_LEFT, 166))
	add_child(_hint_panel)
	_place_hint()


func _place_hint() -> void:
	_hint_panel.reset_size()
	_hint_panel.position = Vector2(MARGIN, SCREEN.end.y - MARGIN - _hint_panel.size.y)


func _refresh_hint() -> void:
	_hint_label.text = HINT_TOUCH if SpeechBubble.touch_mode else HINT_MOUSE
	_place_hint()


# ------------------------------------------------------------------ input --

func _input(event: InputEvent) -> void:
	if not SpeechBubble.note_input(event):
		return
	_refresh_hint()
	if SpeechBubble.touch_mode:
		# Pindah ke sentuhan: hapus sisa efek sorot mouse.
		for item in _shop_items:
			item.set_hovered(false)
		_hide_tip()


## Klik di area kosong (tidak mengenai barang, popup, atau tombol) menutup popup.
func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_close_item_popup()


func _unhandled_input(event: InputEvent) -> void:
	if _reveal_open or not event.is_action_pressed(&"ui_cancel"):
		return
	if _popup.visible:
		_close_item_popup()
		get_viewport().set_input_as_handled()
	elif _card_panel.visible:
		_set_card_panel(false)
		get_viewport().set_input_as_handled()


# ----------------------------------------------------------------- barang --

func _refresh_items() -> void:
	for item in _shop_items:
		item.set_sold_out(
			GameState.purchase_count(item.item_id) >= GameState.purchase_max(item.item_id)
		)
	_refresh_popup()
	if _tip.visible and _tip_item != null:
		_show_tip(_tip_item)


func _on_item_clicked(item: ShopItem) -> void:
	AudioManager.play_sfx(AudioManager.DEFAULT_BUTTON_SFX)
	_open_item_popup(item)


func _on_item_hover(item: ShopItem, on: bool) -> void:
	if on:
		_show_tip(item)
	elif _tip_item == item:
		_hide_tip()


## Kotak barang lain + HUD + panel yang terbuka: tidak boleh tertutup
## label/popup. `with_popup`: popup barang ikut dihindari (untuk label sorot).
func _blocked_rects(except: ShopItem, with_popup := false) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for item in _shop_items:
		if item != except:
			out.append(item.rest_rect())
	for c: Control in [_back, _title, _coin_box, _cards_button, _hint_panel]:
		out.append(c.get_global_rect())
	if _card_panel.visible:
		out.append(_card_panel.get_global_rect())
	if with_popup and _popup.visible:
		out.append(_popup.get_global_rect())
	return out


## Cari tempat kotak berukuran `box` di atas `target`: mulai dari tengah, lalu
## digeser kiri/kanan sampai tidak menutupi kotak di `blocked`. Titik tengah
## barang harus tetap bisa ditunjuk dari kotak (minimal `pad` dari tepinya).
## Kalau tidak ada tempat di atas, kotak ditaruh di bawah barang. `min_top`:
## batas atas kotak (popup tidak boleh naik ke pita pesan).
func _place_box(
	box: Vector2, target: Rect2, gap: float, blocked: Array[Rect2], pad: float, min_top := MARGIN
) -> Rect2:
	var cx := target.get_center().x
	var area := SCREEN.grow(-MARGIN)
	for y in [target.position.y - gap - box.y, target.end.y + gap]:
		if y < maxf(area.position.y, min_top) or y + box.y > area.end.y:
			continue
		for i in 41:
			var dx := ceilf(i / 2.0) * 10.0 * (-1.0 if i % 2 == 1 else 1.0)
			var x := clampf(cx - box.x / 2.0 + dx, area.position.x, area.end.x - box.x)
			var r := Rect2(Vector2(x, y).round(), box)
			var point_x := clampf(cx, r.position.x + pad, r.end.x - pad)
			if point_x < target.position.x + 4.0 or point_x > target.end.x - 4.0:
				continue
			var free := true
			for b in blocked:
				if r.intersects(b):
					free = false
					break
			if free:
				return r
	# Cadangan: di atas barang, dijepit ke layar.
	var fx := clampf(cx - box.x / 2.0, area.position.x, area.end.x - box.x)
	var fy := clampf(target.position.y - gap - box.y, area.position.y, area.end.y - box.y)
	return Rect2(Vector2(fx, fy).round(), box)


# ------------------------------------------------------------- label sorot --

## Label kecil nama + harga di atas barang yang disorot mouse.
func _build_tip() -> void:
	_tip = _dark_panel(8, 7.0, 1.0)
	var row := UI.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_child(row)
	_tip_name = UI.label("", 11, UI.CREAM)
	row.add_child(_tip_name)
	_tip_coin = CoinIcon.new()
	_tip_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_tip_coin)
	_tip_price = UI.label("", 11, UI.GOLD)
	row.add_child(_tip_price)
	_tip.visible = false
	add_child(_tip)
	_tip_coin.custom_minimum_size = Vector2(12, 12)  # setelah _ready CoinIcon (20x20)


func _show_tip(item: ShopItem) -> void:
	if item == _popup_item and _popup.visible:
		return  # info lengkap sudah ada di popup
	var data := _item_data(item.item_id)
	_tip_item = item
	_tip_name.text = String(data["name"])
	_tip_coin.visible = not item.sold_out
	if item.sold_out:
		_tip_price.text = "Habis"
		_tip_price.add_theme_color_override("font_color", UI.RED)
	else:
		_tip_price.text = "%d koin" % int(data["price"])
		_tip_price.add_theme_color_override("font_color", UI.GOLD)
	_tip.reset_size()
	var r := _place_box(_tip.size, item.rest_rect(), TIP_GAP, _blocked_rects(item, true), 12.0)
	_tip.position = r.position
	_tip.visible = true


func _hide_tip() -> void:
	_tip.visible = false
	_tip_item = null


# ------------------------------------------------------------ popup barang --

func _build_popup() -> void:
	_popup = PanelContainer.new()
	var sb := UI.flat(POPUP_BG, 10)
	sb.border_color = POPUP_BORDER
	sb.set_border_width_all(2)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 7.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 7.0
	_popup.add_theme_stylebox_override("panel", sb)
	_popup.custom_minimum_size = Vector2(POPUP_WIDTH, 0)

	var v := UI.vbox(3)
	_popup.add_child(v)

	var head := UI.hbox(4)
	v.add_child(head)
	_popup_name = UI.label("", 15, NOTE_GREEN)
	_popup_name.theme_type_variation = &"TitleLabel"
	_popup_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_popup_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_popup_name)
	var close := _compact_button("X", 11, Vector2(22, 20), 6.0)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close_item_popup)
	head.add_child(close)

	_popup_desc = UI.label("", 11, SOFT_TEXT, HORIZONTAL_ALIGNMENT_LEFT, int(POPUP_WIDTH - 18))
	v.add_child(_popup_desc)

	var info := UI.hbox(4)
	v.add_child(info)
	var coin := CoinIcon.new()
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(coin)
	_popup_price = UI.label("", 13, UI.GOLD)
	_popup_price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.add_child(_popup_price)
	_popup_count = UI.label("", 10, SOFT_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_popup_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_popup_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.add_child(_popup_count)

	_popup_reason = UI.label(
		"Batas beli sudah tercapai.", 10, UI.RED, HORIZONTAL_ALIGNMENT_LEFT, int(POPUP_WIDTH - 18)
	)
	v.add_child(_popup_reason)

	_popup_buy = _compact_button("Beli", 14, Vector2(0, 24))
	_popup_buy.set_meta(&"sfx", &"")  # bunyi buy / buy_fail diputar di _on_buy
	_popup_buy.pressed.connect(_on_buy_pressed)
	v.add_child(_popup_buy)

	# Ekor segitiga menunjuk barang (Node2D: tidak ditata oleh container).
	_popup_tail = Polygon2D.new()
	_popup_tail.color = POPUP_BG
	_popup.add_child(_popup_tail)
	_popup_tail_line = Line2D.new()
	_popup_tail_line.width = 2.0
	_popup_tail_line.default_color = POPUP_BORDER
	_popup.add_child(_popup_tail_line)

	_popup.visible = false
	add_child(_popup)
	coin.custom_minimum_size = Vector2(14, 14)  # setelah _ready CoinIcon (20x20)


func _open_item_popup(item: ShopItem) -> void:
	_set_card_panel(false)
	if _popup_item != null and _popup_item != item:
		_popup_item.set_selected(false)
	var was_open := _popup.visible and _popup_item == item
	_popup_item = item
	item.set_selected(true)
	_hide_tip()
	_popup.visible = true
	_refresh_popup()
	if was_open:
		return
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
	_popup.modulate.a = 0.0
	_popup.scale = Vector2(0.92, 0.92)
	_popup_tween = create_tween().set_parallel()
	_popup_tween.tween_property(_popup, "modulate:a", 1.0, 0.12)
	_popup_tween.tween_property(_popup, "scale", Vector2.ONE, 0.14) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_item_popup() -> void:
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
	_popup.visible = false
	_popup.modulate.a = 1.0
	_popup.scale = Vector2.ONE
	if _popup_item != null:
		_popup_item.set_selected(false)
		if _popup_item.is_hovered():
			_show_tip(_popup_item)
	_popup_item = null


func _refresh_popup() -> void:
	if _popup_item == null or not _popup.visible:
		return
	var data := _item_data(_popup_item.item_id)
	var bought := GameState.purchase_count(_popup_item.item_id)
	var max_count := GameState.purchase_max(_popup_item.item_id)
	var full := bought >= max_count
	_popup_name.text = String(data["name"])
	_popup_desc.text = String(data["desc"])
	_popup_price.text = "%d koin" % int(data["price"])
	_popup_count.text = "Dibeli %d dari %d" % [bought, max_count]
	_popup_count.add_theme_color_override("font_color", UI.GOLD if full else SOFT_TEXT)
	_popup_reason.visible = full
	_popup_buy.text = "Habis" if full else "Beli"
	_popup_buy.disabled = full
	_popup.reset_size()
	_place_popup()


func _place_popup() -> void:
	var target := _popup_item.rest_rect()
	var r := _place_box(
		_popup.size, target, POPUP_GAP, _blocked_rects(_popup_item), TAIL_HALF + 12.0,
		POPUP_MIN_TOP
	)
	_popup.position = r.position
	# Ekor dari tepi popup ke arah barang.
	var tip_x := clampf(target.get_center().x, r.position.x + TAIL_HALF + 12.0, r.end.x - TAIL_HALF - 12.0)
	var lx := tip_x - r.position.x
	var above := r.end.y <= target.position.y
	var base_y := r.size.y - 2.0 if above else 2.0
	var tip_y := r.size.y + TAIL_LEN - 2.0 if above else -TAIL_LEN + 2.0
	_popup_tail.polygon = PackedVector2Array([
		Vector2(lx - TAIL_HALF, base_y), Vector2(lx + TAIL_HALF, base_y), Vector2(lx, tip_y),
	])
	_popup_tail_line.points = PackedVector2Array([
		Vector2(lx - TAIL_HALF, base_y), Vector2(lx, tip_y), Vector2(lx + TAIL_HALF, base_y),
	])
	_popup.pivot_offset = Vector2(lx, tip_y)


## Ujung ekor popup dalam koordinat layar (untuk tes tata letak).
func popup_tail_tip() -> Vector2:
	if _popup_tail.polygon.size() < 3:
		return Vector2.ZERO
	return _popup.global_position + _popup_tail.polygon[2]


# ------------------------------------------------------------------- beli --

func _on_buy_pressed() -> void:
	if _popup_item == null or _reveal_pending or _reveal_open:
		return
	_on_buy(_item_data(_popup_item.item_id), _popup_item)


func _on_buy(item: Dictionary, node: ShopItem) -> void:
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
		_show_toast(NO_COINS_MSG)
		_shake_coins()
		node.shake()
		return

	# Catat bibit/pupuk supaya peta makin hijau. Kalau gagal, kembalikan koin.
	if not GameState.record_purchase(item_id):
		GameState.add_coins(price)
		AudioManager.play_sfx(&"buy_fail")
		_show_toast("Batas pembelian sudah penuh.")
		_refresh_items()
		return

	AudioManager.play_sfx(&"buy")
	_hide_toast()  # pesan lama (mis. "Koin belum cukup") tidak berlaku lagi
	node.hop()
	_refresh_items()
	var card_id := GameState.random_card_id()
	GameState.add_card(card_id)
	_refresh_cards()
	# Kartu muncul sesudah lompatan barang. Tween milik node ini ikut berhenti
	# kalau toko ditutup lebih dulu.
	_reveal_pending = true
	var t := create_tween()
	t.tween_interval(REVEAL_DELAY)
	t.tween_callback(_show_reveal.bind(card_id))


# --------------------------------------------------------------- koleksi --

func _build_card_panel() -> void:
	_card_panel = UI.panel_box(CARD_PANEL_RECT.size)
	var sb := _card_panel.get_theme_stylebox("panel") as StyleBoxFlat
	sb.set_content_margin_all(8)
	sb.set_border_width_all(2)
	_card_panel.position = CARD_PANEL_RECT.position
	_card_panel.size = CARD_PANEL_RECT.size

	var v := UI.vbox(4)
	_card_panel.add_child(v)

	var head := UI.hbox(4)
	v.add_child(head)
	var title := UI.label("Koleksi Kartu", 14, NOTE_GREEN)
	title.theme_type_variation = &"TitleLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(title)
	var close := _compact_button("X", 11, Vector2(22, 20), 6.0)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_set_card_panel.bind(false))
	head.add_child(close)

	_equipped_label = UI.label("", 10, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 140)
	v.add_child(_equipped_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_cards_box = UI.vbox(5)
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_cards_box)

	_card_panel.visible = false
	add_child(_card_panel)


func _toggle_card_panel() -> void:
	_set_card_panel(not _card_panel.visible)


func _set_card_panel(open: bool) -> void:
	if open:
		_close_item_popup()
	_card_panel.visible = open


func _wrap_row(content: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UI.flat(Color(1, 1, 1, 0.06), 8)
	sb.set_content_margin_all(5)
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(content)
	return p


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

	var total := 0
	for card_id in GameState.CARDS:
		var count := int(GameState.owned_cards.get(card_id, 0))
		if count <= 0:
			continue
		total += count
		_cards_box.add_child(_make_card_row(String(card_id), count))

	if total == 0:
		_cards_box.add_child(UI.label(
			"Belum ada kartu. Beli bibit atau pupuk untuk mendapatkannya.",
			10, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 138
		))
	_cards_button.text = "Kartu (%d)" % total if total > 0 else "Kartu"
	_anchor_top_right(_cards_button, CARDS_BUTTON_TOP)  # lebar ikut teks baru


func _card_texture(card_id: String) -> Texture2D:
	var card: Dictionary = GameState.CARDS.get(card_id, {})
	var path := String(card.get("image", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _make_card_row(card_id: String, count: int) -> Control:
	var card: Dictionary = GameState.CARDS.get(card_id, {})

	var col := UI.vbox(3)
	var top := UI.hbox(5)

	var tex := _card_texture(card_id)
	if tex != null:
		var thumb := TextureRect.new()
		thumb.texture = tex
		thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.custom_minimum_size = Vector2(34, 46)
		thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(thumb)
	else:
		var chip := ColorRect.new()
		chip.color = card.get("color", Color.WHITE)
		chip.custom_minimum_size = Vector2(10, 10)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(chip)

	var name_l := UI.label(String(card.get("name", card_id)), 10)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(name_l)

	top.add_child(UI.label("x%d" % count, 10, UI.GOLD))
	col.add_child(top)

	var equipped := GameState.equipped_card == card_id
	var btn := _compact_button("Lepas" if equipped else "Pasang", 11, Vector2(0, 20))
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


## Tombol Kartu berkedip sebentar: kartu baru masuk ke koleksi di sini.
func _flash_cards_button() -> void:
	if _cards_flash_tween != null and _cards_flash_tween.is_valid():
		_cards_flash_tween.kill()
	_cards_button.modulate = Color.WHITE
	_cards_flash_tween = create_tween()
	for i in 2:
		_cards_flash_tween.tween_property(_cards_button, "modulate", Color(1.4, 1.3, 0.75), 0.15)
		_cards_flash_tween.tween_property(_cards_button, "modulate", Color.WHITE, 0.2)


# ---------------------------------------------------------------- reveal --

func _show_reveal(card_id: String) -> void:
	_reveal_pending = false
	_reveal_open = true
	_hide_tip()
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

	var tex := _card_texture(card_id)
	var reveal_art: TextureRect = null
	if tex != null:
		var art := TextureRect.new()
		art.texture = tex
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# Kartu 3:4. Ukuran kecil supaya popup + tombol Simpan muat di layar
		# 360 px; _fit_reveal() mengecilkan lagi bila masih kelebihan.
		art.custom_minimum_size = REVEAL_ART_SIZE
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(art)
		reveal_art = art
	else:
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
	close.pressed.connect(_close_reveal.bind(dim, box))
	v.add_child(close)
	if reveal_art != null:
		_fit_reveal.call_deferred(box, reveal_art)


## Ukuran gambar kartu di popup hadiah (rasio 3:4 sama dengan gambar kartu).
const REVEAL_ART_SIZE := Vector2(96, 128)
## Sisa jarak minimum popup hadiah ke tepi atas/bawah layar.
const REVEAL_SCREEN_MARGIN := 16.0

## Pengaman: bila popup hadiah lebih tinggi dari layar, gambar kartu
## dikecilkan (tetap 3:4) sebesar kelebihannya, supaya tombol Simpan selalu
## terlihat.
func _fit_reveal(box: Control, art: TextureRect) -> void:
	if not is_instance_valid(box) or not is_instance_valid(art):
		return
	var limit := get_viewport_rect().size.y - REVEAL_SCREEN_MARGIN * 2.0
	var over := box.get_combined_minimum_size().y - limit
	if over <= 0.0:
		return
	var h := maxf(art.custom_minimum_size.y - over, 48.0)
	art.custom_minimum_size = Vector2(h * 0.75, h)
	box.reset_size()
	UI.center_control(box)


func _close_reveal(a: CanvasItem, b: CanvasItem) -> void:
	a.queue_free()
	b.queue_free()
	_reveal_open = false
	_flash_cards_button()


# ----------------------------------------------------------------- toast --

## Titik tengah vertikal pesan: di bawah judul (bawah ±y=29), di atas popup
## barang (atas ±y=63).
const TOAST_CENTER_Y := 46.0
const TOAST_BG := Color(0.05, 0.1, 0.06, 0.96)
const TOAST_BORDER := Color("f2ead8")
const TOAST_HOLD := 2.0


## Pesan singkat di tengah atas, pil gelap pekat + teks krem supaya jelas
## terbaca di atas latar kios.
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
		roundf((SCREEN.size.x - _toast.size.x) / 2.0), roundf(TOAST_CENTER_Y - _toast.size.y / 2.0)
	)
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	var fade_in := 0.2 * (1.0 - _toast.modulate.a)
	if fade_in > 0.0:
		_toast_tween.tween_property(_toast, "modulate:a", 1.0, fade_in)
	_toast_tween.tween_interval(TOAST_HOLD)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)


func _hide_toast() -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.modulate.a = 0.0


## Goyang kapsul koin (koin tidak cukup). Tween sebelumnya dihentikan dulu dan
## goyangan selalu relatif terhadap _coin_rest, lalu kapsul dikembalikan tepat
## ke _coin_rest.
func _shake_coins() -> void:
	_stop_coin_shake()
	_coin_label.add_theme_color_override("font_color", UI.RED)
	_coin_shake_tween = create_tween()
	for i in range(3):
		_coin_shake_tween.tween_property(_coin_box, "position", _coin_rest + Vector2(6, 0), 0.05)
		_coin_shake_tween.tween_property(_coin_box, "position", _coin_rest - Vector2(6, 0), 0.05)
	_coin_shake_tween.tween_callback(_stop_coin_shake)


## Hentikan goyangan (bila ada) dan kembalikan kapsul tepat ke posisi istirahat.
func _stop_coin_shake() -> void:
	if _coin_shake_tween != null and _coin_shake_tween.is_valid():
		_coin_shake_tween.kill()
	_coin_shake_tween = null
	_coin_box.position = _coin_rest
	_coin_label.add_theme_color_override("font_color", UI.GOLD)
