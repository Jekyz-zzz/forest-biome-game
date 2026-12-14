extends Control
## Intro cerita: 5 bagian teks dengan latar berubah warna. Bisa dilewati.

const SLIDES := [
	{
		"duration": 5.0,
		"text": "Dahulu, nusantara adalah zamrud yang bernapas.",
		"bg": Color("1c4230"),
		"tint": Color(1, 1, 1),  # tint gambar latar
	},
	{
		"duration": 6.0,
		"text": "Rimba memeluk hujan, sabana menari di bawah senja, dan bakau menjaga pantai dengan akarnya yang setia.",
		"bg": Color("6e5a2a"),
		"tint": Color(1, 0.86, 0.58),  # tint gambar latar
	},
	{
		"duration": 7.0,
		"text": "Namun waktu berjalan, dan tangan-tangan manusia menorehkan luka. Rimba menipis, api merayap, sampah menyesaki akar.",
		"bg": Color("4a4a44"),
		"tint": Color(0.72, 0.72, 0.68),  # tint gambar latar
	},
	{
		"duration": 5.0,
		"text": "Napas bumi kian lirih.",
		"bg": Color("262b26"),
		"tint": Color(0.48, 0.5, 0.48),  # tint gambar latar
	},
	{
		"duration": 5.0,
		"text": "Maukah kamu menjadi penjaga terakhirnya? Selamatkan hutan, sebelum ia hanya tinggal kenangan.",
		"bg": Color("10140f"),
		"tint": Color(0.3, 0.32, 0.3),  # tint gambar latar
	},
]

## Tunas 4 tahap dari desainer (gambar stok; sumber + lisensi wajib di halaman
## Kredit). Tahap 1 tumbuh dari kecil, lalu berganti ke tahap 2, 3, 4 dengan
## crossfade. Kalau file tidak ada (atau belum di-import Godot), tahap itu
## dilewati; tanpa satu file pun dipakai placeholder kotak hijau (Sprout/Stem,
## LeafL, LeafR), pola cadangan seperti AudioManager.
##
## Kanvas keempat file berbeda ukuran (dipotong manual), jadi tiap tahap
## diratakan lewat "base": titik tengah-bawah gundukan tanah dalam piksel
## gambarnya (diukur dari piksel tanah, PNG tidak diedit). Titik itu diletakkan
## tepat di titik node Sprout (320, 170), jadi tanah tidak bergeser saat
## tahap berganti. "top" = baris teratas yang tidak transparan.
## Ukur ulang base/top kalau file diganti (cara: PANDUAN_ASET.md §8).
const SPROUT_STAGES := [
	{"path": "res://assets/sprites/intro/tunas_1.png", "base": Vector2(219, 493), "top": 73},
	{"path": "res://assets/sprites/intro/tunas_2.png", "base": Vector2(225, 547), "top": 40},
	{"path": "res://assets/sprites/intro/tunas_3.png", "base": Vector2(236, 704), "top": 56},
	{"path": "res://assets/sprites/intro/tunas_4.png", "base": Vector2(291, 940), "top": 30},
]
## Kotak ukuran akhir tunas (px desain), sama dengan placeholder: lebar +-32 px
## dari pangkal, tinggi 52 px di atas pangkal. Keempat tahap memakai SATU
## skala, dihitung dari tahap terakhir (terbesar) supaya muat di kotak ini,
## jadi beda besar-kecil antartahap sama seperti gambar aslinya.
const SPROUT_BOX := Vector2(64, 52)
## Tahap 1 (atau placeholder) tumbuh dari SPROUT_START_SCALE ke skala 1, titik
## tumbuh di pangkal, easing halus tanpa memantul; muncul dari transparan.
const SPROUT_START_SCALE := 0.05
const SPROUT_GROW_TIME := 1.6
const SPROUT_FADE_TIME := 0.35
## Lama crossfade antartahap (dtk).
const SPROUT_CROSSFADE := 0.4
## Tanpa voice over, tahap terakhir sudah utuh selama ini sebelum slide habis
## (teks memudar 0,7 dtk di akhir slide).
const SPROUT_END_MARGIN := 0.9

