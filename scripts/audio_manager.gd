extends Node
## AudioManager (autoload): musik latar, efek suara (SFX), dan voice over.
##
## File dicari lewat ID tanpa ekstensi:
##   res://assets/audio/music/<id>   musik latar (diputar berulang)
##   res://assets/audio/sfx/<id>     efek suara pendek
##   res://assets/audio/voice/<id>   voice over
## Ekstensi .ogg, .wav, dan .mp3 sama-sama dikenali, jadi untuk mengganti suara
## cukup timpa file dengan nama (ID) yang sama.
##
## Bus (default_bus_layout.tres): Music, SFX, Voice.
## Slider "Musik" di popup Pengaturan mengatur bus Music; slider "Efek Suara"
## mengatur SFX dan Voice. Volume 0-100 disimpan di GameState.settings (ikut
## tersimpan di save); 0 = bus dibisukan. Lihat set_volume / toggle_mute.
##
## Musik dipilih otomatis setiap kali scene berganti (lihat SCENE_MUSIC).
## Semua tombol otomatis berbunyi klik; ganti bunyinya per tombol dengan
## `tombol.set_meta(&"sfx", &"pickup")`, atau `&""` untuk tanpa bunyi.

const AUDIO_DIR := "res://assets/audio"
const EXTENSIONS := ["ogg", "wav", "mp3"]
const BUSES := ["Music", "SFX", "Voice"]

const MUSIC_FADE := 0.6
const QUIZ_MUSIC_DB := -6.0
const SILENT_DB := -60.0
const SFX_PLAYERS := 8

## Musik tiap scene (nama file scene tanpa .tscn): [ID musik, volume dB].
## "{biome}" diganti GameState.current_biome. Scene yang tidak tercantum
## (peta, toko) tanpa musik.
const SCENE_MUSIC := {
	"main_menu": ["bgm_menu", 0.0],
	# intro memutar video yang audionya sudah menyatu (tanpa BGM terpisah).
	"explore": ["bgm_{biome}", 0.0],
	"minigame_fire": ["bgm_{biome}", 0.0],
	"minigame_trash": ["bgm_{biome}", 0.0],
	"minigame_runner": ["bgm_runner", 0.0],
	"results": ["bgm_{biome}", 0.0],
	"quiz": ["bgm_{biome}", QUIZ_MUSIC_DB],
}

## Detik mulai musik, sekaligus titik kembali saat loop (loop_offset).
## Musik yang tidak tercantum mulai dan loop dari detik 0.
## bgm_sabana: 0–29,3 dtk berisi suara hewan yang ramai, jadi dilewati.
## (File-nya berakhir di 260,35 dtk, sebelum suara hewan di bagian akhir.)
## Kalau file musiknya diganti, perbarui/hapus angkanya di sini.
const MUSIC_LOOP_START := {
	"bgm_sabana": 29.3,
}

const BUTTON_SFX_META := &"sfx"
const BUTTON_HOVER_SFX_META := &"hover_sfx"
const DEFAULT_BUTTON_SFX := &"ui_click"
## Kosong = tanpa suara hover. Isi mis. &"ui_hover" kalau mau aktif.
const DEFAULT_BUTTON_HOVER_SFX := &""

## Cadangan SFX yang filenya belum ada: dipakai tanpa warning. Begitu file
## aslinya ditaruh di assets/audio/sfx/, file itu yang otomatis dipakai.
## "" = diam dulu (menunggu file dari tim audio).
const SFX_FALLBACKS := {
	"buy": "pickup",
	"buy_fail": "quiz_wrong",
	"card_equip": "pickup",
	"card_unequip": "swoosh",
	"fire_loop": "",
	"fire_extinguish": "",
	# Belum ada file kicau burung; sementara pakai notification.wav.
	"bird_chirp": "notification",
	# Belum ada file hover khusus; sementara pakai ui_toggle.
	"ui_hover": "ui_toggle",
}

const LOOP_FADE := 0.25

