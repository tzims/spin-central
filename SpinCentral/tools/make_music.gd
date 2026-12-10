extends SceneTree
## Composes the background music loops and saves them as .wav files in res://audio/music.
## Run once (the game loads the saved files): godot --headless --path SpinCentral --script res://tools/make_music.gd
## Every track is a whole number of bars and wraps its tail onto its start, so it loops seamlessly.

const RATE := 22050
const TAIL := 4.0 ## seconds of echo and release rendered past the loop end, folded back to the start

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://audio/music"))
	for id in ["magma", "volt", "lobby"]:
		var t0 := Time.get_ticks_msec()
		var buf: PackedFloat32Array = call("_" + id)
		_save(id, buf)
		print("%s: %.1f s of music in %d ms" % [id, buf.size() / float(RATE), Time.get_ticks_msec() - t0])
	quit()


# ---------------------------------------------------------------- tracks

## Magma Vaults: a slow, warm forge groove in D minor. Low drone, dark pads, a soft hammer-drum,
## distant anvil clinks, echoing kalimba notes and the odd lava bubble.
func _magma() -> PackedFloat32Array:
	_rng.seed = 51
	var beat := 60.0 / 76.0
	var bar := beat * 4.0
	var loop := bar * 16.0
	var main := _buf(loop + TAIL)
	var plucks := _buf(loop + TAIL)
	var chords := [[38, [50, 53, 57]], [34, [46, 50, 53]], [36, [48, 52, 55]], [33, [45, 48, 52]],
		[38, [50, 53, 57]], [43, [55, 58, 62]], [34, [46, 50, 53]], [33, [45, 49, 52]]]
	_add(main, 0.0, _drone(_midi(26), loop + 1.0, 0.16), 1.0)
	for k in chords.size():
		var ch: Array = chords[k]
		var t := k * bar * 2.0
		for n in ch[1]:
			_add(main, t, _pad(_midi(n), bar * 2.0 + 1.2, 0.055, 700.0), 1.0)
		_add(main, t, _bass(_midi(int(ch[0])), beat * 1.6, 0.2), 1.0)
		_add(main, t + bar, _bass(_midi(int(ch[0])), beat * 1.2, 0.14), 1.0)
		# kalimba: a few notes per bar from the chord and the D minor pentatonic
		var scale := [62, 65, 67, 69, 72, 74]
		for b in 2:
			var picks := _rng.randi_range(2, 4)
			var used := {}
			for p in picks:
				var slot := _rng.randi_range(0, 7)
				if used.has(slot):
					continue
				used[slot] = true
				var tones: Array = ch[1]
				var note: int = (int(tones[_rng.randi_range(0, 2)]) + 12) if _rng.randf() < 0.55 else int(scale[_rng.randi_range(0, scale.size() - 1)])
				_add(plucks, t + b * bar + slot * beat * 0.5, _pluck(_midi(note), 1.6, 0.13 + _rng.randf() * 0.05), 1.0)
	for b in 16:
		var t := b * bar
		_add(main, t, _tom(0.32), 1.0)
		_add(main, t + beat * 2.5, _tom(0.17), 1.0)
		if b % 4 == 3:
			_add(main, t + beat * 3.5, _tom(0.14), 1.0)
		if b % 2 == 1:
			_add(main, t + beat * 3.0, _anvil(_rng.randf_range(1150.0, 1350.0), 0.05), 1.0)
	for k in 26:
		_add(main, _rng.randf() * loop, _bubble(0.025), 1.0)
	_echo(plucks, beat * 0.75, 0.38)
	_mix_into(main, plucks, 1.0)
	return _finish(main, loop, 0.7)