var _bg: ColorRect
var _text: Label
var _sprout: Node2D
## Sprite2D tiap tahap tunas, urut tahap 1..4 (kosong = placeholder dipakai).
var _sprout_stages: Array[Sprite2D] = []
## Skala bersama semua tahap (piksel gambar -> px desain).
var _sprout_scale := 1.0
var _finished := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_bg = $Background
	_text = $StoryText
	_sprout = $Sprout
	_setup_sprout_art()
	_sprout.scale = Vector2.ZERO

	_bg.color = SLIDES[0]["bg"]
	if _uses_art():
		(_bg as Placeholder).art_modulate = bg_tint(SLIDES[0])
	_text.modulate.a = 0.0

	var skip := $SkipButton as Button
	UI.style_button(skip, 14)
	skip.pressed.connect(_skip)

	_play()


func _play() -> void:
	for i in SLIDES.size():
		if _finished:
			return
		var slide: Dictionary = SLIDES[i]
		_text.text = slide["text"]
		var voice := StringName("intro_%d" % (i + 1))
		AudioManager.play_voice(voice)
		var tw_bg := create_tween()
		if _uses_art():
			tw_bg.tween_property(_bg, "art_modulate", bg_tint(slide), 1.2)
		else:
			tw_bg.tween_property(_bg, "color", slide["bg"], 1.2)
		var voice_seconds := AudioManager.voice_length(voice)
		var seconds := slide_duration(slide, voice_seconds)
		if i == SLIDES.size() - 1:
			_show_sprout(sprout_finish_time(seconds, voice_seconds))
		var tw := create_tween()
		tw.tween_property(_text, "modulate:a", 1.0, 0.7)
		tw.tween_interval(seconds - 1.4)
		tw.tween_property(_text, "modulate:a", 0.0, 0.7)
		await tw.finished
	if not _finished:
		_finished = true
		GameState.change_scene("res://scenes/map.tscn")


## Latar bergambar: tiap slide mewarnai gambar lewat "tint" (modulate),
## mengikuti cerita: hutan hidup -> sabana -> bakau -> kelabu -> tunas.
## Tanpa gambar, latar tetap memakai warna "bg" seperti semula.
func _uses_art() -> bool:
	return _bg is Placeholder and (_bg as Placeholder).art != null


## Durasi slide = "duration", diperpanjang kalau voice over-nya lebih lama:
## teks tetap tampil sampai voice selesai (+0,2 dtk), baru memudar 0,7 dtk.
static func slide_duration(slide: Dictionary, voice_seconds: float) -> float:
	return maxf(float(slide["duration"]), voice_seconds + 0.9)


static func bg_tint(slide: Dictionary) -> Color:
	return slide.get("tint", Color.WHITE)


## Muat tahap tunas yang filenya ada.
func _setup_sprout_art() -> void:
	var stages: Array[Dictionary] = []
	for spec: Dictionary in SPROUT_STAGES:
		if ResourceLoader.exists(spec["path"]):
			var tex := load(spec["path"]) as Texture2D
			if tex != null:
				stages.append({"texture": tex, "base": spec["base"], "top": spec["top"]})
	use_sprout_stages(stages)


