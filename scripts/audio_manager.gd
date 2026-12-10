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
## Toggle "Musik" membisukan bus Music; toggle "Efek Suara" membisukan SFX dan
## Voice. Nilainya diambil dari GameState.settings (ikut tersimpan di save).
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
## (menu utama, intro, peta, toko) tanpa musik.
const SCENE_MUSIC := {
	"explore": ["bgm_{biome}", 0.0],
	"minigame_fire": ["bgm_{biome}", 0.0],
	"minigame_trash": ["bgm_{biome}", 0.0],
	"minigame_runner": ["bgm_runner", 0.0],
	"results": ["bgm_{biome}", 0.0],
	"quiz": ["bgm_{biome}", QUIZ_MUSIC_DB],
}

const BUTTON_SFX_META := &"sfx"
const DEFAULT_BUTTON_SFX := &"ui_click"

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
var _cache: Dictionary = {}
## Voice over yang sudah diputar otomatis di sesi ini (lihat play_voice_once).
var _heard: Dictionary = {}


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
	get_tree().scene_changed.connect(_on_scene_changed)
	_watch_scene_exit.call_deferred()  # scene pertama (menu utama)


# ---------------------------------------------------------------- setting --

## Terapkan toggle Musik / Efek Suara dari GameState.settings ke bus.
## Dipanggil saat game dibuka dan setiap kali toggle di popup Setting ditekan.
func apply_settings() -> void:
	var music_on := bool(GameState.settings.get("music", true))
	var sfx_on := bool(GameState.settings.get("sfx", true))
	_set_bus_mute("Music", not music_on)
	_set_bus_mute("SFX", not sfx_on)
	_set_bus_mute("Voice", not sfx_on)


# ------------------------------------------------------------------ musik --

## Putar musik berulang. Kalau ID yang sama sedang diputar, hanya volumenya
## yang disesuaikan (lagu tidak diulang dari awal).
func play_music(id: StringName, volume_db := 0.0) -> void:
	if id == _music_id and _music.playing:
		_fade(_music, volume_db, MUSIC_FADE)
		return
	var stream := _load("music", id)
	stop_music()
	if stream == null:
		return
	_set_loop(stream)
	_music = _music_b if _music == _music_a else _music_a
	_music.stream = stream
	_music.volume_db = SILENT_DB
	_music.play()
	_music_id = id
	_fade(_music, volume_db, MUSIC_FADE)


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
	p.play()


## Putar efek suara paling lama `max_length` detik. Kalau file lebih panjang,
## bagian akhirnya di-fade out lewat kode (file aslinya tidak dipotong).
func play_jingle(id: StringName, max_length := 3.0, fade := 0.8) -> void:
	var stream := _load("sfx", id)
	if stream == null:
		return
	stop_jingle()
	_jingle.stream = stream
	_jingle.volume_db = 0.0
	_jingle.play()
	if stream.get_length() > max_length:
		var tw := _fade(_jingle, SILENT_DB, fade, true, maxf(max_length - fade, 0.0))
		tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func stop_jingle() -> void:
	_kill_fade(_jingle)
	_jingle.stop()


# ------------------------------------------------------------------ voice --

## Putar voice over; voice yang sedang berjalan dihentikan dulu.
func play_voice(id: StringName) -> void:
	stop_voice()
	var stream := _load("voice", id)
	if stream == null:
		return
	_voice.stream = stream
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
		(node as BaseButton).pressed.connect(_on_button_pressed.bind(node))


func _on_button_pressed(button: BaseButton) -> void:
	var id := StringName(button.get_meta(BUTTON_SFX_META, DEFAULT_BUTTON_SFX))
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
	if stream == null:
		missing.append(key)
		push_warning("[AudioManager] file audio tidak ditemukan: %s/%s.(ogg|wav|mp3)" % [AUDIO_DIR, key])
	_cache[key] = stream
	return stream


func _set_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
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


func _set_bus_mute(bus_name: String, mute: bool) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx != -1:
		AudioServer.set_bus_mute(idx, mute)
