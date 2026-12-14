class_name RetryButton
extends RefCounted
## Ikon Ulangi di HUD explore dan semua mini-game (pengganti tombol "Ulangi"
## di menu Jeda). Letaknya di kiri tombol Jeda, setinggi dan sejajar dengannya.
## Klik = konfirmasi "Ulangi level ini?" (ConfirmPopup, Ya / Batal); scene
## pemakai menjeda game selama konfirmasi terbuka.
## Hover / tekan sama dengan tombol gambar lain (UI.image_button).

const ICON_PATH := "res://assets/ui/results/btn_retry.png"
const CONFIRM_MESSAGE := "Ulangi level ini?"
const TOOLTIP := "Ulangi"
## Jarak ikon ke tombol Jeda (px desain). Cukup lebar supaya keduanya tidak
## bersentuhan saat membesar (hover maks. 6%).
const GAP := 6.0


## Buat ikon di `parent`, di kiri `pause_btn` (posisi dan ukuran tombol Jeda
## harus sudah final). Kembalikan tombolnya.
static func add_beside(parent: Node, pause_btn: Control, on_press: Callable) -> TextureButton:
	var side := pause_btn.size.y
	var b := UI.image_button(load(ICON_PATH) as Texture2D, side, TOOLTIP)
	b.name = "RetryButton"
	# Tanpa fokus: Spasi/Enter (lompat, lanjut gelembung) tidak menekan ikon ini.
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(pause_btn.position.x - GAP - side, pause_btn.position.y)
	b.pressed.connect(on_press)
	# Area sentuh 44 px (UI.TOUCH_MIN) diperluas ke kiri seperlunya supaya tidak
	# masuk ke tombol Jeda yang hanya berjarak GAP px.
	var grow := maxf(0.0, (UI.TOUCH_MIN - side) * 0.5)
	b.set(&"hit_shift", Vector2(minf(0.0, GAP - grow), 0.0))
	parent.add_child(b)
	return b
