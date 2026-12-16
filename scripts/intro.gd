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

## Subtitle tiap bagian cerita: teks + waktu mulai/selesai (detik dari awal
## video). Waktunya mengikuti voice over di dalam video.
const SUBTITLES := [
	{
		"text": "Dahulu, nusantara adalah zamrud yang bernapas.",
		"start": 4.0,
		"end": 8.0,
	},
	{
		"text": "Rimba memeluk hujan, sabana menari di bawah senja, dan bakau menjaga pantai dengan akarnya yang setia.",
		"start": 8.8,
		"end": 16.4,
	},
	{
		"text": "Namun waktu berjalan, dan tangan-tangan manusia menorehkan luka. Rimba menipis, api merayap, sampah menyesaki akar.",
		"start": 17.2,
		"end": 27.5,
	},
	{
		"text": "Napas bumi kian lirih.",
		"start": 29.5,
		"end": 32.0,
	},
	{
		"text": "Maukah kamu menjadi penjaga terakhirnya? Selamatkan hutan, sebelum ia hanya tinggal kenangan.",
		"start": 36.5,
		"end": 41.8,
	},
]
const SUBTITLE_FADE_IN := 0.35
const SUBTITLE_FADE_OUT := 0.4

@onready var _video: VideoStreamPlayer = $Video
@onready var _text: Label = $StoryText
@onready var _skip_button: Button = $SkipButton

var _finished := false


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
		_text.text = line["text"]
		var tw_in := create_tween()
		tw_in.tween_property(_text, "modulate:a", 1.0, SUBTITLE_FADE_IN)
		await _wait_until_video(float(line["end"]))
		if _finished:
			return
		var tw_out := create_tween()
		tw_out.tween_property(_text, "modulate:a", 0.0, SUBTITLE_FADE_OUT)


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
	GameState.change_scene(NEXT_SCENE)