## Penyesuaian volume per file (dB), untuk menyamakan kerasnya file dari tim
## audio tanpa mengubah file-nya. Kunci = "<kategori>/<nama file tanpa
## ekstensi>", mis. "sfx/card_equip", "voice/intro_1", "music/bgm_hujan".
## Berlaku untuk semua play_* (sfx, jingle, loop, musik, voice). Hanya file
## itu sendiri: kalau yang diputar cadangannya (SFX_FALLBACKS), tidak diubah.
## Ukur dengan ffmpeg (ebur128, LUFS) dan jaga puncak hasilnya <= -1 dB.
const FILE_VOLUME_DB := {
	# -26,3 LUFS, puncak -10,8 dB -> -19,4 LUFS, puncak -4,2 dB: di antara
	# card_unequip (-24) dan pickup (-15,9), supaya pasang/lepas tidak timpang.
	"sfx/card_equip": 6.0,
}

## Selama voice over berjalan (atau dijeda), bus Music dikecilkan sebanyak ini
## supaya suara narator tidak tertutup musik (musik explore rata-rata 4-5 dB
## lebih keras dari voice). Kembali normal setelah voice selesai/dihentikan.
const MUSIC_DUCK_DB := -10.0
const MUSIC_DUCK_FADE := 0.3

## Jenis volume di popup Pengaturan -> bus yang diaturnya.
const VOLUME_BUSES := {
	"music": ["Music"],
	"sfx": ["SFX", "Voice"],
}
const VOLUME_STEP := 10

## File audio yang diminta tapi tidak ditemukan ("kategori/id"), dicatat sekali.
var missing: PackedStringArray = []

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music: AudioStreamPlayer
var _music_id := &""
var _voice: AudioStreamPlayer
var _jingle: AudioStreamPlayer
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
## Suara latar berulang di bus SFX (mis. api), satu player per ID.
var _loops: Dictionary = {}
var _cache: Dictionary = {}
## Voice over yang sudah diputar otomatis di sesi ini (lihat play_voice_once).
var _heard: Dictionary = {}
## Voice over sedang dijeda (menu Jeda) dan posisinya saat dijeda.
var _voice_paused := false
var _voice_paused_at := 0.0
## Musik sedang dikecilkan karena voice over (lihat _update_music_duck).
var _ducked := false
var _duck_db := 0.0
var _duck_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_music_a = _make_player("Music")
	_music_b = _make_player("Music")
	_music = _music_a
	_voice = _make_player("Voice")
	_jingle = _make_player("SFX")
	for i in SFX_PLAYERS:
		_sfx.append(_make_player("SFX"))
	apply_settings()
	get_tree().node_added.connect(_on_node_added)
	# Scene pertama (menu utama, atau scene yang dijalankan dengan F6) sudah
	# masuk tree sebelum _ready ini, jadi node_added tidak menangkap tombolnya.
	_hook_existing_buttons.call_deferred()
	get_tree().scene_changed.connect(_on_scene_changed)
	_watch_scene_exit.call_deferred()  # scene pertama (menu utama)


func _process(_delta: float) -> void:
	_update_music_duck()


## Kecilkan bus Music selama voice over berjalan atau dijeda, kembalikan
## setelahnya. Memakai volume bus (bukan player), jadi tidak bentrok dengan
## fade musik antar-scene.
func _update_music_duck() -> void:
	var want := is_voice_playing()
	if want == _ducked:
		return
	_ducked = want
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(_set_music_duck, _duck_db, MUSIC_DUCK_DB if want else 0.0, MUSIC_DUCK_FADE)


## Ducking ditambahkan di atas volume slider Musik (bukan menimpanya).
func _set_music_duck(db: float) -> void:
	_duck_db = db
	_set_bus_volume("Music", get_volume("music"), _duck_db)


## true selama musik dikecilkan karena voice over (dipakai script tes).
func is_music_ducked() -> bool:
	return _ducked


# ---------------------------------------------------------------- setting --

## Terapkan volume Musik / Efek Suara dari GameState.settings ke bus.
## Dipanggil saat game dibuka dan setiap kali volume diubah (set_volume).
func apply_settings() -> void:
	for kind in VOLUME_BUSES:
		for bus_name in VOLUME_BUSES[kind]:
			_set_bus_volume(bus_name, get_volume(kind), _duck_db if bus_name == "Music" else 0.0)


