extends Control
## Splash pembuka: "Kebangkitan MV3" fade in halus, lalu "mempersembahkan"
## muncul di bawahnya, lalu keduanya fade out dan masuk ke menu utama.
##
## Teks, warna, font, dan ukuran bisa diedit langsung dari scene
## `scenes/splash.tscn` lewat Inspector.

const MENU_SCENE := "res://scenes/main_menu.tscn"

## Durasi tiap bagian splash (detik). Total default sekitar 6,2 dtk.
@export var fade_in := 1.4
@export var delay_before_present := 0.55
@export var present_fade_in := 1.1
@export var hold := 1.8
@export var fade_out := 1.3

@onready var _center: CenterContainer = $Center
@onready var _title: Label = $Center/VBox/TitleLabel
@onready var _present: Label = $Center/VBox/PresentLabel

var _active_tween: Tween
var _done := false


func _ready() -> void:
	GameState.apply_menu_window()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.modulate.a = 0.0
	_present.modulate.a = 0.0
	_center.scale = Vector2(0.96, 0.96)
	_run()


# ------------------------------------------------------------------- animasi

func _run() -> void:
	# Tunggu satu frame supaya ukuran layout sudah final, lalu jadikan titik
	# tengah layar sebagai poros animasi skala.
	await get_tree().process_frame
	if _done:
		return
	_center.pivot_offset = _center.size * 0.5

	# "Kebangkitan MV3" fade in + membesar halus.
	var tw_title := create_tween()
	tw_title.set_parallel(true)
	tw_title.tween_property(_title, "modulate:a", 1.0, fade_in) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw_title.tween_property(_center, "scale", Vector2.ONE, fade_in) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active_tween = tw_title
	await tw_title.finished
	if _done:
		return

	await get_tree().create_timer(delay_before_present).timeout
	if _done:
		return

	# "mempersembahkan" muncul di bawahnya dengan fade halus.
	var tw_present := create_tween()
	tw_present.tween_property(_present, "modulate:a", 1.0, present_fade_in) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween = tw_present
	await tw_present.finished
	if _done:
		return

	await get_tree().create_timer(hold).timeout
	if _done:
		return

	# Fade out keduanya, lalu masuk menu.
	var tw_out := create_tween()
	tw_out.set_parallel(true)
	tw_out.tween_property(_title, "modulate:a", 0.0, fade_out) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw_out.tween_property(_present, "modulate:a", 0.0, fade_out) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween = tw_out
	await tw_out.finished
	if _done:
		return

	# Langsung ke menu utama (tanpa animasi intro daun/logo).
	_go_to_menu(false)


# --------------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if _done:
		return
	var pressed := false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo
	elif event is InputEventMouseButton:
		pressed = event.pressed
	elif event is InputEventScreenTouch:
		pressed = event.pressed
	elif event is InputEventJoypadButton:
		pressed = event.pressed
	if pressed:
		# Tandai event ini sudah dipakai sebelum pindah scene, supaya input
		# yang sama tidak ikut menekan tombol menu utama.
		get_viewport().set_input_as_handled()
		# Langsung ke keadaan akhir menu utama.
		_go_to_menu(false)


func _go_to_menu(with_intro: bool) -> void:
	if _done:
		return
	_done = true
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	GameState.play_menu_intro = with_intro
	GameState.apply_menu_window()
	# change_scene_to_file langsung (tanpa fade GameState) supaya splash ->
	# menu tidak berkedip.
	get_tree().change_scene_to_file(MENU_SCENE)
