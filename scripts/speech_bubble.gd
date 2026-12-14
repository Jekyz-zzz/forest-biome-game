class_name SpeechBubble
extends Control
## Gelembung bicara info objek di explore. Menempel di atas objek dengan ekor
## yang menunjuk ke objek (teks dialog ditulis sebagai objek yang berbicara).
##
## Susunan seperti kotak dialog RPG: kiri gambar objek, kanan nama objek
## (font judul, Hey Comic) dan teks penjelasan (font teks, ZT Nature) maksimal MAX_LINES baris per
## halaman. Teks muncul bertahap (efek mengetik). Kalau voice over objek sedang
## diputar, kecepatan mengetik dan pergantian halaman mengikuti voice; kalau
## tidak (sudah pernah didengar atau Efek Suara dimatikan), halaman hanya
## berganti saat pemain klik/tap gelembung atau menekan Enter/E (lewat advance()).
##
## Dipakai explore.gd:
##   bubble.open(nama, teks, gambar, voice_id, voice_diputar)
##   bubble.point_at(titik_layar)   # tiap frame, ujung ekor = titik atas objek
##   bubble.advance()               # Enter/E; klik/tap ditangani sendiri
##   bubble.close()

## Ikon suara ditekan: explore memutar ulang voice lalu memanggil restart_voice().
signal replay_requested

const WIDTH := 392.0
const PAD := 10.0
const PORTRAIT_SIZE := 56.0
const GAP := 10.0
const TEXT_W := WIDTH - PAD * 2.0 - PORTRAIT_SIZE - GAP
const BORDER := 3
const RADIUS := 10
const TITLE_SIZE := 16
## Sama dengan teks soal kuis (quiz.gd). Jangan lebih kecil.
const TEXT_SIZE := 15
const PAGE_SIZE := 11
## Petunjuk tombol ("[E] Lewati" / "[E] Lanjut"): lebih kecil dari teks utama,
## tidak lebih kecil dari teks kecil layar hasil (10 px, result_board.gd).
const HINT_SIZE := 11
## Baris tutorial pertama kali: sedikit lebih besar dan menonjol.
const TUTORIAL_SIZE := 12
## Tinggi baris bawah (nomor halaman + petunjuk), tetap untuk semua keadaan
## supaya gelembung tidak berubah ukuran.
const FOOTER_H := 20.0
const MAX_LINES := 3

const TAIL_HALF_W := 9.0
const TAIL_LEN := 14.0
const TAIL_MIN_LEN := 10.0
## Seberapa jauh ujung ekor boleh miring dari pangkalnya (objek di luar
## jangkauan pangkal ekor, mis. sangat dekat tepi layar).
const TAIL_MAX_TILT := 24.0

const SCREEN_W := 640.0
const SCREEN_H := 360.0
const SCREEN_MARGIN := 8.0

## Ketikan satu halaman selesai pada pecahan ini dari durasi voice halaman itu
## (sedikit lebih cepat dari suara supaya teks tidak tertinggal).
const TYPE_LEAD := 0.85
## Kecepatan mengetik (huruf/detik) bila objek tidak punya file voice.
const DEFAULT_CPS := 13.0
## Saat pemain melompat ke halaman berikutnya selagi voice berjalan:
## true = voice dilompatkan ke perkiraan awal halaman itu (proporsi huruf),
## false = voice dihentikan, halaman berikutnya lewat Enter/E/klik.
## false dipilih karena hasil cek gelombang suara (2026-12-10): perkiraan
## proporsi huruf jatuh di awal kata (harimau, akasia) atau di ekor kata
## sebelumnya (rumput gajah), bukan di jeda antarkalimat.
const SEEK_VOICE_ON_SKIP := false
## Periode kedip pelan petunjuk "Lanjut" (detik per siklus).
const HINT_PULSE := 1.2
## Titik terendah denyut "Lanjut" (alpha), supaya tetap jelas terbaca.
const HINT_PULSE_MIN := 0.8

