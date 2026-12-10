class_name BinarPlayer
extends CharacterBody2D
## Karakter pemain (Binar).
##
## control_mode:
##   PLAYER -> dikendalikan input (scene eksplorasi)
##   LOCKED -> input dikunci, meluncur pelan-pelan berhenti (saat dialog/popup)
##   SCRIPT -> dikendalikan penuh oleh skrip mini-game (mis. lari dari harimau)

enum ControlMode { PLAYER, LOCKED, SCRIPT }

const SPEED = 260.0
const JUMP_VELOCITY = -430.0
const FALL_LIMIT = 600.0

var control_mode := ControlMode.PLAYER
var spawn_position: Vector2
var facing := 1.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var shadow: Sprite2D = $Shadow

var _shadow_base_scale := Vector2.ONE


func _ready() -> void:
	spawn_position = global_position
	_shadow_base_scale = shadow.scale
	sprite.play("idle")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	match control_mode:
		ControlMode.PLAYER:
			if Input.is_action_just_pressed("jump") and is_on_floor():
				velocity.y = JUMP_VELOCITY
				AudioManager.play_sfx(&"jump")
			var direction := Input.get_axis("move_left", "move_right")
			if absf(direction) > 0.01:
				velocity.x = direction * SPEED
			else:
				velocity.x = move_toward(velocity.x, 0.0, SPEED)
		ControlMode.LOCKED:
			velocity.x = move_toward(velocity.x, 0.0, SPEED)
		ControlMode.SCRIPT:
			pass  # kecepatan diatur langsung oleh skrip mini-game

	move_and_slide()
	_update_animation()
	_update_shadow()

	if global_position.y > FALL_LIMIT:
		global_position = spawn_position
		velocity = Vector2.ZERO


## Bayangan manual di tanah: tetap menempel di permukaan walau Binar melompat,
## lalu mengecil dan memudar saat jaraknya makin tinggi.
func _update_shadow() -> void:
	var from := global_position + Vector2(0, 2)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 400))
	query.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		shadow.visible = false
		return
	shadow.visible = true
	var ground_y := float(hit["position"].y)
	shadow.global_position = Vector2(global_position.x, ground_y - 1.0)
	# 34 px = setengah tinggi collision, jadi saat berdiri bayangan penuh.
	var height := maxf(ground_y - (global_position.y + 34.0), 0.0)
	var t := clampf(height / 160.0, 0.0, 1.0)
	shadow.scale = _shadow_base_scale * lerpf(1.0, 0.55, t)
	shadow.modulate.a = lerpf(0.9, 0.3, t)


func _update_animation() -> void:
	if absf(velocity.x) > 8.0:
		facing = signf(velocity.x)
	sprite.flip_h = facing < 0.0
	if not is_on_floor():
		if sprite.animation != &"jump":
			sprite.play("jump")
	elif control_mode == ControlMode.SCRIPT:
		# Mini-game Hutan Hujan menggerakkan Binar lewat skrip, jadi animasinya
		# dipaksa lari selama menginjak tanah.
		if sprite.animation != &"run":
			sprite.play("run")
	elif absf(velocity.x) > 8.0:
		if sprite.animation != &"run":
			sprite.play("run")
	elif sprite.animation != &"idle":
		sprite.play("idle")