## Volt Grid: soft synthwave in A minor. Pulsing bass, a shimmering arpeggio, light hats.
func _volt() -> PackedFloat32Array:
	_rng.seed = 7
	var beat := 0.6
	var bar := beat * 4.0
	var loop := bar * 16.0
	var main := _buf(loop + TAIL)
	var arp := _buf(loop + TAIL)
	var chords := [[45, [57, 60, 64]], [41, [53, 57, 60]], [48, [55, 60, 64]], [43, [55, 59, 62]]]
	for k in 8:
		var ch: Array = chords[k % 4]
		var t := k * bar * 2.0
		for n in ch[1]:
			_add(main, t, _pad(_midi(n), bar * 2.0 + 0.8, 0.045, 1300.0), 1.0)
		for e in 16:
			var accent := 1.0 if e % 2 == 0 else 0.7
			_add(main, t + e * beat * 0.5, _synth_bass(_midi(int(ch[0])), beat * 0.42, 0.16 * accent), 1.0)
		var tones: Array = ch[1]
		var pattern := [0, 1, 2, 3, 2, 1, 0, 1] if k < 4 else [0, 2, 1, 3, 2, 3, 1, 2]
		for s in 32:
			var step: int = pattern[s % pattern.size()]
			var note: int = int(tones[step % 3]) + 12 * (1 + step / 3)
			_add(arp, t + s * beat * 0.25, _blip(_midi(note), 0.35, 0.05 + 0.02 * float(s % 4 == 0)), 1.0)
	for b in 16:
		var t := b * bar
		_add(main, t, _kick(0.26), 1.0)
		_add(main, t + beat * 2.0, _kick(0.2), 1.0)
		for e in 4:
			_add(main, t + beat * (e + 0.5), _hat(0.035), 1.0)
	_echo(arp, beat * 0.75, 0.32)
	_mix_into(main, arp, 1.0)
	return _finish(main, loop, 0.7)


## The lobby: a relaxed lounge groove in C major. Electric piano, round bass, a few bell notes.
func _lobby() -> PackedFloat32Array:
	_rng.seed = 23
	var beat := 60.0 / 92.0
	var bar := beat * 4.0
	var loop := bar * 16.0
	var main := _buf(loop + TAIL)
	var bells := _buf(loop + TAIL)
	var chords := [[48, [52, 55, 59, 62]], [45, [52, 55, 57, 60]], [50, [53, 57, 60, 64]], [43, [53, 55, 59, 62]]]
	for k in 8:
		var ch: Array = chords[k % 4]
		var t := k * bar * 2.0
		var root := int(ch[0])
		for b in 2:
			var tb := t + b * bar
			for n in ch[1]:
				_add(main, tb, _epiano(_midi(n), beat * 1.3, 0.045), 1.0)
				_add(main, tb + beat * 1.5, _epiano(_midi(n), beat * 0.9, 0.03), 1.0)
			_add(main, tb, _bass(_midi(root), beat * 0.9, 0.2), 1.0)
			_add(main, tb + beat * 2.0, _bass(_midi(root + 7), beat * 0.9, 0.15), 1.0)
			if b == 1:
				_add(main, tb + beat * 3.5, _bass(_midi(root + 5), beat * 0.4, 0.11), 1.0)
			_add(main, tb, _kick(0.14), 1.0)
			for e in 8:
				_add(main, tb + e * beat * 0.5, _shaker(0.022 if e % 2 == 0 else 0.032), 1.0)
		var scale := [72, 74, 76, 79, 81, 84]
		for p in _rng.randi_range(2, 4):
			_add(bells, t + _rng.randi_range(0, 15) * beat * 0.5, _bell(_midi(int(scale[_rng.randi_range(0, scale.size() - 1)])), 1.8, 0.06), 1.0)
	_echo(bells, beat * 0.75, 0.35)
	_mix_into(main, bells, 1.0)
	return _finish(main, loop, 0.68)


# ---------------------------------------------------------------- voices

func _midi(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


func _buf(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * RATE))
	return b


func _env(t: float, dur: float, attack: float, release: float) -> float:
	return minf(1.0, t / maxf(attack, 0.0001)) * clampf((dur - t) / maxf(release, 0.0001), 0.0, 1.0)


