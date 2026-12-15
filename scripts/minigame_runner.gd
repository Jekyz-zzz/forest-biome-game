extends MinigameBase

const RUNNER_JUMP_VELOCITY := -430.0

const GROUND_TILE_PATH := "res://assets/sprites/tiles/ground_hujan_mid.png"
const GROUND_TILE_SCALE := 0.110279
## Posisi y node tanah relatif ke ground_top (315.178 - 324).
const GROUND_TILE_OFFSET_Y := -8.822
## Geser GAMBAR rintangan ke bawah (px) supaya dasarnya sejajar kaki Binar
## (gambar kaki berakhir di y 324,89 = ground_top + 0,89). Tanpa geseran,
## dasar gambar batu di y 321,78 (gambar 64x56 punya 2 px transparan di bawah)
## dan kayu di y 323,56 -> tampak melayang di atas rumput ground_hujan_mid.png.
## HANYA gambar yang digeser: hitbox (CollisionShape2D, node terpisah di Area2D
## yang sama) tetap obstacle_collision_size dengan dasar di ground_top.
## Ganti gambar rintangan -> ukur ulang: tools/screenshot_binar.tscn -- --only=rintangan
const OBSTACLE_ART_SINK := {"rock": 3.11, "log": 1.33}

@export_group("Aset")
@export var player_scene: PackedScene
@export var player_frames: SpriteFrames

@export_group("Pengaturan")
@export var ground_top := 324.0
@export var obstacle_collision_size := Vector2(26, 26)
@export var base_speed := 240.0
@export var max_speed_bonus := 90.0
@export var tiger_creep_base := 2.0
@export var tiger_creep_bonus := 4.0
@export var jump_velocity := RUNNER_JUMP_VELOCITY
## Jumlah tabrakan maksimal sebelum kalah.
@export var max_hits := 3
## Kecepatan gulir tiap lapisan Placeholders/Parallax, sebagai pecahan dari
## kecepatan lari (_speed). Belakang paling lambat, depan paling cepat.
@export var parallax_factors := {
	"BG_Decor": 0.12,
	"Middle_Decor": 0.30,
	"Foreground": 0.55,
}

## Tinggi badan harimau yang terlihat di game (px). Naikkan kalau mau lebih besar.
const TIGER_HEIGHT := 110.0
## Pengali ukuran TAMPILAN harimau (gambar saja; hitbox, aturan tangkap,
## kecepatan, dan lompat tidak terpengaruh). Moncong tetap di titik yang sama,
## badan memanjang ke kiri; kaki tetap di tanah (offset per frame ikut skala).
const TIGER_VISUAL_SCALE := 1.5
## Posisi moncong harimau saat game mulai (px dari kiri layar).
const TIGER_NOSE_START_X := 90.0

var _player: CharacterBody2D
var _tiger: Node2D
var _tiger_x := -160.0
var _obstacles: Array[Node2D] = []
var _bg_root: Node2D
var _bg_trees: Array[Node2D] = []
var _parallax: Node2D
## Jarak gulir total latar (px pada kecepatan lari penuh).
var _parallax_scroll := 0.0
## Lapisan parallax -> panjang satu putaran (A + B cermin).
var _parallax_periods := {}
## Tanah bergulir: Node2D yang digeser (bukan Control, supaya posisi pecahan
## piksel tidak dibulatkan dan tanah tidak tersendat dibanding rintangan).
var _ground_scroll_node: Node2D
## Panjang satu ulangan gambar tanah (px desain).
var _ground_period := 0.0
## Jarak gulir total tanah (px), bertambah _speed * delta seperti rintangan.
var _ground_scroll := 0.0
var _spawn_timer := 1.4
var _elapsed := 0.0
var _hits := 0
var _passed := 0
var _speed := 240.0
var _danger_label: Label
var _tiger_proto: Node2D
var _rock_proto: Node2D
var _log_proto: Node2D
var _player_start := Vector2(160, 284)
var _tiger_start := Vector2(-160, 324)
var _obstacle_spawn := Vector2(700, 324)
## Klik / ketukan sedang ditahan di area permainan (bukan di tombol HUD seperti
## Jeda atau Ulangi). Diisi _unhandled_input: klik yang mengenai tombol sudah
## dipakai tombolnya dan tidak sampai ke sini.
var _pointer_jump := false


