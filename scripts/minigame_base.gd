class_name MinigameBase
extends Node2D
## Dasar semua mini-game: HUD (waktu/koin/kartu), pause, kartu freeze,
## kartu perlindungan, dan alur selesai (hasil / gagal).

const GROUND_TOP := 324.0

var duration := 30.0
var time_left := 30.0
var run_coins := 0
var biome: Dictionary

var _paused := false
## true setelah mini-game berakhir gagal (sedang pindah ke layar hasil).
var _game_over_open := false
var _freeze_left := 0.0
var _protect_hits := 0
var _hud_layer: CanvasLayer
var _time_label: Label
var _coin_label: Label
var _card_label: Label
var _freeze_label: Label
var _tutorial_label: Label
var _pause_menu: Control
## Popup Pengaturan yang dibuka dari menu Jeda (null bila tertutup).
var _settings_popup: SettingsPopup
var _confirm_popup: Control
## Ikon Ulangi di HUD (kiri tombol Jeda).
var _retry_button: TextureButton
## true setelah pemain memilih keluar: jeda tidak bisa dibuka/tutup lagi
## selama fade pindah scene.
var _leaving := false


func _ready() -> void:
	biome = BiomeData.get_biome(GameState.current_biome)
	time_left = duration
	match GameState.equipped_card:
		"freeze5":
			_freeze_left = 5.0
		"freeze10":
			_freeze_left = 7.0
		"protect1":
			_protect_hits = 1
		"invincible":
			_protect_hits = 2
	_build_hud()
	_build_world()
	_show_tutorial(String(biome.get("tutorial", "")))


# ------------------------------------------------------------ untuk subclass --

func _build_world() -> void:
	pass


func _game_tick(_delta: float) -> void:
	pass


func _time_up() -> void:
	_finish(true, 1, 0.0)


func _on_pause_opened() -> void:
	pass


func _on_pause_closed() -> void:
	pass


# -------------------------------------------------------------------- HUD --

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)

	var bar := UI.hbox(12)
	bar.position = Vector2(8, 6)
	_hud_layer.add_child(bar)

	_time_label = UI.label("Waktu: %d" % int(time_left), 16)
	_time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_add_hud_outline(_time_label)
	bar.add_child(_time_label)

	_coin_label = UI.label("Koin: 0", 16)
	_coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_add_hud_outline(_coin_label)
	bar.add_child(_coin_label)

	_card_label = UI.label(_card_text(), 14, Color("ffe9a8"))
	_card_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_add_hud_outline(_card_label)
	bar.add_child(_card_label)

	var pause_btn := UI.button("Jeda", 14, Vector2(70, 30))
	pause_btn.position = Vector2(560, 6)
	pause_btn.pressed.connect(_set_paused.bind(true))
	_hud_layer.add_child(pause_btn)
	# Bila teks lebih lebar dari 70 px, tepi kanan tetap di x=630.
	pause_btn.reset_size()
	pause_btn.position.x = 630.0 - pause_btn.size.x
	# Ikon Ulangi di kiri Jeda, setinggi dan sejajar (scripts/retry_button.gd).
	_retry_button = RetryButton.add_beside(_hud_layer, pause_btn, _confirm_retry)

	_freeze_label = UI.label("", 18, Color("bfe8ff"), HORIZONTAL_ALIGNMENT_CENTER)
	_freeze_label.size = Vector2(600, 30)
	_freeze_label.position = Vector2(20, 66)
	_freeze_label.visible = false
	_hud_layer.add_child(_freeze_label)

	_tutorial_label = UI.label("", 15, Color("eef2e6"), HORIZONTAL_ALIGNMENT_CENTER, 520)
	_tutorial_label.position = Vector2(60, 44)
	_tutorial_label.size = Vector2(520, 40)
	_add_hud_outline(_tutorial_label)
	_hud_layer.add_child(_tutorial_label)


func _add_hud_outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.72))
	l.add_theme_constant_override("outline_size", 5)


func _card_text() -> String:
	if GameState.equipped_card == "":
		return "Kartu: -"
	var card: Dictionary = GameState.CARDS.get(GameState.equipped_card, {})
	return "Kartu: %s" % String(card.get("name", GameState.equipped_card))


func _show_tutorial(text: String) -> void:
	_tutorial_label.text = text
	_tutorial_label.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_tutorial_label, "modulate:a", 1.0, 0.3)
	tw.tween_interval(2.4)
	tw.tween_property(_tutorial_label, "modulate:a", 0.0, 0.5)


func _update_hud() -> void:
	_time_label.text = "Waktu: %d" % ceili(time_left)
	_coin_label.text = "Koin: %d" % run_coins


func _collect_coin(amount := 1) -> void:
	run_coins += amount
	_update_hud()
	AudioManager.play_sfx(&"pickup")


