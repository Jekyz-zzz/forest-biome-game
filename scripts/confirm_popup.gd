class_name ConfirmPopup
extends RefCounted
## Popup konfirmasi Ya / Batal yang dipakai bersama oleh menu Jeda
## (explore dan semua mini-game) untuk "Keluar ke Peta" dan "Menu Utama",
## ikon Ulangi di HUD (RetryButton.CONFIRM_MESSAGE), dan tombol "Menu Utama"
## di peta (map.gd). Satu fungsi untuk semua supaya tampilannya pasti seragam.

## Teks konfirmasi keluar (sesuai storyboard).
const LEAVE_MESSAGE := "Kalau keluar sekarang, progres game ini tidak tersimpan. Yakin?"


## Tampilkan popup di `parent` (mis. CanvasLayer HUD) dan kembalikan root-nya.
## Batal menutup popup. Ya menonaktifkan kedua tombol lalu memanggil
## `on_yes`; popup tetap tampil karena scene akan berganti (fade).
## Tutup manual dengan `queue_free()` pada root yang dikembalikan.
static func open(parent: Node, message: String, on_yes: Callable) -> Control:
	var root := Control.new()
	root.name = "ConfirmPopup"
	UI.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE  # klik ditahan oleh dim
	root.add_child(UI.dim(Color(0, 0, 0, 0.7)))

	var box := UI.panel_box(Vector2(360, 0))
	UI.center_control(box)
	root.add_child(box)

	var v := UI.vbox(12)
	box.add_child(v)
	v.add_child(UI.label(message, 15, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 320))

	var yes := UI.button("Ya", 15)
	v.add_child(yes)
	var no := UI.button("Batal", 15)
	v.add_child(no)

	yes.pressed.connect(func() -> void:
		yes.disabled = true
		no.disabled = true
		on_yes.call())
	no.pressed.connect(root.queue_free)

	parent.add_child(root)
	AudioManager.play_sfx(&"ui_modal")
	return root