func _build_world() -> void:
	_tiger_x = _tiger_start.x
	_speed = base_speed

	var ground_body := get_node_or_null("GroundCollision") as Node2D
	if ground_body != null:
		ground_top = ground_body.position.y - 16.0

	_player_start = _marker_position("PlayerStart", _player_start)
	_tiger_start = _marker_position("TigerStart", Vector2(-160, ground_top))
	_obstacle_spawn = _marker_position("ObstacleSpawn", Vector2(700, ground_top))
	_tiger_x = _tiger_start.x

	# Latar: kalau gambar sudah dipasang, sembunyikan pohon blok.
	var sky := get_node_or_null("Placeholders/Sky") as Placeholder
	_bg_root = get_node_or_null("Placeholders/BgTrees") as Node2D
	if _bg_root != null:
		for child in _bg_root.get_children():
			if child is Node2D:
				_bg_trees.append(child)
		_bg_root.visible = sky == null or sky.art == null
	_setup_parallax(sky)

	var ground_art := get_node_or_null("Placeholders/Ground") as Placeholder
	var moss := get_node_or_null("Placeholders/Moss") as CanvasItem
	if moss != null and ground_art != null:
		moss.visible = ground_art.art == null
	_setup_scrolling_ground(ground_art, moss)

	# Pemain (dikendalikan skrip, bukan input bebas).
	var scene: PackedScene = player_scene
	if scene == null:
		scene = preload("res://scenes/player.tscn")
	_player = scene.instantiate() as CharacterBody2D
	_player.position = _player_start
	if _player is BinarPlayer:
		_player.control_mode = BinarPlayer.ControlMode.SCRIPT
	if _player.has_node("AnimatedSprite2D"):
		var spr := _player.get_node("AnimatedSprite2D") as AnimatedSprite2D
		# Filter mengikuti player.tscn (Linear+mipmap, karena Binar diperkecil
		# dari sprite 415x470 ke skala 0.27 dan Nearest membuatnya bergerigi).
		if player_frames != null:
			spr.sprite_frames = player_frames
	add_child(_player)

	# Harimau pengejar: duplikat prototipe yang ada di scene.
	_tiger_proto = get_node_or_null("Placeholders/TigerPrototype") as Node2D
	if _tiger_proto != null:
		_tiger = _tiger_proto.duplicate() as Node2D
		_tiger.visible = true
		_tiger.position.y = ground_top
		_tiger.scale = Vector2.ONE
		_setup_tiger_anim(_tiger)
		_update_tiger_position()
		add_child(_tiger)
		_tiger_proto.visible = false

	_rock_proto = get_node_or_null("Placeholders/RockPrototype") as Node2D
	_log_proto = get_node_or_null("Placeholders/LogPrototype") as Node2D
	if _rock_proto != null:
		_rock_proto.visible = false
	if _log_proto != null:
		_log_proto.visible = false

	_danger_label = UI.label("", 17, Color("e8a9a9"), HORIZONTAL_ALIGNMENT_CENTER)
	_danger_label.size = Vector2(360, 26)
	_danger_label.position = Vector2(140, 96)
	_danger_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_danger_label.add_theme_constant_override("outline_size", 5)
	_hud_layer.add_child(_danger_label)