## Volume "music" atau "sfx", 0-100.
func get_volume(kind: String) -> int:
	return int(GameState.settings.get(kind + "_volume", 100))


## Ubah volume (dibulatkan ke kelipatan 10, 0-100), simpan ke save, lalu
## terapkan ke bus. Volume di atas 0 diingat untuk toggle_mute.
func set_volume(kind: String, percent: int) -> void:
	var v := clampi(snappedi(percent, VOLUME_STEP), 0, 100)
	if v == get_volume(kind):
		return
	GameState.settings[kind + "_volume"] = v
	if v > 0:
		GameState.settings[kind + "_last"] = v
	GameState.save_game()
	apply_settings()


## Ikon di sebelah slider: bisukan, atau kembalikan volume terakhir sebelum bisu.
func toggle_mute(kind: String) -> void:
	if get_volume(kind) > 0:
		set_volume(kind, 0)
	else:
		set_volume(kind, maxi(int(GameState.settings.get(kind + "_last", 100)), VOLUME_STEP))


## Persen slider -> dB. Kurva kuadrat supaya tiap langkah 10% terdengar
## kira-kira sama besar (50% = -12 dB, 10% = -40 dB). 0 = bisu.
static func volume_to_db(percent: int) -> float:
	if percent <= 0:
		return SILENT_DB
	var x := clampf(percent / 100.0, 0.0, 1.0)
	return linear_to_db(x * x)


# ------------------------------------------------------------------ musik --

## Putar musik berulang. Kalau ID yang sama sedang diputar, hanya volumenya
## yang disesuaikan (lagu tidak diulang dari awal).
func play_music(id: StringName, volume_db := 0.0) -> void:
	if id == _music_id and _music.playing:
		_fade(_music, volume_db + _file_gain(_music.stream), MUSIC_FADE)
		return
	var stream := _load("music", id)
	stop_music()
	if stream == null:
		return
	var start := float(MUSIC_LOOP_START.get(String(id), 0.0))
	_set_loop(stream, start)
	_music = _music_b if _music == _music_a else _music_a
	_music.stream = stream
	_music.volume_db = SILENT_DB
	_music.play(start)
	_music_id = id
	_fade(_music, volume_db + _file_gain(stream), MUSIC_FADE)


func stop_music(fade := MUSIC_FADE) -> void:
	_music_id = &""
	for p in [_music_a, _music_b]:
		if p.playing:
			_fade(p, SILENT_DB, fade, true)


# -------------------------------------------------------------------- sfx --

## Putar efek suara. `delay` (detik) untuk menunda, mis. menunggu fade scene.
func play_sfx(id: StringName, delay := 0.0) -> void:
	if delay > 0.0:
		get_tree().create_timer(delay, true).timeout.connect(play_sfx.bind(id))
		return
	var stream := _load("sfx", id)
	if stream == null:
		return
	var p := _free_sfx_player()
	p.stream = stream
	p.volume_db = _file_gain(stream)
	p.play()


## Putar efek suara paling lama `max_length` detik. Kalau file lebih panjang,
## bagian akhirnya di-fade out lewat kode (file aslinya tidak dipotong).
func play_jingle(id: StringName, max_length := 3.0, fade := 0.8) -> void:
	var stream := _load("sfx", id)
	if stream == null:
		return
	stop_jingle()
	_jingle.stream = stream
	_jingle.volume_db = _file_gain(stream)
	_jingle.play()
	if stream.get_length() > max_length:
		var tw := _fade(_jingle, SILENT_DB, fade, true, maxf(max_length - fade, 0.0))
		tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func stop_jingle() -> void:
	_kill_fade(_jingle)
	_jingle.stop()