## Pasang tahap tunas: tiap item {"texture", "base", "top"} (lihat SPROUT_STAGES).
## Daftar kosong = kembali ke placeholder. Dipakai juga tools/screenshot_ui.gd.
## Tiap tahap = Sprite2D anak Sprout ("Stage1".."Stage4"), jadi ikut animasi
## skala Sprout dengan titik tumbuh yang sama (dasar gundukan tanah).
func use_sprout_stages(stages: Array[Dictionary]) -> void:
	for old in _sprout_stages:
		old.queue_free()
	_sprout_stages.clear()
	for part in ["Stem", "LeafL", "LeafR"]:
		var ph := _sprout.get_node_or_null(part) as CanvasItem
		if ph != null:
			ph.visible = stages.is_empty()
	if stages.is_empty():
		return
	_sprout_scale = sprout_scale_for(stages[stages.size() - 1])
	for i in stages.size():
		var stage: Dictionary = stages[i]
		var tex: Texture2D = stage["texture"]
		var sprite := Sprite2D.new()
		sprite.name = "Stage%d" % (i + 1)
		sprite.texture = tex
		sprite.centered = false
		# Gambar besar diperkecil ~17x: filter halus + mipmap (di-import dengan
		# mipmap; tanpa mipmap tetap linear).
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.scale = Vector2.ONE * _sprout_scale
		sprite.position = -(stage["base"] as Vector2) * _sprout_scale
		sprite.modulate.a = 1.0 if i == 0 else 0.0
		sprite.set_meta(&"sprout_base", stage["base"])
		sprite.set_meta(&"sprout_top", stage["top"])
		_sprout.add_child(sprite)
		_sprout_stages.append(sprite)


## Skala supaya bagian gambar di atas "base" (sampai baris "top", selebar
## kanvas di kiri-kanan base) muat di SPROUT_BOX.
static func sprout_scale_for(stage: Dictionary) -> float:
	var tex: Texture2D = stage["texture"]
	var base: Vector2 = stage["base"]
	var above := maxf(base.y - float(stage["top"]), 1.0)
	var half_w := maxf(maxf(base.x, tex.get_width() - base.x), 1.0)
	return minf(SPROUT_BOX.x / 2.0 / half_w, SPROUT_BOX.y / above)


## Saat tahap terakhir sudah utuh, dihitung dari awal slide: sama dengan
## akhir voice over slide itu (tanpa voice: SPROUT_END_MARGIN sebelum slide
## habis), minimal cukup untuk tumbuh + 3 crossfade.
static func sprout_finish_time(slide_seconds: float, voice_seconds: float) -> float:
	var finish := slide_seconds - SPROUT_END_MARGIN
	if voice_seconds > 0.0:
		finish = minf(finish, voice_seconds)
	return maxf(finish, SPROUT_GROW_TIME + 3.0 * SPROUT_CROSSFADE)


## Waktu (dtk dari awal slide) tahap ke-i (i >= 1) sudah utuh: dibagi rata
## antara akhir tumbuh tahap 1 dan `finish`.
static func sprout_stage_time(i: int, count: int, finish: float) -> float:
	if count <= 1:
		return SPROUT_GROW_TIME
	return SPROUT_GROW_TIME + (finish - SPROUT_GROW_TIME) * float(i) / float(count - 1)


## Tunas muncul di slide terakhir: tahap 1 (atau placeholder) tumbuh dari kecil
## ke ukuran akhir, membesar dari pangkal (titik node Sprout), melambat di akhir,
## dan memudar masuk supaya tidak "meletup". Lalu berganti ke tahap 2, 3, 4:
## tahap baru memudar masuk di atas tahap lama, tahap lama memudar keluar di
## paruh kedua crossfade (tanah yang menumpuk tidak ikut transparan).
## Tahap terakhir utuh tepat pada `finish` (akhir narasi).
func _show_sprout(finish: float) -> void:
	_sprout.scale = Vector2.ONE * SPROUT_START_SCALE
	_sprout.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_sprout, "scale", Vector2.ONE, SPROUT_GROW_TIME) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sprout, "modulate:a", 1.0, SPROUT_FADE_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var count := _sprout_stages.size()
	for i in range(1, count):
		var start := sprout_stage_time(i, count, finish) - SPROUT_CROSSFADE
		tw.tween_property(_sprout_stages[i], "modulate:a", 1.0, SPROUT_CROSSFADE) \
			.set_delay(start).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(_sprout_stages[i - 1], "modulate:a", 0.0, SPROUT_CROSSFADE / 2.0) \
			.set_delay(start + SPROUT_CROSSFADE / 2.0)


func _skip() -> void:
	if _finished:
		return
	_finished = true
	GameState.change_scene("res://scenes/map.tscn")