## Latar bergulir: kalau Placeholders/Parallax ada, latar diam (Sky/start.png)
## dan pohon blok disembunyikan. Tiap lapisan punya A dan B (B dicerminkan,
## jadi piksel di sambungan selalu sama). Salinan ketiga A2 ditambahkan di
## sini supaya layar tetap tertutup saat lapisan sudah bergeser satu putaran.
func _setup_parallax(sky: CanvasItem) -> void:
	_parallax = get_node_or_null("Placeholders/Parallax") as Node2D
	if _parallax == null or not _parallax.visible:
		_parallax = null
		return
	if sky != null:
		sky.visible = false
	if _bg_root != null:
		_bg_root.visible = false
	for layer in _parallax.get_children():
		var a := layer.get_node_or_null("A") as Control
		var b := layer.get_node_or_null("B") as Control
		if a == null or b == null:
			continue
		var period := (b.position.x - a.position.x) * 2.0
		if period <= 0.0:
			continue
		var a2 := a.duplicate() as Control
		a2.name = "A2"
		layer.add_child(a2)
		a2.position = a.position + Vector2(period, 0.0)
		_parallax_periods[layer] = period
	_update_parallax()


func _update_parallax() -> void:
	for layer in _parallax_periods:
		var factor := float(parallax_factors.get(str(layer.name), 0.0))
		var period: float = _parallax_periods[layer]
		(layer as Node2D).position.x = -fmod(_parallax_scroll * factor, period)


## Tanah bergulir dari GROUND_TILE_PATH: satu TextureRect berulang (tanpa
## sambungan antarpotongan) di dalam Node2D yang digeser. Lebarnya layar + satu
## ulangan, jadi geseran dibungkus dengan fmod tanpa celah.
func _setup_scrolling_ground(ground_art: CanvasItem, moss: CanvasItem) -> void:
	if not ResourceLoader.exists(GROUND_TILE_PATH):
		return
	var tex := load(GROUND_TILE_PATH) as Texture2D
	if tex == null:
		return
	var placeholders := get_node_or_null("Placeholders")
	if placeholders == null:
		return
	_ground_period = tex.get_width() * GROUND_TILE_SCALE
	var screen_w := 640.0
	var vp := get_viewport()
	if vp != null:
		screen_w = maxf(screen_w, vp.get_visible_rect().size.x)
	var repeats := int(ceil(screen_w / _ground_period)) + 1

	_ground_scroll_node = Node2D.new()
	_ground_scroll_node.name = "GroundScroll"
	_ground_scroll_node.position = Vector2(0.0, ground_top + GROUND_TILE_OFFSET_Y)
	_ground_scroll_node.scale = Vector2.ONE * GROUND_TILE_SCALE
	# Sama dengan explore: Linear + mipmap (gambar 814 px diperkecil ke ±90 px).
	_ground_scroll_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var rect := TextureRect.new()
	rect.name = "Tile"
	rect.texture = tex
	rect.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_TILE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(tex.get_width() * repeats, tex.get_height())
	_ground_scroll_node.add_child(rect)
	placeholders.add_child(_ground_scroll_node)
	# Di tempat tanah lama: di depan latar, di belakang harimau/rintangan/Binar.
	if ground_art != null:
		placeholders.move_child(_ground_scroll_node, (ground_art as Node).get_index() + 1)
		ground_art.visible = false
	if moss != null:
		moss.visible = false
	_update_ground()


func _update_ground() -> void:
	if _ground_scroll_node == null or _ground_period <= 0.0:
		return
	_ground_scroll_node.position.x = -fmod(_ground_scroll, _ground_period)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		_pointer_jump = mb.pressed


func _marker_position(node_name: String, fallback: Vector2) -> Vector2:
	var marker := get_node_or_null(node_name) as Node2D
	return marker.position if marker != null else fallback


