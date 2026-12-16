extends Control
## Intro cerita: memutar video pembuka (`assets/video/intro.ogv`) yang sudah
## berisi gambar, musik latar, efek suara, dan voice over. Bisa dilewati lewat
## tombol "Lewati >", lalu lanjut ke peta.
##
## Ganti video: timpa `assets/video/intro.ogv` (format Ogg Theora + Vorbis;
## VideoStreamPlayer tidak membaca MP4/MOV) atau pilih stream lain di node
## `Video` lewat Inspector.

const NEXT_SCENE := "res://scenes/map.tscn"

@onready var _video: VideoStreamPlayer = $Video
@onready var _skip_button: Button = $SkipButton

var _finished := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.style_button(_skip_button, 14)
	_skip_button.pressed.connect(_skip)
	_video.finished.connect(_on_video_finished)
	if _video.stream != null:
		_video.play()
	else:
		# Tanpa video, langsung lanjut supaya game tidak macet di layar kosong.
		_finish()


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