const HINT_SKIP := "Lewati"
const HINT_NEXT := "Lanjut"
const HINT_SKIP_TOUCH := "Ketuk untuk lewati"
const HINT_NEXT_TOUCH := "Ketuk untuk lanjut"
const TUTORIAL_TEXT := "Tekan E atau klik gelembung untuk lanjut"
## Versi sentuh menyebut tombol "Lanjut" di kanan bawah (scripts/touch_controls.gd).
const TUTORIAL_TEXT_TOUCH := "Ketuk gelembung atau tombol Lanjut"

const SPEAKER_ICON_PATH := "res://assets/ui/buttons/btn_speaker.png"
const SPEAKER_ICON_SIZE := 16.0

## Warna tema kayu/krem (sama dengan tombol papan kayu dan papan hasil).
const BG := Color("f6e7c1")
const BORDER_COLOR := Color(0.4314, 0.2706, 0.1255, 1)
const TEXT_COLOR := Color(0.2902, 0.1647, 0.0627, 1)
const NOTE_COLOR := Color("8a5a2b")
const PORTRAIT_BG := Color(0.8627, 0.7216, 0.4667, 1)
const KEYCAP_BG := Color("ead39c")
const TUTORIAL_TEXT_COLOR := Color("fbf1d6")

## Cara input terakhir: true = sentuhan (teks "Ketuk ..."), false = keyboard/
## mouse (ikon [E]). Nilai awal sebelum ada input: ada layar sentuh atau tidak.
## Static supaya tetap diingat antar-scene.
static var touch_mode := DisplayServer.is_touchscreen_available()
## Waktu (ms) sentuhan terakhir. Klik mouse "asli" yang datang tidak lama
## sesudahnya diabaikan: sebagian browser HP mengirim klik tiruan setelah tap,
## yang kalau dihitung akan menyembunyikan tombol sentuh.
static var _last_touch_ms := -100000
const MOUSE_AFTER_TOUCH_MS := 800

## Batas atas gelembung (di bawah baris HUD). Diisi explore.gd.
var min_top := 44.0

var _sb: StyleBoxFlat
var _content: HBoxContainer
var _portrait_tex: TextureRect
var _portrait_letter: Label
var _title: Label
var _text: Label
var _speaker: TextureButton
var _footer: HBoxContainer
var _page_label: Label
var _hint: HBoxContainer
var _keycap: PanelContainer
var _hint_label: Label
var _arrow: Control
var _tutorial: PanelContainer
var _tutorial_label: Label

var _pages := PackedStringArray()
## Awal tiap halaman sebagai pecahan 0..1 dari seluruh teks (proporsi huruf),
## dipakai untuk memetakan halaman ke posisi voice over.
var _page_starts := PackedFloat32Array()
var _page := 0
var _page_len := 0
var _shown := 0.0
var _cps := DEFAULT_CPS
var _voice_id := &""
var _voice_len := 0.0
var _voice_driven := false
var _is_open := false
var _tween: Tween
var _tip := Vector2(WIDTH * 0.5, 0.0)
var _blink_t := 0.0
## Menu Jeda terbuka: ketikan, kedip, dan pengikut voice berhenti.
var _paused := false
var _tutorial_on := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	size = Vector2(WIDTH, 0)

	_sb = StyleBoxFlat.new()
	_sb.bg_color = BG
	_sb.border_color = BORDER_COLOR
	_sb.set_border_width_all(BORDER)
	_sb.set_corner_radius_all(RADIUS)
	_sb.shadow_color = Color(0, 0, 0, 0.28)
	_sb.shadow_size = 4
	_sb.shadow_offset = Vector2(0, 2)

	_content = HBoxContainer.new()
	_content.add_theme_constant_override("separation", int(GAP))
	_content.position = Vector2(PAD, PAD)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)

	_content.add_child(_build_portrait())

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(col)

	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"  # font judul (label pendek)
	_title.add_theme_font_size_override("font_size", TITLE_SIZE)
	_title.add_theme_color_override("font_color", TEXT_COLOR)
	_title.clip_text = true
	_title.custom_minimum_size = Vector2(TEXT_W - SPEAKER_ICON_SIZE - 4.0, 0)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_title)
	_build_speaker()

	_text = Label.new()  # font biasa dari theme (teks panjang)
	_text.add_theme_font_size_override("font_size", TEXT_SIZE)
	_text.add_theme_color_override("font_color", TEXT_COLOR)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.max_lines_visible = MAX_LINES
	# Huruf disembunyikan setelah teks disusun, jadi kata tidak melompat
	# ke baris lain saat efek mengetik berjalan.
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_text)
	_text.custom_minimum_size = Vector2(TEXT_W, _lines_height(MAX_LINES))

	_build_footer(col)