## Putar suara latar berulang (bus SFX) atau, kalau sudah berjalan, ubah
## volumenya dengan halus. Diam kalau filenya belum ada.
func play_loop(id: StringName, volume_db := 0.0) -> void:
	var p: AudioStreamPlayer = _loops.get(id)
	if p != null and p.playing and not p.has_meta(&"stopping"):
		_fade(p, volume_db + _file_gain(p.stream), LOOP_FADE)
		return
	var stream := _load("sfx", id)
	if stream == null:
		return
	_set_loop(stream)
	if p == null:
		p = _make_player("SFX")
		_loops[id] = p
	p.remove_meta(&"stopping")
	if not p.playing:
		p.stream = stream
		p.volume_db = SILENT_DB
		p.play()
	_fade(p, volume_db + _file_gain(p.stream), LOOP_FADE)


func stop_loop(id: StringName, fade := LOOP_FADE) -> void:
	var p: AudioStreamPlayer = _loops.get(id)
	if p != null and p.playing:
		p.set_meta(&"stopping", true)
		_fade(p, SILENT_DB, fade, true)


func stop_all_loops() -> void:
	for id in _loops:
		stop_loop(id)


# ------------------------------------------------------------------ voice --

## Putar voice over; voice yang sedang berjalan dihentikan dulu.
func play_voice(id: StringName) -> void:
	stop_voice()
	var stream := _load("voice", id)
	if stream == null:
		return
	_voice.stream = stream
	_voice.volume_db = _file_gain(stream)
	_voice.play()


## Putar voice over hanya kalau belum pernah diputar lewat fungsi ini selama
## game dibuka (tidak disimpan ke save).
func play_voice_once(id: StringName) -> void:
	if _heard.has(id):
		return
	_heard[id] = true
	play_voice(id)


func stop_voice() -> void:
	_voice.stop()
	_voice.stream_paused = false
	_voice_paused = false


## Jeda voice over di posisinya (menu Jeda). Lanjutkan dengan resume_voice().
## Tidak berbuat apa-apa bila tidak ada voice yang diputar.
func pause_voice() -> void:
	if _voice_paused or not _voice.playing:
		return
	_voice_paused_at = _voice.get_playback_position()
	_voice_paused = true
	_voice.stream_paused = true


## Lanjutkan voice over yang dijeda dari posisi yang sama.
func resume_voice() -> void:
	if not _voice_paused:
		return
	_voice_paused = false
	_voice.stream_paused = false
	if not _voice.playing:
		_voice.play(_voice_paused_at)


## true selama voice over berjalan atau sedang dijeda (belum selesai).
func is_voice_playing() -> bool:
	return _voice_paused or _voice.playing


func is_voice_paused() -> bool:
	return _voice_paused


## Posisi voice over yang sedang diputar atau dijeda (detik).
func voice_position() -> float:
	if _voice_paused:
		return _voice_paused_at
	return _voice.get_playback_position() if _voice.playing else 0.0


## Lompatkan voice over yang sedang diputar ke detik tertentu.
func seek_voice(seconds: float) -> void:
	if _voice.playing and not _voice_paused:
		_voice.seek(maxf(seconds, 0.0))


## true bila voice over tidak terdengar (volume Efek Suara 0).
func is_voice_muted() -> bool:
	var idx := AudioServer.get_bus_index("Voice")
	return idx != -1 and AudioServer.is_bus_mute(idx)


## Panjang voice over dalam detik (0 kalau file tidak ada).
func voice_length(id: StringName) -> float:
	var stream := _load("voice", id)
	return stream.get_length() if stream != null else 0.0


func has_voice(id: StringName) -> bool:
	return id != &"" and _load("voice", id) != null


# ---------------------------------------------------------------- sinyal --

## Voice over dan jingle berhenti saat scene ditinggalkan. (Tidak di
## _on_scene_changed: sinyal itu datang setelah _ready scene baru, jadi voice
## yang baru dimulai scene baru ikut terhenti.)
func _watch_scene_exit() -> void:
	var scene := get_tree().current_scene
	if scene != null and not scene.tree_exiting.is_connected(_on_scene_exiting):
		scene.tree_exiting.connect(_on_scene_exiting)


func _on_scene_exiting() -> void:
	stop_voice()
	stop_jingle()
	stop_all_loops()


