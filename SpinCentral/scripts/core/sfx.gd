extends Node
## Sound effects. Each sound is made in code (SfxSynth) in the style picked for it in the Sound
## Lab, or loaded from a file in audio/sfx_library. The picks live in audio/sound_choices.json
## (shipped with the game), overridden on a test machine by user://sound_choices.json.

const CHOICES_RES := "res://audio/sound_choices.json"
const CHOICES_USER := "user://sound_choices.json"

var _streams := {}
var _coin_n := 1
var _choices := {}
var _preview: AudioStreamPlayer
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _rng := RandomNumberGenerator.new()

## Background music: one quiet loop per place (lobby, volt, magma), made by tools/make_music.gd.
const MUSIC_DB := -17.0
var _music: AudioStreamPlayer
var _music_id := ""
var _duck_until := 0.0


## Every sound is normalised to this peak, then the master bus limiter keeps stacked
## sounds (coins over a fanfare) loud without distorting.
const PEAK := 0.95
## Mix levels relative to full volume: UI ticks stay in the background, wins are the loudest.
const LEVEL_DB := {
	"click": -9.0, "deny": -6.0, "coin": -5.0, "coins": -3.0, "coin_pile": -1.0, "spin": -5.0, "stop": -3.0, "charge": -5.0,
	"zap": -2.0, "win": -2.0, "levelup": -2.0, "tease": -2.0, "tick": -8.0, "lava": -1.0,
	"tab": -8.0, "swipe": -11.0, "reward": -3.0,
	"volt_spin": -5.0, "volt_stop": -4.0, "volt_core": -2.0, "volt_near": -4.0, "volt_tease": -3.0, "volt_link": -2.0,
	"volt_charge": -7.0, "volt_cell": -12.0, "volt_overload": 0.0, "volt_retrigger": -2.0, "volt_win": -3.0,
}
## A machine's own versions of shared sounds (Volt Grid swaps the win sounds while it's open).
var swaps := {}


func _ready() -> void:
	_rng.seed = 7
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.3
	limiter.pre_gain_db = 3.0
	AudioServer.add_bus_effect(0, limiter)
	for i in 20:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_preview = AudioStreamPlayer.new()
	add_child(_preview)
	_choices = _load_choices()
	# Making the sounds takes about half a second, so it happens on a background thread while
	# the app starts up instead of freezing the first screen. play() stays silent until it's done.
	_build_started = Time.get_ticks_msec()
	_build_task = WorkerThreadPool.add_task(_build_in_background, true, "sounds")


var _sounds_ready := false
var _build_started := 0
var _build_task := -1


## The app (or a test script) closing while the sounds are still being made waits for them first,
## so the background thread never touches a freed node.
func _exit_tree() -> void:
	if _build_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_build_task)
		_build_task = -1


func _build_in_background() -> void:
	var synth := SfxSynth.new(_rng.randi())
	var made := {}
	for s in SfxSynth.SOUNDS:
		var id := String(s["id"])
		var key := choice(id)
		if not key.begins_with("file:"): # files load on the main thread, below
			made[id] = synth.make(id, key)
	_made = made
	_built.call_deferred()


var _made := {}


func _built() -> void:
	if _build_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_build_task)
		_build_task = -1
	for id in _made:
		_install(id, _made[id])
	_made = {}
	for s in SfxSynth.SOUNDS:
		var key := choice(String(s["id"]))
		if key.begins_with("file:"):
			_install(String(s["id"]), SfxSynth.new().make(String(s["id"]), key))
	_sounds_ready = true
	if OS.is_debug_build():
		print("sounds built in %d ms (in the background)" % (Time.get_ticks_msec() - _build_started))


func _install(id: String, streams: Array[AudioStream]) -> void:
	if streams.is_empty():
		return
	if id == "coin":
		_coin_n = streams.size()
		for k in streams.size():
			_streams["coin%d" % k] = streams[k]
	_streams[id] = streams[0]


# ---------------------------------------------------------------- choosing sounds (Sound Lab)

