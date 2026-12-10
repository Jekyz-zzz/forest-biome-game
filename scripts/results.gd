extends Control
## Layar hasil mini-game, memakai komponen bersama ResultBoard
## (scripts/result_board.gd): banner menang/kalah, bintang, "KOIN +n",
## catatan bonus kartu, dan tombol ulangi / rumah / lanjut ke kuis.
## Gagal mini-game tetap boleh lanjut ke kuis.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var run := GameState.last_run
	var won := bool(run.get("won", true))
	# Bintang mengikuti aturan tiap mini-game (1-3 saat menang); gagal = 0.
	var stars := int(run.get("stars", 1)) if won else 0
	var coins := int(run.get("coins", 0)) if won else 0
	var biome := BiomeData.get_biome(String(run.get("biome", "hujan")))

	var messages: Array = []
	if won:
		messages.append("%s terselamatkan!" % biome["short_name"])
	else:
		messages.append("Hampir! Hutan masih butuh kamu.")
		messages.append("Kamu tetap bisa lanjut ke kuis.")

	var rb := ResultBoard.new()
	rb.setup(won, stars, [["KOIN", "+0"]], messages, [
		ResultBoard.retry_button(_on_retry, "Main Lagi"),
		ResultBoard.home_button(_on_home),
		ResultBoard.next_button(_on_next, "Lanjut ke Kuis"),
	], String(run.get("bonus_note", "")) if won else "")
	add_child(rb)

	if won:
		_spawn_confetti()
		AudioManager.play_sfx(&"star", 0.4)  # saat bintang muncul
		var coin_label := rb.value_label(0)
		var tw := create_tween()
		tw.tween_interval(0.2)
		tw.tween_method(_set_coins_text.bind(coin_label), 0, coins, 1.0)
	else:
		# AudioManager memutar musik scene saat scene_changed (sesudah _ready),
		# jadi suara kalah dipasang sesudahnya supaya musik tidak menyala lagi.
		get_tree().scene_changed.connect(_play_lose_audio, CONNECT_ONE_SHOT)


## Sementara: 3 detik pertama sfx/jingle_kalah (fade out lewat kode).
## Kalau Opak mengirim efek gagal pendek, cukup timpa file-nya.
func _play_lose_audio() -> void:
	AudioManager.stop_music(0.3)
	AudioManager.stop_all_loops()
	AudioManager.play_jingle(&"jingle_kalah", 3.0)


func _set_coins_text(value: int, label: Label) -> void:
	label.text = "+%d" % value


## Main ulang mini-game biome yang sama.
func _on_retry() -> void:
	var biome := BiomeData.get_biome(String(GameState.last_run.get("biome", GameState.current_biome)))
	GameState.change_scene(String(biome["minigame_scene"]))


func _on_home() -> void:
	GameState.change_scene("res://scenes/map.tscn")


func _on_next() -> void:
	GameState.change_scene("res://scenes/quiz.tscn")


func _spawn_confetti() -> void:
	# Prototipe daun konfeti ada di scenes/results.tscn (node "ConfettiLeaf").
	var proto := get_node_or_null("ConfettiLeaf") as ColorRect
	if proto == null:
		return
	proto.visible = false

	var colors := [Color("7ed957"), Color("ffd54f")]
	for i in range(18):
		var leaf := proto.duplicate() as ColorRect
		leaf.visible = true
		leaf.color = colors[i % colors.size()]
		leaf.position = Vector2(randf() * 640.0, -20.0)
		leaf.rotation = randf_range(-0.4, 0.4)
		add_child(leaf)
		var tw := create_tween()
		tw.set_loops(2)
		tw.tween_property(leaf, "position:y", 380.0, randf_range(2.5, 4.0))
		tw.parallel().tween_property(leaf, "rotation", TAU, randf_range(2.5, 4.0))
		tw.tween_property(leaf, "modulate:a", 0.0, 0.4)
		tw.tween_callback(leaf.queue_free)
