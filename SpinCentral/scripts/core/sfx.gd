extends Node
## Sound effects, synthesised at start-up so the prototype needs no audio files.
## These are placeholders tuned to feel snappy; they can be swapped for designed
## sounds later by loading .wav/.ogg files into _streams with the same names.

const RATE := 22050

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _rng := RandomNumberGenerator.new()


## Every sound is normalised to this peak, then the master bus limiter keeps stacked
## sounds (coins over a fanfare) loud without distorting.
const PEAK := 0.95
## Mix levels relative to full volume: UI ticks stay in the background, wins are the loudest.
const LEVEL_DB := {
	"click": -9.0, "deny": -6.0, "coin": -7.0, "spin": -5.0, "stop": -3.0, "charge": -5.0,
	"zap": -2.0, "win": -2.0, "levelup": -2.0, "tease": -2.0,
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
	_build()


func play(id: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not GameState.settings.get("sound", true) or not _streams.has(id):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stop()
	p.stream = _streams[id]
	p.pitch_scale = pitch
	p.volume_db = volume_db + float(LEVEL_DB.get(id, 0.0))
	p.play()


func _build() -> void:
	_streams["click"] = _wav(_tone(0.045, 1300.0, 900.0, 70.0, 0.25))
	_streams["deny"] = _wav(_mix(_tone(0.09, 300.0, 280.0, 25.0, 0.3, 0.4), _tone(0.14, 210.0, 190.0, 18.0, 0.3, 0.4), 0.09))
	_streams["spin"] = _wav(_whoosh(0.32, 0.3))
	var stop := _mix(_tone(0.14, 240.0, 90.0, 28.0, 0.55, 0.3), _noise(0.03, 0.22, 160.0), 0.0)
	_streams["stop"] = _wav(_mix(stop, _tone(0.04, 2600.0, 2600.0, 120.0, 0.12), 0.0))
	_streams["zap"] = _wav(_zap(0.34))
	_streams["charge"] = _wav(_tone(0.3, 380.0, 1400.0, 5.0, 0.22, 0.35, 22.0))
	_streams["coin"] = _wav(_mix(_tone(0.07, 1976.0, 1976.0, 45.0, 0.16), _tone(0.1, 2637.0, 2637.0, 35.0, 0.16), 0.035))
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


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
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
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