## The style picked for a sound (an SfxSynth option key, or "file:<path>").
func choice(id: String) -> String:
	var key := String(_choices.get(id, ""))
	if key == "" or (key.begins_with("file:") and not FileAccess.file_exists(key.substr(5)) and not ResourceLoader.exists(key.substr(5))):
		return SfxSynth.default_option(id)
	return key


## Uses a style from now on (and remembers it). Test builds also save it into the project, so the
## picks ship with the game.
func set_choice(id: String, key: String, streams: Array[AudioStream]) -> void:
	_choices[id] = key
	_install(id, streams)
	var text := JSON.stringify(_choices, "\t", true)
	var fu := FileAccess.open(CHOICES_USER, FileAccess.WRITE)
	if fu:
		fu.store_string(text)
	if OS.is_debug_build() and DirAccess.dir_exists_absolute("res://audio"): # fails quietly where res:// is read-only
		var fr := FileAccess.open(CHOICES_RES, FileAccess.WRITE)
		if fr:
			fr.store_string(text + "\n")


func _load_choices() -> Dictionary:
	var out := {}
	for path in [CHOICES_RES, CHOICES_USER]:
		if FileAccess.file_exists(path):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if typeof(d) == TYPE_DICTIONARY:
				out.merge(d, true)
	return out


## Plays a sound for the Sound Lab (stops the last preview).
func preview(stream: AudioStream, id: String = "") -> void:
	_preview.stop()
	_preview.stream = stream
	_preview.volume_db = float(LEVEL_DB.get(id, 0.0))
	_preview.play()


func stop_preview() -> void:
	_preview.stop()


## True once the start-up sounds have been made (the loading screen waits for it).
func is_ready() -> bool:
	return _sounds_ready


## Switches the background music, crossfading from whatever was playing.
func music(id: String) -> void:
	if id == _music_id:
		return
	_music_id = id
	var old := _music
	_music = null
	if old:
		var out := create_tween()
		out.tween_property(old, "volume_db", -60.0, 0.9)
		out.tween_callback(old.queue_free)
	var path := "res://audio/music/%s.wav" % id
	if not ResourceLoader.exists(path):
		return
	var s: AudioStreamWAV = load(path)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(round(s.get_length() * s.mix_rate))
	_music = AudioStreamPlayer.new()
	_music.stream = s
	_music.volume_db = -60.0
	add_child(_music)
	if _music_on():
		_music.play()


## Lowers the music for a while (big wins, the Magma Wheel) so the moment's sounds lead.
func duck_music(seconds: float) -> void:
	_duck_until = maxf(_duck_until, Time.get_ticks_msec() / 1000.0 + seconds)


func _music_on() -> bool:
	return bool(GameState.settings.get("music", true))


func _process(delta: float) -> void:
	if _music == null:
		return
	var on := _music_on()
	if on and not _music.playing:
		_music.play()
	elif not on and _music.playing:
		_music.stop()
	# fades in when a track starts, dips while ducked, comes back after
	var target := MUSIC_DB - (10.0 if Time.get_ticks_msec() / 1000.0 < _duck_until else 0.0)
	_music.volume_db = move_toward(_music.volume_db, target, delta * (40.0 if _music.volume_db < -40.0 else 14.0))


func play(id: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	id = String(swaps.get(id, id))
	if not _sounds_ready or not GameState.settings.get("sound", true) or not _streams.has(id):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stop()
	var key := id
	if id == "coin": # a different coin each time, so fast payouts never sound robotic
		key = "coin%d" % randi_range(0, _coin_n - 1)
	p.stream = _streams.get(key, _streams[id])
	p.set_meta("id", id)
	p.pitch_scale = pitch
	p.volume_db = volume_db + float(LEVEL_DB.get(id, 0.0))
	p.play()


## Cuts off any of these sounds still playing, so a big moment (a Vault slamming down) is heard clean.
func silence(ids: Array) -> void:
	for p in _players:
		if p.playing and ids.has(String(p.get_meta("id", ""))):
			var tw := create_tween()
			tw.tween_property(p, "volume_db", p.volume_db - 30.0, 0.05)
			tw.tween_callback(p.stop)
