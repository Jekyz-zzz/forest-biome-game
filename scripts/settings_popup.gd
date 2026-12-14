class_name SettingsPopup
extends Control
## Popup Pengaturan (musik / efek suara) yang dipakai ulang di menu utama
## dan peta. Buka lewat `SettingsPopup.open(parent)`; popup menghapus
## dirinya sendiri saat tombol Tutup ditekan.
##
## Popup memakai theme global (assets/ui_theme.tres) secara eksplisit,
## supaya tampilannya sama persis walau scene induknya punya theme sendiri.
## Judul memakai font judul (Hey Comic); label status memakai font teks.

const SCENE_PATH := "res://scenes/settings_popup.tscn"
const THEME_PATH := "res://assets/ui_theme.tres"
## Ukuran font judul PENGATURAN.
const TITLE_FONT_SIZE := 28

## Ikon pengaturan suara: [nyala (tanpa coret), mati (dicoret)].
const SOUND_ICONS := {
	"music": ["res://assets/ui/buttons/btn_sound.png", "res://assets/ui/buttons/btn_mute_music.png"],
	"sfx": ["res://assets/ui/buttons/btn_speaker.png", "res://assets/ui/buttons/btn_mute_sound.png"],
}
## Ukuran tampil ikon (sama untuk semua ikon, apa pun ukuran file-nya).
const SOUND_ICON_SIZE := Vector2(36, 36)
## Ikon "mati" sedikit diredupkan; penanda utamanya gambar coret.
const ICON_OFF_TINT := Color(1, 1, 1, 0.75)


## Buat popup dan tambahkan ke `parent` (mis. root menu, atau Overlay peta).
static func open(parent: Node) -> SettingsPopup:
	var popup := (load(SCENE_PATH) as PackedScene).instantiate() as SettingsPopup
	parent.add_child(popup)
	return popup


func _ready() -> void:
	theme = load(THEME_PATH) as Theme
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # klik ditahan oleh Dim
	_build()
	AudioManager.play_sfx(&"ui_modal")


func _build() -> void:
	add_child(UI.dim())
	var box := UI.panel_box(Vector2(280, 0))
	UI.center_control(box)
	add_child(box)

	var v := UI.vbox(12)
	box.add_child(v)
	v.add_child(_title("PENGATURAN"))

	v.add_child(_make_toggle("Musik", "music"))
	v.add_child(_make_toggle("Efek Suara", "sfx"))

	var close := UI.button("Tutup", 16)
	close.pressed.connect(queue_free)
	v.add_child(close)


func _title(text: String) -> Label:
	var l := UI.label(text, TITLE_FONT_SIZE, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	l.theme_type_variation = &"TitleLabel"  # font judul (Hey Comic)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.06, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	return l


## Baris pengaturan: tombol ikon (toggle) + label status.
## Tombol "pressed" = suara nyala.
func _make_toggle(text: String, key: String) -> Control:
	var row := UI.hbox(10)

	var icon := TextureButton.new()
	icon.toggle_mode = true
	icon.ignore_texture_size = true
	icon.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.custom_minimum_size = SOUND_ICON_SIZE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.set_meta("icons", SOUND_ICONS[key])
	icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	icon.button_pressed = bool(GameState.settings.get(key, true))
	row.add_child(icon)

	var status := UI.label("", 16, UI.CREAM)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(status)

	_show_toggle_state(icon, status, text, icon.button_pressed)
	icon.set_meta(&"sfx", &"ui_toggle")
	icon.toggled.connect(_on_toggle.bind(key))
	icon.toggled.connect(func(on: bool) -> void: _show_toggle_state(icon, status, text, on))
	UI.add_hover_motion(icon)
	return row


func _show_toggle_state(icon: TextureButton, status: Label, text: String, on: bool) -> void:
	status.text = "%s: %s" % [text, "Nyala" if on else "Mati"]
	var paths: Array = icon.get_meta("icons", [])
	if paths.size() == 2:
		icon.texture_normal = load(paths[0] if on else paths[1]) as Texture2D
	icon.modulate = Color.WHITE if on else ICON_OFF_TINT


func _on_toggle(on: bool, key: String) -> void:
	GameState.settings[key] = on
	GameState.save_game()
	AudioManager.apply_settings()