func _show_floating_text(text: String, color := Color("ffe9a8")) -> void:
	var l := UI.label(text, 15, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.size = Vector2(360, 26)
	l.position = Vector2(140, 100)
	_add_hud_outline(l)
	l.modulate.a = 0.0
	_hud_layer.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(l, "position:y", l.position.y - 30.0, 1.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


# ----------------------------------------------------------------- proses --

func _process(delta: float) -> void:
	if _paused or _game_over_open:
		return
	if _freeze_left > 0.0:
		_freeze_left = move_toward(_freeze_left, 0.0, delta)
		_freeze_label.visible = true
		_freeze_label.text = "Kartu Freeze aktif! Waktu berhenti %d detik..." % ceili(_freeze_left)
		if _freeze_left <= 0.0:
			_freeze_label.visible = false
		return
	_game_tick(delta)
	time_left -= delta
	_update_hud()
	if time_left <= 0.0:
		time_left = 0.0
		_update_hud()
		_time_up()


func _absorb_hit() -> bool:
	## true bila serangan ditahan oleh kartu (jangan dianggap kena).
	if _protect_hits > 0:
		_protect_hits -= 1
		var card_name := "Tameng" if GameState.equipped_card == "invincible" else "Perlindungan"
		_show_floating_text("Kartu %s menahan serangan!" % card_name)
		return true
	return false


# ----------------------------------------------------------------- selesai --

func _finish(won: bool, stars := 1, score := 0.0) -> void:
	if _paused:
		return
	_paused = true
	if not won:
		# Gagal: ke layar hasil dengan banner kalah. Tanpa koin dan tanpa
		# status "saved" (sama seperti sebelumnya); pemain tetap boleh ke kuis.
		_game_over_open = true
		GameState.last_run = {
			"biome": GameState.current_biome,
			"won": false,
			"stars": 0,
			"score": score,
			"raw_coins": run_coins,
			"coins": 0,
			"bonus_note": "",
		}
		GameState.change_scene("res://scenes/results.tscn")
		return
	var mult := GameState.coin_multiplier()
	var final_coins := int(round(float(run_coins) * mult))
	GameState.last_run = {
		"biome": GameState.current_biome,
		"won": true,
		"stars": stars,
		"score": score,
		"raw_coins": run_coins,
		"coins": final_coins,
		"bonus_note": GameState.multiplier_note(),
	}
	GameState.mark_biome_saved(GameState.current_biome)
	GameState.add_coins(final_coins)
	GameState.change_scene("res://scenes/results.tscn")


func _on_retry() -> void:
	get_tree().reload_current_scene()


## Ikon Ulangi di HUD: game dijeda (tanpa menu Jeda) selama konfirmasi
## "Ulangi level ini?". Ya = _on_retry() (sama dengan tombol Ulangi lama),
## Batal / Esc = lanjut main.
func _confirm_retry() -> void:
	if _game_over_open or _leaving or _paused or _confirm_open():
		return
	_paused = true
	_on_pause_opened()
	_confirm_popup = ConfirmPopup.open(_hud_layer, RetryButton.CONFIRM_MESSAGE, _retry_level)
	_confirm_popup.tree_exited.connect(_on_retry_confirm_closed)


func _retry_level() -> void:
	_leaving = true
	_on_retry()


func _on_retry_confirm_closed() -> void:
	if _leaving or not is_inside_tree():
		return
	_paused = false
	_on_pause_closed()


func _leave_to_map() -> void:
	_leaving = true
	GameState.change_scene("res://scenes/map.tscn")


func _leave_to_main_menu() -> void:
	_leaving = true
	GameState.go_to_main_menu()


# ------------------------------------------------------------------- pause --

func _set_paused(paused: bool) -> void:
	if _game_over_open or _leaving:
		return
	if paused and not _paused:
		AudioManager.play_sfx(&"ui_popup")
	_paused = paused
	if _pause_menu == null:
		_pause_menu = _build_pause_menu()
		_hud_layer.add_child(_pause_menu)
	_pause_menu.visible = paused
	if paused:
		_on_pause_opened()
	else:
		_on_pause_closed()


func _build_pause_menu() -> Control:
	var root := Control.new()
	UI.full_rect(root)
	root.add_child(UI.dim(Color(0, 0, 0, 0.6)))

	var box := UI.panel_box(Vector2(320, 0))
	UI.center_control(box)
	root.add_child(box)

	var v := UI.vbox(10)
	box.add_child(v)
	v.add_child(UI.label("Istirahat sejenak", 20, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER))

	var resume := UI.button("Lanjutkan", 16)
	resume.pressed.connect(_set_paused.bind(false))
	v.add_child(resume)

	# Ulangi tidak lagi di sini: ikon di HUD (kiri Jeda), lihat _confirm_retry().
	var settings_btn := UI.button("Pengaturan", 16)
	settings_btn.pressed.connect(_open_settings)
	v.add_child(settings_btn)

	var exit_btn := UI.button("Keluar ke Peta", 16)
	exit_btn.pressed.connect(_confirm_leave.bind(_leave_to_map))
	v.add_child(exit_btn)

	var menu_btn := UI.button("Menu Utama", 16)
	menu_btn.pressed.connect(_confirm_leave.bind(_leave_to_main_menu))
	v.add_child(menu_btn)

	root.visible = false
	return root


## Pengaturan dari menu Jeda: game tetap jeda, menu Jeda disembunyikan selama
## popup terbuka lalu tampil lagi saat popup ditutup (X, Esc, klik di luar).
func _open_settings() -> void:
	if _settings_open():
		return
	_pause_menu.visible = false
	_settings_popup = SettingsPopup.open(_hud_layer)
	_settings_popup.closed.connect(func() -> void:
		if _paused and _pause_menu != null:
			_pause_menu.visible = true)


func _settings_open() -> bool:
	return _settings_popup != null and is_instance_valid(_settings_popup)


## Konfirmasi keluar (Ya / Batal), sama untuk "Keluar ke Peta" dan "Menu Utama".
func _confirm_leave(on_yes: Callable) -> void:
	if _confirm_open():
		return
	_confirm_popup = ConfirmPopup.open(_hud_layer, ConfirmPopup.LEAVE_MESSAGE, on_yes)


func _confirm_open() -> bool:
	return _confirm_popup != null and is_instance_valid(_confirm_popup)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		# Popup Pengaturan menutup dirinya sendiri (kembali ke menu Jeda).
		if _settings_open():
			return
		# Esc/P saat konfirmasi terbuka = Batal, menu Jeda tetap tampil.
		if _confirm_open() and not _leaving:
			_confirm_popup.queue_free()
			return
		_set_paused(not _paused)