## A warm pad: three slightly detuned saws through a soft low-pass, slow to swell and fade.
func _pad(f: float, dur: float, amp: float, cutoff: float) -> PackedFloat32Array:
	var b := _buf(dur)
	var ph := [_rng.randf(), _rng.randf(), _rng.randf()]
	var det := [1.0, 1.004, 0.996]
	var y := 0.0
	var y2 := 0.0
	var k := 1.0 - exp(-TAU * cutoff / RATE)
	for i in b.size():
		var t := float(i) / RATE
		var s := 0.0
		for v in 3:
			ph[v] = fposmod(float(ph[v]) + f * float(det[v]) / RATE, 1.0)
			s += float(ph[v]) * 2.0 - 1.0
		y += k * (s / 3.0 - y)
		y2 += k * (y - y2)
		b[i] = y2 * amp * _env(t, dur, 1.1, 1.2) * (0.85 + 0.15 * sin(TAU * 0.3 * t))
	return b


## A low drone that slowly breathes.
func _drone(f: float, dur: float, amp: float) -> PackedFloat32Array:
	var b := _buf(dur)
	var ph := 0.0
	var y := 0.0
	var k := 1.0 - exp(-TAU * 220.0 / RATE)
	for i in b.size():
		var t := float(i) / RATE
		ph = fposmod(ph + f / RATE, 1.0)
		var s := sin(TAU * ph) + 0.5 * sin(TAU * ph * 2.0) + 0.3 * (ph * 2.0 - 1.0)
		y += k * (s - y)
		b[i] = y * amp * (0.7 + 0.3 * sin(TAU * t / 25.0)) * minf(1.0, t / 0.5)
	return b


## A round, soft bass note.
func _bass(f: float, dur: float, amp: float) -> PackedFloat32Array:
	var b := _buf(dur)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph = fposmod(ph + f / RATE, 1.0)
		var s := sin(TAU * ph) + 0.25 * sin(TAU * ph * 2.0)
		b[i] = s * amp * _env(t, dur, 0.01, 0.08) * (0.65 + 0.35 * exp(-t * 4.0))
	return b


## A plucky synth bass for the Volt Grid pulse.
func _synth_bass(f: float, dur: float, amp: float) -> PackedFloat32Array:
	var b := _buf(dur)
	var ph := 0.0
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph = fposmod(ph + f / RATE, 1.0)
		var k := 1.0 - exp(-TAU * (180.0 + 900.0 * exp(-t * 14.0)) / RATE)
		y += k * ((ph * 2.0 - 1.0) - y)
		b[i] = y * amp * _env(t, dur, 0.004, 0.04)
	return b


## A kalimba-like pluck: bright at first, ringing down.
func _pluck(f: float, dur: float, amp: float) -> PackedFloat32Array:
	var b := _buf(dur)
	for i in b.size():
		var t := float(i) / RATE
		var s := sin(TAU * f * t) * exp(-t * 3.2) + 0.35 * sin(TAU * f * 2.0 * t) * exp(-t * 9.0) + 0.12 * sin(TAU * f * 5.4 * t) * exp(-t * 22.0)
		b[i] = s * amp * minf(1.0, t / 0.003)
	return b


## A short synth blip for arpeggios.
func _blip(f: float, dur: float, amp: float) -> PackedFloat32Array:
	var b := _buf(dur)
	for i in b.size():
		var t := float(i) / RATE
		var tri := asin(sin(TAU * f * t)) * 0.6366
		b[i] = (tri * 0.7 + 0.3 * sin(TAU * f * 2.0 * t)) * amp * exp(-t * 11.0) * minf(1.0, t / 0.002)
	return b


## An electric piano: a sine body with a little bell-like tine.
func _epiano(f: float, dur: float, amp: float) -> PackedFloat32Array:
	var b := _buf(dur)
	for i in b.size():
		var t := float(i) / RATE
		var s := sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t) * exp(-t * 5.0) + 0.18 * sin(TAU * f * 4.01 * t) * exp(-t * 12.0)
		b[i] = s * amp * exp(-t * 1.6) * _env(t, dur, 0.006, 0.12)
	return b


## A soft bell.
func _bell(f: float, dur: float, amp: float) -> PackedFloat32Array:
	var b := _buf(dur)
	for i in b.size():
		var t := float(i) / RATE
		var s := sin(TAU * f * t) * exp(-t * 2.2) + 0.4 * sin(TAU * f * 2.76 * t) * exp(-t * 4.5) + 0.2 * sin(TAU * f * 5.4 * t) * exp(-t * 8.0)
		b[i] = s * amp * minf(1.0, t / 0.004)
	return b


