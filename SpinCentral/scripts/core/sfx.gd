extends Node
## Sound effects, synthesised at start-up so the prototype needs no audio files.
## These are placeholders tuned to feel snappy; they can be swapped for designed
## sounds later by loading .wav/.ogg files into _streams with the same names.

const RATE := 22050
## Coins are made at full quality: their ring sits above what 22 kHz can hold.
const COIN_RATE := 44100
const COIN_VARIANTS := 8

var _streams := {}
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
}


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
	_build()
	_built.call_deferred()


func _built() -> void:
	if _build_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_build_task)
		_build_task = -1
	_sounds_ready = true
	if OS.is_debug_build():
		print("sounds built in %d ms (in the background)" % (Time.get_ticks_msec() - _build_started))
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--export_sounds="): # test builds: save sounds as .wav to listen to
				for k in ["coin0", "coin5", "coins", "coin_pile", "bigwin", "tease"]:
					(_streams[k] as AudioStreamWAV).save_to_wav(a.substr(16) + "/" + k + ".wav")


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
	if not _sounds_ready or not GameState.settings.get("sound", true) or not _streams.has(id):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stop()
	var key := id
	if id == "coin": # a different real-sounding coin each time, so fast payouts never sound robotic
		key = "coin%d" % randi_range(0, COIN_VARIANTS - 1)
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


func _build() -> void:
	_streams["click"] = _wav(_tone(0.045, 1300.0, 900.0, 70.0, 0.25))
	_streams["deny"] = _wav(_mix(_tone(0.09, 300.0, 280.0, 25.0, 0.3, 0.4), _tone(0.14, 210.0, 190.0, 18.0, 0.3, 0.4), 0.09))
	_streams["spin"] = _wav(_whoosh(0.32, 0.3))
	var stop := _mix(_tone(0.14, 240.0, 90.0, 28.0, 0.55, 0.3), _noise(0.03, 0.22, 160.0), 0.0)
	_streams["stop"] = _wav(_mix(stop, _tone(0.04, 2600.0, 2600.0, 120.0, 0.12), 0.0))
	_streams["zap"] = _wav(_zap(0.34))
	_streams["charge"] = _wav(_tone(0.3, 380.0, 1400.0, 5.0, 0.22, 0.35, 22.0))
	_build_coins()
	_streams["win"] = _wav(_arp([1046.5, 1318.5, 1568.0, 2093.0], 0.06, 0.28, 13.0, 0.2))
	_streams["levelup"] = _wav(_arp([784.0, 1046.5, 1318.5, 1568.0, 2093.0], 0.08, 0.5, 6.0, 0.2))
	var big := _arp([523.3, 659.3, 784.0, 1046.5, 1318.5, 1568.0, 2093.0], 0.07, 0.4, 7.0, 0.18)
	for f in [523.3, 659.3, 784.0]:
		big = _mix(big, _tone(1.4, f, f, 2.2, 0.09, 0.5), 0.45)
	_streams["bigwin"] = _wav(_mix(big, _boom(0.9), 0.0))
	# Mega fanfare: two rising arpeggios over a bass hit and a held chord.
	var mega := _mix(_boom(1.2), _arp([392.0, 523.3, 659.3, 784.0, 1046.5, 1318.5, 1568.0, 2093.0, 2637.0], 0.075, 0.5, 5.0, 0.18), 0.0)
	mega = _mix(mega, _arp([523.3, 659.3, 784.0, 1046.5, 1318.5, 1568.0, 2093.0], 0.06, 0.6, 4.0, 0.16), 0.7)
	for f in [523.3, 659.3, 784.0, 1046.5]:
		mega = _mix(mega, _tone(2.2, f, f, 1.4, 0.08, 0.6, 6.0), 1.1)
	_streams["megawin"] = _wav(mega)
	_streams["overload"] = _wav(_mix(_mix(_riser(1.0), _zap(0.5), 0.95), _boom(1.0), 0.95))
	# A Volt Core landing: deep thump plus a bright shimmer.
	_streams["wild_land"] = _wav(_mix(_boom(0.35), _arp([1568.0, 2093.0, 2637.0], 0.03, 0.25, 12.0, 0.12), 0.02))
	# Near-miss build-up while the last reels spin on.
	_streams["tease"] = _wav(_mix(_riser(1.1), _tone(1.1, 220.0, 440.0, 0.8, 0.12, 0.4, 9.0), 0.0))
	_streams["retrigger"] = _wav(_mix(_arp([784.0, 1046.5, 1568.0], 0.07, 0.4, 7.0, 0.22), _boom(0.5), 0.0))
	# A heavy Vault door slamming down: deep body thump, a dull iron clank, a puff of grit.
	var thud := _mix(_tone(0.45, 105.0, 38.0, 7.0, 1.0, 0.45), _rumble(0.18, 0.55), 0.0)
	thud = _mix(thud, _tone(0.22, 520.0, 470.0, 18.0, 0.22, 0.9), 0.004)
	_streams["thud"] = _wav(_mix(thud, _noise(0.06, 0.18, 60.0), 0.0))
	# A wheel peg flicking the pointer.
	_streams["tick"] = _wav(_mix(_tone(0.035, 2300.0, 1600.0, 140.0, 0.35), _noise(0.012, 0.3, 420.0), 0.0))
	# Lava pouring: a low boom, then a bubbling rumble.
	_streams["lava"] = _wav(_mix(_boom(1.1), _rumble(1.8, 0.7), 0.05))