func _game_tick(delta: float) -> void:
	_elapsed += delta
	var progress := clampf(_elapsed / duration, 0.0, 1.0)
	_speed = base_speed + max_speed_bonus * progress

	# Latar bergerak. Hanya dipanggil saat game berjalan, jadi otomatis
	# berhenti saat Jeda, game over, selesai, dan selama kartu Freeze.
	if _parallax != null:
		_parallax_scroll += _speed * delta
		_update_parallax()
	# Tanah bergulir secepat rintangan (lihat "Gerakkan rintangan" di bawah),
	# jadi batu/kayu diam relatif ke tanah.
	_ground_scroll += _speed * delta
	_update_ground()
	if _bg_root != null and _bg_root.visible:
		for d in _bg_trees:
			d.position.x -= _speed * 0.35 * delta
			if d.position.x < -120.0:
				d.position.x += 760.0

	# Lompat.
	# Ketuk / klik di mana saja di area permainan = lompat (tahan = terus melompat).
	# Sentuhan di HP sampai ke sini sebagai klik tiruan (emulate_mouse_from_touch).
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_pointer_jump = false
	var want_jump := Input.is_action_just_pressed("jump") or _pointer_jump
	if want_jump and _player.is_on_floor():
		_player.velocity.y = jump_velocity
		AudioManager.play_sfx(&"jump")

	# Harimau merayap makin cepat.
	var creep := tiger_creep_base + tiger_creep_bonus * progress
	_tiger_x += creep * delta
	_update_tiger_position()
	var gap := _player.position.x - _tiger_x
	_danger_label.text = "Harimau dekat!" if gap < 150.0 else ""
	if _tiger_x >= _player.position.x - 70.0:
		_finish(false)
		return

	# Spawn rintangan.
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = maxf(1.45 - 0.6 * progress, 0.8)
		_spawn_obstacle()

	# Gerakkan rintangan.
	for ob in _obstacles.duplicate():
		ob.position.x -= _speed * delta
		if ob.position.x < -80.0:
			_remove_obstacle(ob)
			_passed += 1
			_collect_coin(2)


func _spawn_obstacle() -> void:
	var ob := Area2D.new()
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = obstacle_collision_size
	cs.shape = rs
	cs.position = Vector2(0, -obstacle_collision_size.y / 2.0)
	ob.add_child(cs)

	var is_rock := randi() % 2 == 0
	var proto := _rock_proto if is_rock else _log_proto
	if proto != null:
		var visual := proto.duplicate() as Node2D
		visual.position = Vector2(0.0, OBSTACLE_ART_SINK["rock" if is_rock else "log"])
		visual.visible = true
		ob.add_child(visual)
	else:
		var log := ColorRect.new()
		log.color = Color("6b4a2b")
		log.position = Vector2(-15, -20)
		log.size = Vector2(30, 16)
		ob.add_child(log)
		var moss := ColorRect.new()
		moss.color = Color("4f8c3f")
		moss.position = Vector2(-15, -24)
		moss.size = Vector2(30, 6)
		ob.add_child(moss)

	ob.position = _obstacle_spawn
	ob.body_entered.connect(_on_obstacle_hit.bind(ob))
	add_child(ob)
	_obstacles.append(ob)


func _on_obstacle_hit(body: Node2D, ob: Node2D) -> void:
	if body != _player or ob.has_meta("hit"):
		return
	ob.set_meta("hit", true)

	if _absorb_hit():
		_remove_obstacle(ob)
		return

	_hits += 1
	_tiger_x += 55.0
	_update_tiger_position()
	_player.position.x -= 14.0

	var tw := create_tween()
	tw.tween_property(_player, "modulate", Color(1.0, 0.5, 0.5), 0.1)
	tw.tween_property(_player, "modulate", Color.WHITE, 0.25)
	_remove_obstacle(ob)

	if _hits >= max_hits:
		_show_floating_text("Harimau menangkapmu!", Color("e8a9a9"))
		_finish(false)
		return

	var sisa := max_hits - _hits
	_show_floating_text("Tersandung! Sisa nyawa: %d" % sisa, Color("e8a9a9"))


func _remove_obstacle(ob: Node2D) -> void:
	_obstacles.erase(ob)
	ob.queue_free()