## Baris bawah: nomor halaman di kiri, petunjuk tombol atau tutorial di kanan.
func _build_footer(col: VBoxContainer) -> void:
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 4)
	_footer.custom_minimum_size = Vector2(0, FOOTER_H)
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_footer)

	_page_label = Label.new()
	_page_label.add_theme_font_size_override("font_size", PAGE_SIZE)
	_page_label.add_theme_color_override("font_color", NOTE_COLOR)
	_page_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_page_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.add_child(_page_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.add_child(spacer)

	# Petunjuk: [E] + teks (+ ▶ untuk lanjut).
	_hint = HBoxContainer.new()
	_hint.add_theme_constant_override("separation", 4)
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.add_child(_hint)

	_keycap = PanelContainer.new()
	var key_sb := StyleBoxFlat.new()
	key_sb.bg_color = KEYCAP_BG
	key_sb.border_color = BORDER_COLOR
	key_sb.set_border_width_all(1)
	key_sb.border_width_bottom = 2  # kesan tombol timbul
	key_sb.set_corner_radius_all(3)
	key_sb.content_margin_left = 4.0
	key_sb.content_margin_right = 4.0
	key_sb.content_margin_top = 0.0
	key_sb.content_margin_bottom = 0.0
	_keycap.add_theme_stylebox_override("panel", key_sb)
	_keycap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_child(_keycap)
	var key_l := Label.new()
	key_l.text = "E"
	key_l.add_theme_font_size_override("font_size", HINT_SIZE - 1)
	key_l.add_theme_color_override("font_color", TEXT_COLOR)
	key_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keycap.add_child(key_l)

	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", HINT_SIZE)
	_hint_label.add_theme_color_override("font_color", NOTE_COLOR)
	_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_child(_hint_label)

	_arrow = Control.new()
	_arrow.custom_minimum_size = Vector2(7, 9)
	_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.draw.connect(_draw_arrow)
	_hint.add_child(_arrow)

	# Tutorial sekali: pil kayu gelap, teks krem.
	_tutorial = PanelContainer.new()
	var tut_sb := StyleBoxFlat.new()
	tut_sb.bg_color = BORDER_COLOR
	tut_sb.set_corner_radius_all(9)
	tut_sb.content_margin_left = 8.0
	tut_sb.content_margin_right = 8.0
	tut_sb.content_margin_top = 1.0
	tut_sb.content_margin_bottom = 1.0
	_tutorial.add_theme_stylebox_override("panel", tut_sb)
	_tutorial.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tutorial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.add_child(_tutorial)
	_tutorial_label = Label.new()
	_tutorial_label.add_theme_font_size_override("font_size", TUTORIAL_SIZE)
	_tutorial_label.add_theme_color_override("font_color", TUTORIAL_TEXT_COLOR)
	_tutorial_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial.add_child(_tutorial_label)
	_tutorial.visible = false


func _build_portrait() -> Control:
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PORTRAIT_BG
	sb.border_color = BORDER_COLOR
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", sb)
	frame.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_portrait_tex = TextureRect.new()
	_portrait_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_portrait_tex)

	# Placeholder bila objek belum punya sprite: huruf awal nama objek.
	_portrait_letter = Label.new()
	_portrait_letter.theme_type_variation = &"TitleLabel"
	_portrait_letter.add_theme_font_size_override("font_size", 28)
	_portrait_letter.add_theme_color_override("font_color", TEXT_COLOR)
	_portrait_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_portrait_letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_portrait_letter)
	return frame