# ---------------------------------------------------------------- coins

## A metal coin strike: a bright ring of inharmonic partials (how a small metal disc vibrates),
## each fading at its own rate, with a sharp click at the moment of impact.
func _coin_strike(f0: float, amp: float, dur: float = 0.55) -> PackedFloat32Array:
	var n := int(dur * COIN_RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var ratios := [1.0, 1.52, 2.27, 2.84, 3.61, 4.43]
	var gains := [1.0, 0.75, 0.55, 0.38, 0.26, 0.16]
	var decays := [7.0, 11.0, 16.0, 22.0, 29.0, 38.0]
	for k in ratios.size():
		var f: float = f0 * ratios[k] * _rng.randf_range(0.995, 1.005)
		if f > COIN_RATE * 0.45:
			continue
		var g: float = gains[k] * amp
		var d: float = decays[k] * _rng.randf_range(0.85, 1.15)
		# fast sine (two-term recurrence) and an envelope multiplied down each sample
		var w := TAU * f / COIN_RATE
		var k2 := 2.0 * cos(w)
		var ph := _rng.randf() * TAU
		var y1 := sin(ph - w)
		var y2 := sin(ph - 2.0 * w)
		var env := g
		var fall := exp(-d / COIN_RATE)
		var stop := mini(n, int(7.0 / d * COIN_RATE)) # until it has faded to silence
		for i in stop:
			var y := k2 * y1 - y2
			y2 = y1
			y1 = y
			b[i] += y * env
			env *= fall
	# impact click: a few milliseconds of bright (high-passed) noise
	var prev := 0.0
	for i in mini(n, int(0.004 * COIN_RATE)):
		var w := _rng.randf_range(-1.0, 1.0)
		b[i] += (w - prev) * amp * 0.9 * (1.0 - float(i) / (0.004 * COIN_RATE))
		prev = w
	# soften the very first samples so the click isn't harsh
	for i in mini(n, 24):
		b[i] *= float(i) / 24.0
	return b


func _cmix(a: PackedFloat32Array, b: PackedFloat32Array, offset: float, gain: float = 1.0) -> PackedFloat32Array:
	var off := int(offset * COIN_RATE)
	var out := a.duplicate()
	if out.size() < off + b.size():
		out.resize(off + b.size())
	for i in b.size():
		out[off + i] += b[i] * gain
	return out


## One coin landing on a counter: the strike, then a quieter bounce or two.
func _coin_clink(f0: float) -> PackedFloat32Array:
	var c := _coin_strike(f0, 1.0)
	var t := _rng.randf_range(0.035, 0.07)
	c = _cmix(c, _coin_strike(f0 * _rng.randf_range(0.99, 1.01), 0.45, 0.35), t)
	if _rng.randf() < 0.6:
		c = _cmix(c, _coin_strike(f0, 0.18, 0.25), t + _rng.randf_range(0.025, 0.045))
	return c


## A spill of coins over dur seconds: many clinks, thick at the start then thinning out.
func _coin_spill(bank: Array, count: int, dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in count:
		var p := _rng.randf()
		var t := dur * p * p
		var gain := lerpf(1.0, 0.35, float(k) / count) * _rng.randf_range(0.6, 1.0)
		out = _cmix(out, bank.pick_random(), t, gain)
	return out


func _build_coins() -> void:
	var bank := []
	for k in COIN_VARIANTS:
		var clink := _coin_clink(lerpf(2300.0, 3700.0, float(k) / (COIN_VARIANTS - 1)))
		bank.append(clink)
		_streams["coin%d" % k] = _wav(clink, COIN_RATE)
	_streams["coin"] = _streams["coin0"]
	_streams["coins"] = _wav(_coin_spill(bank, 9, 0.45), COIN_RATE) # small win: a handful of coins
	_streams["coin_pile"] = _wav(_coin_spill(bank, 34, 1.5), COIN_RATE) # big win: a pile pouring out


func _buf(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * RATE))
	return b


## Sine tone gliding f0->f1 with exponential decay. `harm` adds overtones, `trem` tremolo Hz.
func _tone(dur: float, f0: float, f1: float, decay: float, amp: float, harm: float = 0.0, trem: float = 0.0) -> PackedFloat32Array:
	var b := _buf(dur)
	var phase := 0.0
	var n := b.size()
	for i in n:
		var t := float(i) / RATE
		phase += TAU * lerpf(f0, f1, float(i) / n) / RATE
		var s := sin(phase) + harm * (0.5 * sin(phase * 2.0) + 0.25 * sin(phase * 3.0))
		var env := exp(-t * decay) * minf(1.0, t * 600.0) * minf(1.0, float(n - i) / 60.0)
		if trem > 0.0:
			env *= 0.75 + 0.25 * sin(TAU * trem * t)
		b[i] = s * env * amp
	return b


func _noise(dur: float, amp: float, decay: float) -> PackedFloat32Array:
	var b := _buf(dur)
	for i in b.size():
		b[i] = _rng.randf_range(-1.0, 1.0) * amp * exp(-float(i) / RATE * decay)
	return b


func _whoosh(dur: float, amp: float) -> PackedFloat32Array:
	var b := _buf(dur)
	var y := 0.0
	var n := b.size()
	for i in n:
		var p := float(i) / n
		var k := lerpf(0.02, 0.3, p)
		y += k * (_rng.randf_range(-1.0, 1.0) - y)
		b[i] = y * sin(PI * p) * amp * 2.5
	return b


func _zap(dur: float) -> PackedFloat32Array:
	var b := _buf(dur)
	var phase := 0.0
	var n := b.size()
	for i in n:
		var t := float(i) / RATE
		phase += (75.0 + _rng.randf_range(-25.0, 25.0)) / RATE
		var saw := fposmod(phase, 1.0) * 2.0 - 1.0
		var crackle := 1.0 if sin(TAU * 38.0 * t) > -0.2 else 0.25
		var hiss := _rng.randf_range(-1.0, 1.0) * 0.35
		var sweep := sin(TAU * lerpf(1900.0, 500.0, float(i) / n) * t) * 0.25
		b[i] = (saw * 0.5 + hiss + sweep) * crackle * exp(-t * 7.0) * minf(1.0, t * 500.0) * 0.3
	return b


func _riser(dur: float) -> PackedFloat32Array:
	var b := _buf(dur)
	var phase := 0.0
	var n := b.size()
	for i in n:
		var p := float(i) / n
		phase += lerpf(60.0, 560.0, p * p) / RATE
		var saw := fposmod(phase, 1.0) * 2.0 - 1.0
		b[i] = (saw * 0.6 + _rng.randf_range(-1.0, 1.0) * 0.25 * p) * p * 0.35
	return b


## Low, bubbling rumble (filtered noise with a slow wobble).
func _rumble(dur: float, amp: float) -> PackedFloat32Array:
	var b := _buf(dur)
	var y := 0.0
	var n := b.size()
	for i in n:
		var p := float(i) / n
		var t := float(i) / RATE
		y += 0.035 * (_rng.randf_range(-1.0, 1.0) - y)
		var bub := 0.65 + 0.35 * sin(TAU * 6.5 * t + sin(TAU * 1.3 * t) * 3.0)
		b[i] = y * bub * amp * 7.0 * minf(1.0, t * 25.0) * minf(1.0, (1.0 - p) * 4.0)
	return b


## Bass hit: a fast pitch drop with a little noise at the start.
func _boom(dur: float) -> PackedFloat32Array:
	return _mix(_tone(dur, 140.0, 38.0, 4.5, 0.9, 0.3), _noise(0.05, 0.25, 70.0), 0.0)


func _arp(freqs: Array, gap: float, note_len: float, decay: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in freqs.size():
		out = _mix(out, _tone(note_len, freqs[k], freqs[k], decay, amp, 0.45), gap * k)
	return out


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, offset: float) -> PackedFloat32Array:
	var off := int(offset * RATE)
	var out := a.duplicate()
	if out.size() < off + b.size():
		out.resize(off + b.size())
	for i in b.size():
		out[off + i] += b[i]
	return out


func _wav(samples: PackedFloat32Array, rate: int = RATE) -> AudioStreamWAV:
	var peak := 0.0001
	for s in samples:
		peak = maxf(peak, absf(s))
	var gain := PEAK / peak
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w
