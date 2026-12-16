extends Control
## Intro cerita: memutar video pembuka (`assets/video/intro.ogv`) yang sudah
## berisi gambar, musik latar, efek suara, dan voice over. Subtitle cerita
## ditampilkan di atas video, mengikuti waktu voice over di video. Bisa
## dilewati lewat tombol "Lewati >", lalu lanjut ke peta.
##
## Ganti video: timpa `assets/video/intro.ogv` (format Ogg Theora + Vorbis;
## VideoStreamPlayer tidak membaca MP4/MOV) atau pilih stream lain di node
## `Video` lewat Inspector. Kalau video diganti, sesuaikan `SUBTITLES`.

const NEXT_SCENE := "res://scenes/map.tscn"

## Subtitle per kalimat: teks + waktu mulai/selesai (detik dari awal video).
## Waktunya mengikuti jeda voice over di dalam video. Fade out selesai
## sebelum baris berikutnya mulai supaya teks tidak bertumpuk.
const SUBTITLES := [
	{
		"text": "Dahulu, nusantara adalah zamrud yang bernapas.",
		"start": 3.85,
		"end": 7.95,
	},
	{
		"text": "Rimba memeluk hujan, sabana menari di bawah senja, dan bakau menjaga pantai dengan akarnya yang setia.",
		"start": 8.75,
		"end": 16.25,
	},
	{
		"text": "Namun waktu berjalan, dan tangan-tangan manusia menorehkan luka.",
		"start": 17.15,
		"end": 22.25,
	},
	{
		"text": "Rimba menipis, api merayap, sampah menyesaki akar.",
		"start": 22.70,
		"end": 27.40,
	},
	{
		"text": "Napas bumi kian lirih.",
		"start": 29.20,
		"end": 32.15,
	},
	{
		"text": "Maukah kamu menjadi penjaga terakhirnya?",
		"start": 36.15,
		"end": 38.40,
	},
	{
		"text": "Selamatkan hutan, sebelum ia hanya tinggal kenangan.",
		"start": 38.80,
		"end": 41.80,
	},
]
const SUBTITLE_FADE_IN := 0.45
const SUBTITLE_FADE_OUT := 0.4

@onready var _video: VideoStreamPlayer = $Video
@onready var _text: Label = $StoryText
@onready var _skip_button: Button = $SkipButton

var _finished := false
var _text_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.style_button(_skip_button, 14)
	_text.text = ""
	_text.modulate.a = 0.0
	_skip_button.pressed.connect(_skip)
	_video.finished.connect(_on_video_finished)
	if _video.stream != null:
		_video.play()
		_play_subtitles()
	else:
		# Tanpa video, langsung lanjut supaya game tidak macet di layar kosong.
		_finish()


func _play_subtitles() -> void:
	for line: Dictionary in SUBTITLES:
		await _wait_until_video(float(line["start"]))
		if _finished:
			return
		_stop_text_tween()
		_text.text = line["text"]
		_text.modulate.a = 0.0
		_text_tween = create_tween()
		_text_tween.tween_property(_text, "modulate:a", 1.0, SUBTITLE_FADE_IN) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await _wait_until_video(float(line["end"]))
		if _finished:
			return
		_stop_text_tween()
		_text_tween = create_tween()
		_text_tween.tween_property(_text, "modulate:a", 0.0, SUBTITLE_FADE_OUT) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_text_tween() -> void:
	if _text_tween != null and _text_tween.is_valid():
		_text_tween.kill()
	_text_tween = null


func _wait_until_video(seconds: float) -> void:
	while not _finished and _video.stream_position < seconds:
		await get_tree().process_frame


func _on_video_finished() -> void:
	_finish()


func _skip() -> void:
	if _finished:
		return
	_video.stop()
	_finish()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_stop_text_tween()
	GameState.change_scene(NEXT_SCENE)