## Ikon suara ditempel di kanan atas baris judul (tidak mengubah susunan).
func _build_speaker() -> void:
	_speaker = TextureButton.new()
	_speaker.texture_normal = load(SPEAKER_ICON_PATH) as Texture2D
	_speaker.ignore_texture_size = true
	_speaker.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_speaker.custom_minimum_size = Vector2(SPEAKER_ICON_SIZE, SPEAKER_ICON_SIZE)
	_speaker.size = Vector2(SPEAKER_ICON_SIZE, SPEAKER_ICON_SIZE)
	_speaker.position = Vector2(TEXT_W - SPEAKER_ICON_SIZE, 1.0)
	_speaker.tooltip_text = "Dengarkan lagi"
	_speaker.set_meta(&"sfx", &"")  # tanpa bunyi klik, langsung voice over
	_speaker.pressed.connect(func() -> void: replay_requested.emit())
	UI.ensure_touch_hit(_speaker)
	# Anak dari kolom teks, tapi diposisikan manual (bukan bagian VBox).
	_title.add_child(_speaker)


# ------------------------------------------------------------------ publik --

## Tampilkan gelembung untuk satu objek. voice_playing = voice over objek ini
## baru saja mulai diputar (bukan karena sudah pernah didengar).
func open(title: String, text: String, texture: Texture2D, voice_id: StringName, voice_playing: bool) -> void:
	_title.text = title
	_portrait_tex.texture = texture
	_portrait_tex.visible = texture != null
	_portrait_letter.visible = texture == null
	_portrait_letter.text = title.substr(0, 1).to_upper()

	_voice_id = voice_id
	_voice_len = AudioManager.voice_length(voice_id) if voice_id != &"" else 0.0
	_speaker.visible = _voice_len > 0.0
	_voice_driven = voice_playing and _voice_len > 0.0 and not AudioManager.is_voice_muted()

	_pages = _paginate(text)
	_page_starts = PackedFloat32Array()
	var total := 0
	for p in _pages:
		total += p.length()
	var acc := 0
	for p in _pages:
		_page_starts.append(float(acc) / float(maxi(total, 1)))
		acc += p.length()
	_page_label.visible = _pages.size() > 1
	_tutorial_on = not GameState.bubble_tutorial_seen

	_resize()
	_show_page(0)

	_is_open = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if visible and modulate.a > 0.5:
		modulate.a = 1.0
		return
	visible = true
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.16)


func close() -> void:
	_is_open = false
	_voice_driven = false
	_paused = false
	if not visible:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.14)
	_tween.tween_callback(_hide_after_close)


func is_open() -> bool:
	return _is_open


## Voice over objek diputar ulang dari awal (ikon suara): mulai lagi dari
## halaman 1 dan ikuti voice.
func restart_voice() -> void:
	_voice_driven = _voice_len > 0.0 and not AudioManager.is_voice_muted()
	_show_page(0)


## Enter/E/klik/tap. Ketikan belum selesai: tampilkan semua huruf halaman ini.
## Sudah selesai: pindah ke halaman berikutnya. Mengembalikan true bila ada
## yang berubah (input dianggap terpakai).
func advance() -> bool:
	if not _is_open or _paused:
		return false
	var was_tutorial := _tutorial_on
	if _tutorial_on:
		_tutorial_on = false
		GameState.mark_bubble_tutorial_seen()
	if _shown < float(_page_len):
		_shown = float(_page_len)
		_text.visible_characters = -1
		return true
	if _page + 1 >= _pages.size():
		return was_tutorial
	_show_page(_page + 1)
	if _voice_driven:
		if SEEK_VOICE_ON_SKIP:
			AudioManager.seek_voice(_page_starts[_page] * _voice_len)
		else:
			AudioManager.stop_voice()
			_voice_driven = false
	return true