## A deep, padded hammer-drum.
func _tom(amp: float) -> PackedFloat32Array:
	var b := _buf(0.7)
	var ph := 0.0
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += lerpf(48.0, 86.0, exp(-t * 18.0)) / RATE
		y += 0.05 * (_rng.randf_range(-1.0, 1.0) - y)
		b[i] = (sin(TAU * ph) * exp(-t * 5.0) + y * 2.0 * exp(-t * 30.0)) * amp
	return b


func _kick(amp: float) -> PackedFloat32Array:
	var b := _buf(0.4)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += lerpf(45.0, 120.0, exp(-t * 25.0)) / RATE
		b[i] = sin(TAU * ph) * exp(-t * 9.0) * amp
	return b


func _hat(amp: float) -> PackedFloat32Array:
	var b := _buf(0.08)
	var prev := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := _rng.randf_range(-1.0, 1.0)
		b[i] = (w - prev) * amp * exp(-t * 45.0)
		prev = w
	return b


func _shaker(amp: float) -> PackedFloat32Array:
	var b := _buf(0.12)
	var y := 0.0
	var prev := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := _rng.randf_range(-1.0, 1.0)
		y += 0.45 * ((w - prev) - y)
		prev = w
		b[i] = y * amp * minf(1.0, t / 0.015) * exp(-t * 28.0)
	return b


## A far-off anvil strike: metallic partials, quiet.
func _anvil(f: float, amp: float) -> PackedFloat32Array:
	var b := _buf(1.4)
	var ratios := [1.0, 2.76, 5.4, 8.93]
	var decays := [3.0, 5.0, 8.0, 12.0]
	for i in b.size():
		var t := float(i) / RATE
		var s := 0.0
		for k in 4:
			s += sin(TAU * f * float(ratios[k]) * t) * exp(-t * float(decays[k])) / (1.0 + k)
		b[i] = s * amp * minf(1.0, t / 0.001)
	return b


## A lava bubble popping: a tiny rising blip.
func _bubble(amp: float) -> PackedFloat32Array:
	var b := _buf(0.09)
	var ph := 0.0
	var f0 := _rng.randf_range(160.0, 260.0)
	for i in b.size():
		var t := float(i) / RATE
		ph += lerpf(f0, f0 * 3.0, t / 0.09) / RATE
		b[i] = sin(TAU * ph) * amp * sin(PI * t / 0.09)
	return b


# ---------------------------------------------------------------- mixing

func _add(dst: PackedFloat32Array, at: float, src: PackedFloat32Array, gain: float) -> void:
	var off := int(at * RATE)
	var n := mini(src.size(), dst.size() - off)
	for i in n:
		dst[off + i] += src[i] * gain


func _mix_into(dst: PackedFloat32Array, src: PackedFloat32Array, gain: float) -> void:
	for i in mini(dst.size(), src.size()):
		dst[i] += src[i] * gain


## Feedback echo, darkened a little each repeat.
func _echo(b: PackedFloat32Array, delay: float, fb: float) -> void:
	var d := int(delay * RATE)
	var y := 0.0
	for i in range(d, b.size()):
		y += 0.5 * (b[i - d] - y)
		b[i] += y * fb


## Folds the tail onto the start (seamless loop), then levels it gently.
func _finish(b: PackedFloat32Array, loop: float, peak: float) -> PackedFloat32Array:
	var n := int(loop * RATE)
	var out := b.slice(0, n)
	for i in range(n, b.size()):
		out[i - n] += b[i]
	var top := 0.0001
	for s in out:
		top = maxf(top, absf(s))
	var g := 1.4 / top
	for i in out.size():
		out[i] = tanh(out[i] * g) / tanh(1.4) * peak
	return out


func _save(id: String, b: PackedFloat32Array) -> void:
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	w.save_to_wav("res://audio/music/%s.wav" % id)