func _time_up() -> void:
	var stars := 1
	if _hits <= 0:
		stars = 3
	elif _hits == 1:
		stars = 2
	elif _hits == 2:
		stars = 1
	_finish(true, stars, float(_passed))


func _setup_tiger_anim(tiger: Node2D) -> void:
	# Cari AnimatedSprite2D apa pun namanya (boleh juga node prototipenya sendiri).
	var anim := tiger as AnimatedSprite2D
	if anim == null:
		var found := tiger.find_children("*", "AnimatedSprite2D", true, false)
		if not found.is_empty():
			anim = found[0] as AnimatedSprite2D
	if anim == null or anim.sprite_frames == null:
		push_warning("TigerPrototype belum punya AnimatedSprite2D / SpriteFrames")
		return
	# Buang geseran manual dari editor supaya posisinya ikut TigerPrototype.
	if anim != tiger:
		anim.position = Vector2.ZERO

	var anim_name := &"run"
	if not anim.sprite_frames.has_animation(anim_name):
		anim_name = anim.animation
	# Ukur area gambar yang tidak transparan di semua frame, supaya ruang
	# kosong di frame tidak membuat harimau melayang.
	var used := Rect2i()
	# Titik terbawah isi gambar tiap frame: frame galop yang melayang (kaki
	# terangkat) tetap diturunkan supaya kakinya menapak tanah.
	var frame_bottoms: Array[float] = []
	for i in anim.sprite_frames.get_frame_count(anim_name):
		var img := anim.sprite_frames.get_frame_texture(anim_name, i).get_image()
		if img.is_compressed():
			img.decompress()
		var r := img.get_used_rect()
		frame_bottoms.append(_solid_bottom(img, r))
		if r.has_area():
			used = r if not used.has_area() else used.merge(r)
	if not used.has_area():
		return

	# Titik origin node = kaki paling bawah dan ujung moncong.
	anim.centered = false
	anim.scale = Vector2.ONE * (TIGER_HEIGHT * TIGER_VISUAL_SCALE / used.size.y)
	anim.offset = Vector2(-used.end.x, -used.end.y)
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	anim.visible = true
	anim.play(anim_name)
	# Kaki tiap frame selalu di tanah (bukan hanya frame terendah).
	var foot_x := -float(used.end.x)
	var pin_feet := func() -> void:
		if anim.animation == anim_name and anim.frame < frame_bottoms.size():
			anim.offset = Vector2(foot_x, -frame_bottoms[anim.frame])
	anim.frame_changed.connect(pin_feet)
	pin_feet.call()


## Titik terbawah kaki di satu frame: baris terendah dengan >= 3 piksel padat
## (alpha > 0,5). get_used_rect() tidak dipakai karena piksel liar hampir
## transparan di dasar sel gambar membuat "tanah" harimau terlalu rendah, jadi
## kakinya tampak melayang.
func _solid_bottom(img: Image, used: Rect2i) -> float:
	if not used.has_area():
		return 0.0
	var y := used.end.y - 1
	while y >= used.position.y:
		var solid := 0
		for x in range(used.position.x, used.end.x, 3):
			if img.get_pixel(x, y).a > 0.5:
				solid += 1
				if solid >= 3:
					return float(y + 1)
		y -= 1
	return float(used.end.y)


## Gambar harimau mengikuti _tiger_x: mulai terlihat di TIGER_NOSE_START_X dan
## moncongnya sampai ke Binar tepat saat _tiger_x mencapai batas tertangkap.
func _update_tiger_position() -> void:
	if _tiger == null:
		return
	var catch_x := _player_start.x - 70.0
	var t := clampf(inverse_lerp(_tiger_start.x, catch_x, _tiger_x), 0.0, 1.0)
	_tiger.position.x = lerpf(TIGER_NOSE_START_X, _player_start.x - 20.0, t)