## Tempatkan gelembung di atas titik layar tip (titik atas objek): dijepit di
## dalam layar dan di bawah baris HUD; ekor tetap menunjuk ke tip.
## max_bottom (layar): sisi bawah kotak tidak boleh lebih rendah dari ini,
## mis. di atas kepala Binar; ekor memanjang sampai ke tip.
func point_at(tip: Vector2, max_bottom := INF) -> void:
	var h := size.y
	var x := clampf(tip.x - WIDTH * 0.5, SCREEN_MARGIN, SCREEN_W - SCREEN_MARGIN - WIDTH)
	var y := tip.y - TAIL_LEN - h
	y = minf(y, SCREEN_H - SCREEN_MARGIN - TAIL_MIN_LEN - h)
	y = minf(y, max_bottom - h)
	y = maxf(y, min_top)
	position = Vector2(x, y).round()

	var local := tip - position
	local.y = clampf(local.y, h + TAIL_MIN_LEN, SCREEN_H - position.y)
	if not local.is_equal_approx(_tip):
		_tip = local
		queue_redraw()


## Ujung ekor yang digambar, dalam koordinat layar (dipakai script screenshot).
func tail_tip() -> Vector2:
	return position + _tail_points()[2]


## Kotak gelembung + ekor dalam koordinat layar (dipakai script screenshot).
func full_rect() -> Rect2:
	return Rect2(position, size).expand(tail_tip())


func page_index() -> int:
	return _page


func page_count() -> int:
	return _pages.size()


func pages() -> PackedStringArray:
	return _pages


## Awal tiap halaman dalam detik voice over (kosong bila tanpa voice).
func page_voice_starts() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if _voice_len <= 0.0:
		return out
	for s in _page_starts:
		out.append(s * _voice_len)
	return out


func text_line_count() -> int:
	return _text.get_line_count()


func is_voice_driven() -> bool:
	return _voice_driven


# ----------------------------------------------------------------- proses --

## Menu Jeda: hentikan/lanjutkan ketikan, kedip, dan pengikut voice. Voice
## over-nya sendiri dijeda explore.gd lewat AudioManager.pause_voice().
func set_paused(paused: bool) -> void:
	_paused = paused


func is_paused() -> bool:
	return _paused


## Jumlah huruf halaman aktif yang sudah tampil (dipakai script screenshot).
func shown_characters() -> float:
	return _shown


func is_tutorial_showing() -> bool:
	return _is_open and _tutorial_on


enum NextAction { NONE, SKIP, NEXT }

## Apa yang terjadi bila advance() dipanggil sekarang (sama dengan petunjuk di
## kanan bawah): SKIP = tampilkan sisa ketikan ("Lewati"), NEXT = halaman
## berikutnya / tutup tutorial ("Lanjut"), NONE = tidak ada. Dipakai tombol
## sentuh "Lanjut" (scripts/touch_controls.gd).
func next_action() -> NextAction:
	if not _is_open or _paused:
		return NextAction.NONE
	if _shown < float(_page_len):
		return NextAction.SKIP
	if _page + 1 < _pages.size() or _tutorial_on:
		return NextAction.NEXT
	return NextAction.NONE


func _process(delta: float) -> void:
	if not _is_open:
		return
	_refresh_hint()
	if _paused:
		return
	_follow_voice()
	if _shown < float(_page_len):
		_shown = minf(float(_page_len), _shown + _cps * delta)
		_text.visible_characters = -1 if _shown >= float(_page_len) else int(_shown)
	_blink_t += delta


## Cara input terakhir menentukan teks petunjuk. Tidak memakai event (tidak
## menghalangi input lain).
func _input(event: InputEvent) -> void:
	note_input(event)


