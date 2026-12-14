class_name BinarPlayer
extends CharacterBody2D
## Karakter pemain (Binar).
##
## control_mode:
##   PLAYER -> dikendalikan input (scene eksplorasi)
##   LOCKED -> input dikunci, meluncur pelan-pelan berhenti (saat dialog/popup)
##   SCRIPT -> dikendalikan penuh oleh skrip mini-game (mis. lari dari harimau)

enum ControlMode { PLAYER, LOCKED, SCRIPT }

## Ukuran tampil Binar dibanding ukuran awal (1.0 = sprite 0.18, tinggi 63 px).
## Ganti angka ini saja: sprite, bayangan, collision, kecepatan jalan, lompatan,
## dan kecepatan animasi semuanya dihitung dari sini di _ready(). Nilai di
## player.tscn hanya pratinjau editor dan ditimpa saat game berjalan.
const VISUAL_SCALE := 1.5

## Ukuran awal (skala 1.0). Kaki Binar ada di y = FOOT_Y dari titik pusat node,
## dan tetap di sana berapa pun skalanya, jadi PlayerStart dan spawn tidak bergeser.
const FOOT_Y := 34.0
const BASE_SPRITE_SCALE := 0.18
const BASE_SPRITE_Y := 1.0
const BASE_BODY_SIZE := Vector2(36, 64)
const BASE_SHADOW_SCALE := 0.5
const BASE_SPEED := 260.0
const BASE_JUMP_VELOCITY := -430.0

## Gerak ikut skala dinamis (bilangan Froude tetap): badan k kali lebih besar ->
## kecepatan dan waktu x sqrt(k), tinggi lompatan x k, langkah kaki x k.
## Jadi lompatan selalu setinggi rasio yang sama terhadap badan dan kaki tidak
## terlihat meluncur.
const MOTION_SCALE := sqrt(VISUAL_SCALE)
const SPEED := BASE_SPEED * MOTION_SCALE
const JUMP_VELOCITY := BASE_JUMP_VELOCITY * MOTION_SCALE
const FALL_LIMIT = 600.0

var control_mode := ControlMode.PLAYER
var spawn_position: Vector2
var facing := 1.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var shadow: Sprite2D = $Shadow
@onready var body_shape: CollisionShape2D = $CollisionShape2D

var _shadow_base_scale := Vector2.ONE


func _ready() -> void:
	apply_visual_scale()
	spawn_position = global_position
	_shadow_base_scale = shadow.scale
	sprite.play("idle")


## Pasang ukuran dari VISUAL_SCALE. Collision diubah UKURAN-nya (bukan scale
## node fisika), dan bagian bawahnya tetap di FOOT_Y.
func apply_visual_scale() -> void:
	var s := VISUAL_SCALE
	sprite.scale = Vector2.ONE * BASE_SPRITE_SCALE * s
	sprite.position = Vector2(0, FOOT_Y - (FOOT_Y - BASE_SPRITE_Y) * s)
	sprite.speed_scale = 1.0 / MOTION_SCALE
	var size := BASE_BODY_SIZE * s
	# Shape dibuat baru supaya resource bawaan scene tidak ikut berubah.
	var rect := RectangleShape2D.new()
	rect.size = size
	body_shape.shape = rect
	body_shape.position = Vector2(0, FOOT_Y - size.y / 2.0)
	shadow.scale = Vector2.ONE * BASE_SHADOW_SCALE * s
	shadow.position = Vector2(0, FOOT_Y)


## Tinggi badan (collision) saat ini, untuk alat tes dan UI.
func body_size() -> Vector2:
	return BASE_BODY_SIZE * VISUAL_SCALE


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
	# FOOT_Y = dasar collision (kaki), jadi saat berdiri bayangan penuh.
	var height := maxf(ground_y - (global_position.y + FOOT_Y), 0.0)
	# Jarak pudar ikut tinggi lompatan (141 px pada skala 1.5).
	var t := clampf(height / (160.0 * VISUAL_SCALE), 0.0, 1.0)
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