func _on_scene_changed() -> void:
	_watch_scene_exit()
	var scene := get_tree().current_scene
	var key := "" if scene == null else scene.scene_file_path.get_file().get_basename()
	if not SCENE_MUSIC.has(key):
		stop_music()
		return
	var entry: Array = SCENE_MUSIC[key]
	var id := String(entry[0]).replace("{biome}", GameState.current_biome)
	play_music(StringName(id), float(entry[1]))


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_hook_button(node as BaseButton)


func _hook_existing_buttons() -> void:
	for node in get_tree().root.find_children("*", "BaseButton", true, false):
		_hook_button(node as BaseButton)


func _hook_button(button: BaseButton) -> void:
	if button.has_meta(&"_audio_hooked"):
		return
	button.set_meta(&"_audio_hooked", true)
	button.pressed.connect(_on_button_pressed.bind(button))
	button.mouse_entered.connect(_on_button_hovered.bind(button))


func _on_button_pressed(button: BaseButton) -> void:
	var id := StringName(button.get_meta(BUTTON_SFX_META, DEFAULT_BUTTON_SFX))
	if id != &"":
		play_sfx(id)


func _on_button_hovered(button: BaseButton) -> void:
	if button.disabled:
		return
	var id := StringName(button.get_meta(BUTTON_HOVER_SFX_META, DEFAULT_BUTTON_HOVER_SFX))
	if id != &"":
		play_sfx(id)


# ----------------------------------------------------------------- helper --

func _load(category: String, id: StringName) -> AudioStream:
	var key := "%s/%s" % [category, id]
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStream = null
	for ext in EXTENSIONS:
		var path := "%s/%s.%s" % [AUDIO_DIR, key, ext]
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
			break
	if stream == null and category == "sfx" and SFX_FALLBACKS.has(String(id)):
		var fallback := String(SFX_FALLBACKS[String(id)])
		_cache[key] = null if fallback == "" else _load("sfx", StringName(fallback))
		return _cache[key]
	if stream == null:
		missing.append(key)
		push_warning("[AudioManager] file audio tidak ditemukan: %s/%s.(ogg|wav|mp3)" % [AUDIO_DIR, key])
	_cache[key] = stream
	return stream


## Penyesuaian dB file ini dari FILE_VOLUME_DB (0 kalau tidak tercantum).
func _file_gain(stream: AudioStream) -> float:
	if stream == null:
		return 0.0
	var path := stream.resource_path  # res://assets/audio/sfx/card_equip.mp3
	var key := "%s/%s" % [path.get_base_dir().get_file(), path.get_file().get_basename()]
	return float(FILE_VOLUME_DB.get(key, 0.0))


## `offset` = detik tujuan saat loop kembali (bukan ke detik 0).
func _set_loop(stream: AudioStream, offset := 0.0) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
		(stream as AudioStreamOggVorbis).loop_offset = offset
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
		(stream as AudioStreamMP3).loop_offset = offset
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = int(offset * wav.mix_rate)
		wav.loop_end = int(wav.get_length() * wav.mix_rate)


func _free_sfx_player() -> AudioStreamPlayer:
	for p in _sfx:
		if not p.playing:
			return p
	# Semua sedang dipakai: timpa yang paling lama.
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	return p


func _make_player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _fade(
	p: AudioStreamPlayer, to_db: float, time: float, stop_after := false, delay := 0.0
) -> Tween:
	_kill_fade(p)
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(p, "volume_db", to_db, time)
	if stop_after:
		tw.tween_callback(p.stop)
	p.set_meta(&"fade", tw)
	return tw


func _kill_fade(p: AudioStreamPlayer) -> void:
	if not p.has_meta(&"fade"):
		return
	var old: Tween = p.get_meta(&"fade")
	if old != null and old.is_valid():
		old.kill()


## Pengaman kalau default_bus_layout.tres hilang: buat bus yang belum ada.
func _ensure_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, &"Master")


func _set_bus_volume(bus_name: String, percent: int, extra_db := 0.0) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, percent <= 0)
	AudioServer.set_bus_volume_db(idx, volume_to_db(percent) + extra_db)