## Catat cara input terakhir ke `touch_mode` (dipakai juga oleh toko).
## Mengembalikan true kalau mode berubah.
static func note_input(event: InputEvent) -> bool:
	var before := touch_mode
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch_mode = true
		_last_touch_ms = Time.get_ticks_msec()
	elif event is InputEventKey or event is InputEventJoypadButton:
		touch_mode = false
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		# Klik/gerak mouse asli (bukan tiruan dari sentuhan). Diabaikan bila
		# mouse sedang dipakai sebagai jari (emulate_touch_from_mouse, untuk tes)
		# atau datang tepat setelah sentuhan (klik tiruan browser HP).
		if not Input.emulate_touch_from_mouse \
				and Time.get_ticks_msec() - _last_touch_ms > MOUSE_AFTER_TOUCH_MS:
			touch_mode = false
	return touch_mode != before


## Petunjuk kanan bawah sesuai keadaan: tutorial (sekali) > mengetik ("Lewati")
## > halaman selesai dan masih ada lagi ("Lanjut ▶", kedip pelan) > halaman
## terakhir (disembunyikan).
func _refresh_hint() -> void:
	var typing := _shown < float(_page_len)
	var has_next := _page + 1 < _pages.size()
	_tutorial.visible = _tutorial_on
	_tutorial_label.text = TUTORIAL_TEXT_TOUCH if touch_mode else TUTORIAL_TEXT
	_hint.visible = not _tutorial_on and (typing or has_next)
	if not _hint.visible:
		return
	_keycap.visible = not touch_mode
	if typing:
		_hint_label.text = HINT_SKIP_TOUCH if touch_mode else HINT_SKIP
		_hint.modulate.a = 1.0
		_blink_t = 0.0
	else:
		_hint_label.text = HINT_NEXT_TOUCH if touch_mode else HINT_NEXT
		# Denyut antara HINT_PULSE_MIN dan 100%.
		_hint.modulate.a = lerpf(HINT_PULSE_MIN, 1.0, 0.5 + 0.5 * cos(_blink_t * TAU / HINT_PULSE))
	var arrow_on := not typing
	if _arrow.visible != arrow_on:
		_arrow.visible = arrow_on


## Ganti halaman mengikuti posisi voice over. Berhenti mengikuti bila voice
## selesai atau dihentikan.
func _follow_voice() -> void:
	if not _voice_driven:
		return
	if not AudioManager.is_voice_playing():
		_voice_driven = false
		return
	var pos := AudioManager.voice_position()
	var target := _page
	while target + 1 < _pages.size() and pos >= _page_starts[target + 1] * _voice_len:
		target += 1
	if target > _page:
		_show_page(target)


func _show_page(i: int) -> void:
	_page = clampi(i, 0, maxi(_pages.size() - 1, 0))
	_text.text = _pages[_page] if not _pages.is_empty() else ""
	_page_len = _text.get_total_character_count()
	_shown = 0.0
	_text.visible_characters = 0
	_page_label.text = "%d/%d" % [_page + 1, _pages.size()]
	_blink_t = 0.0
	_cps = _page_cps()


## Huruf per detik untuk halaman aktif. Dengan voice: selesai di TYPE_LEAD dari
## durasi bagian voice halaman ini. Tanpa voice: kecepatan rata-rata voice objek
## ini (kira-kira sejalan dengan bicaranya), atau DEFAULT_CPS bila tanpa file.
func _page_cps() -> float:
	if _voice_len <= 0.0 or _pages.is_empty():
		return DEFAULT_CPS
	if not _voice_driven:
		var total := 0
		for p in _pages:
			total += p.length()
		return maxf(float(total) / _voice_len, 1.0)
	var start := _page_starts[_page]
	var end := _page_starts[_page + 1] if _page + 1 < _page_starts.size() else 1.0
	var dur := maxf((end - start) * _voice_len * TYPE_LEAD, 0.2)
	return maxf(float(_page_len) / dur, 1.0)


func _hide_after_close() -> void:
	if _is_open:
		return
	visible = false
	modulate.a = 1.0


func _resize() -> void:
	size = Vector2(WIDTH, _content.get_combined_minimum_size().y + PAD * 2.0)
	_content.size = Vector2(WIDTH - PAD * 2.0, size.y - PAD * 2.0)
	queue_redraw()


# --------------------------------------------------------------- halaman --

## Pecah teks jadi halaman yang masing-masing muat MAX_LINES baris pada lebar
## TEXT_W. Diisi per kalimat; kalimat yang sendirian pun tidak muat dipecah per kata.
func _paginate(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for sentence in _sentences(text):
		var trial := sentence if cur == "" else cur + " " + sentence
		if _fits(trial):
			cur = trial
		elif _fits(sentence):
			out.append(cur)
			cur = sentence
		else:
			for word in sentence.split(" ", false):
				var t := word if cur == "" else cur + " " + word
				if cur == "" or _fits(t):
					cur = t
				else:
					out.append(cur)
					cur = word
	if cur != "":
		out.append(cur)
	if out.is_empty():
		out.append("")
	return out


func _sentences(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var re := RegEx.create_from_string("[^.!?]+(?:[.!?]+|$)")
	for m in re.search_all(text):
		var s := m.get_string().strip_edges()
		if s != "":
			out.append(s)
	return out


func _fits(t: String) -> bool:
	return _line_count(t) <= MAX_LINES


## Jumlah baris teks pada lebar TEXT_W, dipecah dengan aturan yang sama
## dengan Label (AUTOWRAP_WORD_SMART).
func _line_count(t: String) -> int:
	var para := TextParagraph.new()
	para.add_string(t, _text.get_theme_font(&"font"), TEXT_SIZE)
	para.width = TEXT_W
	para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	return para.get_line_count()


func _lines_height(lines: int) -> float:
	var font := _text.get_theme_font(&"font")
	var spacing := _text.get_theme_constant(&"line_spacing")
	return ceilf(lines * font.get_height(TEXT_SIZE) + (lines - 1) * spacing)


# ---------------------------------------------------------------- gambar --

## Pangkal kiri, pangkal kanan, dan ujung ekor (koordinat lokal). Pangkal
## dijepit di sisi bawah gelembung (di luar sudut bulat); ujung boleh miring
## sampai TAIL_MAX_TILT supaya tetap menunjuk ke objek.
func _tail_points() -> PackedVector2Array:
	var h := size.y
	var base_x := clampf(_tip.x, RADIUS + TAIL_HALF_W + 2.0, WIDTH - RADIUS - TAIL_HALF_W - 2.0)
	var tip := Vector2(clampf(_tip.x, base_x - TAIL_MAX_TILT, base_x + TAIL_MAX_TILT), _tip.y)
	return PackedVector2Array([
		Vector2(base_x - TAIL_HALF_W, h - BORDER), Vector2(base_x + TAIL_HALF_W, h - BORDER), tip
	])


func _draw() -> void:
	draw_style_box(_sb, Rect2(Vector2.ZERO, size))
	var h := size.y
	var pts := _tail_points()
	var l := pts[0]
	var r := pts[1]
	var tip := pts[2]
	# Isi ekor menutup garis tepi bawah di pangkal ekor, lalu garis tepi ekor.
	draw_colored_polygon(PackedVector2Array([l, r, tip]), BG)
	var edge_y := h - BORDER * 0.5
	draw_polyline(
		PackedVector2Array([Vector2(l.x - 1.0, edge_y), tip, Vector2(r.x + 1.0, edge_y)]),
		BORDER_COLOR, BORDER, true
	)


## Tanda ▶ kecil di belakang "Lanjut" (digambar, tidak bergantung glyph font).
func _draw_arrow() -> void:
	var s := _arrow.size
	_arrow.draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(s.x, s.y * 0.5), Vector2(0, s.y)
	]), TEXT_COLOR)


func _gui_input(event: InputEvent) -> void:
	# Klik kiri. Tap di layar sentuh ikut lewat sini karena Godot meniru
	# klik mouse dari sentuhan (input_devices/pointing/emulate_mouse_from_touch,
	# bawaan aktif).
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()
