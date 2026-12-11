class_name MagmaWheel
extends Control
## The Magma Wheel, shown when 3+ Lava Wilds land. The prize is already settled by the server;
## this spins the wheel to it. Each slice's size is its exact chance (MagmaMath.WHEEL).
## Usage: var w := MagmaWheel.new(); host.add_child(w); await w.run(segment, bet, auto)

const SPIN_TIME := 3.5 ## tap while it spins to land it straight away
const TURNS := 3
const BULBS := 30
const AUTO_AFTER := 4.0 ## seconds before it spins by itself if nobody taps

var _segment := 0
var _bet := 100
var _rot := -0.4
var _t := 0.0
var _state := "intro" ## intro, waiting, spinning, landed, closing
var _speed := 0.15 ## radians a second, for the bulb chase
var _flap := 0.0
var _last_peg := -1
var _won := 0.0
var _fade := 0.0
var _zoom := 0.2
var _wait := 0.0
var _teased := false
var _embers := []
var _rng := RandomNumberGenerator.new()
var _fracs := [] ## each slice's start, as a fraction of the wheel
signal _spun


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 50
	_rng.randomize()
	var acc := 0.0
	var total := 0.0
	for seg in MagmaMath.WHEEL:
		total += float(seg[2])
	for seg in MagmaMath.WHEEL:
		_fracs.append(acc / total)
		acc += float(seg[2])
	_fracs.append(1.0)
	for k in 40:
		_embers.append(Vector3(_rng.randf(), _rng.randf(), _rng.randf_range(0.4, 1.0)))


## Shows the wheel, waits for a tap (or spins by itself), lands on `segment`, then closes.
func run(segment: int, bet: int, auto: bool) -> void:
	_segment = segment
	_bet = bet
	_wait = 1.0 if auto else AUTO_AFTER
	Sfx.duck_music(SPIN_TIME + _wait + 4.0)
	Sfx.play("overload", 1.1)
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "_fade", 1.0, 0.35)
	tw.tween_property(self, "_zoom", 1.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	_state = "waiting"
	await _spun
	await _land()


var _spin_tw: Tween
var _end_rot := 0.0
var _skip_land := false


func _gui_input(e: InputEvent) -> void:
	if not ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)):
		return
	accept_event()
	match _state:
		"waiting":
			_spin()
		"spinning":
			# skip: the wheel jumps to where it was going to stop
			if _spin_tw != null and _spin_tw.is_valid():
				_spin_tw.kill()
				_rot = _end_rot
				_speed = 0.0
				_spun.emit()
		"landed":
			_skip_land = true


func _process(delta: float) -> void:
	_t += delta
	_flap = maxf(0.0, _flap - delta * 9.0)
	if _state == "waiting" or _state == "intro":
		_rot += 0.15 * delta
		if _state == "waiting":
			_wait -= delta
			if _wait <= 0.0:
				_spin()
	_check_peg()
	queue_redraw()


func _center() -> Vector2:
	return Vector2(size.x / 2.0, size.y * 0.47)


func _radius() -> float:
	return minf(size.x * 0.42, 300.0) * _zoom


# ---------------------------------------------------------------- spinning

func _spin() -> void:
	if _state != "waiting":
		return
	_state = "spinning"
	Sfx.play("click")
	# where in the slice to stop: usually well inside it, but next to a bigger prize it creeps
	# right up to the edge first
	var k := _segment
	var w: float = _fracs[k + 1] - _fracs[k]
	var landing := _rng.randf_range(0.25, 0.75)
	var n := MagmaMath.WHEEL.size()
	if _rich(int(posmod(k - 1, n))) and not _rich(k):
		landing = _rng.randf_range(0.12, 0.22)
	elif _rich(int(posmod(k + 1, n))) and not _rich(k):
		landing = _rng.randf_range(0.78, 0.88)
	var f: float = _fracs[k] + w * landing
	var start := _rot
	var delta := fposmod(-f * TAU - start, TAU)
	var total := TURNS * TAU + delta
	# wind back first, like pulling a lever
	var tw := create_tween()
	_spin_tw = tw
	_end_rot = start + total
	tw.tween_property(self, "_rot", start - 0.35, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		Sfx.play("spin", 0.8)
		GameState.haptic(40, 0.8))
	var from := start - 0.35
	var full := total + 0.35
	tw.tween_method(func(u: float) -> void:
		var e := 1.0 - pow(1.0 - u, 3.6)
		var prev := _rot
		_rot = from + full * e
		_speed = absf(_rot - prev) * 60.0
		if u > 0.62 and not _teased:
			_teased = true
			Sfx.play("tease", 0.9)
	, 0.0, 1.0, SPIN_TIME)
	await tw.finished
	if _state != "spinning":
		return
	_speed = 0.0
	_spun.emit()


## Slices worth more than coins, which the pointer likes to tease.
func _rich(k: int) -> bool:
	return String(MagmaMath.WHEEL[k][0]) != "coins"


func _check_peg() -> void:
	# the peg nearest the pointer (top of the wheel); each one passing flicks it
	var at := fposmod(-_rot / TAU, 1.0)
	var idx := -1
	for k in MagmaMath.WHEEL.size():
		if at >= _fracs[k] and at < _fracs[k + 1]:
			idx = k
	if idx != _last_peg:
		if _last_peg >= 0 and _state == "spinning":
			_flap = 1.0
			Sfx.play("tick", randf_range(0.95, 1.08))
			if _speed < 3.0:
				GameState.haptic(8, 0.3)
		_last_peg = idx


func _land() -> void:
	_state = "landed"
	_skip_land = false
	var seg: Array = MagmaMath.WHEEL[_segment]
	var kind := String(seg[0])
	var title := ""
	var sub := ""
	var col := UIKit.GOLD
	match kind:
		"coins":
			title = "+%s COINS" % UIKit.fmt(int(seg[1]) * _bet)
			sub = "%dx your bet" % int(seg[1])
			Sfx.play("win")
			Sfx.play("coins")
		"jackpot":
			var jp: Array = MagmaMath.JACKPOTS[int(seg[1])]
			title = "%s JACKPOT" % jp[0]
			sub = "%s coins" % UIKit.fmt(int(jp[1]) * _bet)
			col = _slice_color(_segment).lightened(0.3)
			Sfx.play("megawin" if int(seg[1]) == 2 else "bigwin")
		"lock":
			title = "VAULT LOCK!"
			sub = "Vaults drop in, then 3 respins"
			col = MagmaArt.LAVA_HOT
			Sfx.play("retrigger")
			Sfx.play("bigwin", 1.1, -4.0)
		"gold":
			title = "GOLD VAULTS!"
			sub = "Every Vault is Gold"
			col = Color("ffd84a")
			Sfx.play("megawin")
	GameState.haptic(120, 1.0)
	get_tree().call_group("ui_root", "burst_at", get_global_rect().position + _center())
	var tw := create_tween()
	tw.tween_property(self, "_won", 1.0, 0.3)
	_banner = [title, sub, col]
	var held := 0.0
	while held < 2.0 and not _skip_land:
		await get_tree().process_frame
		held += get_process_delta_time()
	_state = "closing"
	var out := create_tween().set_parallel()
	out.tween_property(self, "_fade", 0.0, 0.35)
	out.tween_property(self, "_zoom", 0.6, 0.35).set_ease(Tween.EASE_IN)
	await out.finished
	queue_free()


var _banner := []


# ---------------------------------------------------------------- drawing

func _slice_color(k: int) -> Color:
	var seg: Array = MagmaMath.WHEEL[k]
	match String(seg[0]):
		"lock":
			return Color("e8540f")
		"gold":
			return Color("e6a817")
		"jackpot":
			return [Color("17977a"), Color("2a63c9"), Color("8236c9")][int(seg[1])]
	return Color("4a1a10") if k % 4 == 0 else Color("2e120c")


func _slice_text(k: int) -> String:
	var seg: Array = MagmaMath.WHEEL[k]
	match String(seg[0]):
		"lock":
			return "VAULT LOCK"
		"gold":
			return "GOLD VAULTS"
		"jackpot":
			return String(MagmaMath.JACKPOTS[int(seg[1])][0])
	return UIKit.fmt_short(int(seg[1]) * _bet)


func _draw() -> void:
	var a := _fade
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.01, 0.01, 0.88 * a))
	var c := _center()
	var R := _radius()
	# heat glow and rising embers
	for k in 6:
		UIKit.disc(self, c, R * (1.25 + k * 0.18), Color(MagmaArt.LAVA, 0.05 * a * (1.0 + 0.3 * sin(_t * 2.0))))
	for e in _embers:
		var u := fposmod(e.y + _t * 0.08 * e.z, 1.0)
		var p := Vector2(e.x * size.x + sin(_t + e.x * 9.0) * 14.0, size.y * (1.0 - u))
		UIKit.disc(self, p, 3.0 * e.z * (1.0 - u * 0.5), Color(MagmaArt.LAVA_HOT, 0.6 * a * (1.0 - u)))
	MagmaArt.outlined(self, "MAGMA WHEEL", c + Vector2(0, -R - 120.0 * _zoom), int(66 * _zoom), Color(Color("fff3b0"), a), Color(Color("3a0802"), a), Color(Color("ff6a12"), a), 12)
	draw_string(UIKit.font(700), c + Vector2(-200, -R - 64.0 * _zoom), "Bigger slice, bigger chance", HORIZONTAL_ALIGNMENT_CENTER, 400, 20, Color(UIKit.TEXT_DIM, a))
	# rim
	UIKit.disc(self, c + Vector2(0, 10), R + 42.0, Color(0, 0, 0, 0.5 * a))
	UIKit.disc(self, c, R + 40.0, Color(Color("2a1610"), a))
	draw_arc(c, R + 38.0, 0, TAU, 96, Color(Color("ffcf6a"), a), 4.0, true)
	draw_arc(c, R + 4.0, 0, TAU, 96, Color(Color("7a4a14"), a), 8.0, true)
	draw_arc(c, R + 9.0, 0, TAU, 96, Color(Color("ffcf6a"), 0.8 * a), 2.0, true)
	# slices
	var n := MagmaMath.WHEEL.size()
	for k in n:
		var a0: float = _rot + _fracs[k] * TAU - PI / 2.0
		var a1: float = _rot + _fracs[k + 1] * TAU - PI / 2.0
		var col := _slice_color(k)
		if _won > 0.0 and k != _segment:
			col = col.darkened(0.55 * _won)
		var pts := PackedVector2Array([c])
		var cols := PackedColorArray([Color(col.darkened(0.45), a)])
		var steps := maxi(2, int((a1 - a0) / 0.05))
		for j in steps + 1:
			var ang := lerpf(a0, a1, float(j) / steps)
			pts.append(c + Vector2(cos(ang), sin(ang)) * R)
			cols.append(Color(col.lightened(0.18), a))
		UIKit.poly_colors(self, pts, cols)
		if k == _segment and _won > 0.0:
			var pulse := 0.5 + 0.5 * sin(_t * 10.0)
			var glow := pts.duplicate()
			UIKit.poly(self, glow, Color(1, 1, 1, 0.18 * pulse * _won * a))
			var edge := pts.duplicate()
			edge.append(c)
			draw_polyline(edge, Color(Color("fff3b0"), _won * a), 5.0, true)
	# separators and pegs
	for k in n:
		var ang: float = _rot + _fracs[k] * TAU - PI / 2.0
		var d := Vector2(cos(ang), sin(ang))
		draw_line(c + d * R * 0.24, c + d * R, Color(Color("ffcf6a"), 0.75 * a), 2.0, true)
		UIKit.disc(self, c + d * (R - 8.0), 7.0, Color(Color("6a4410"), a))
		UIKit.disc(self, c + d * (R - 8.0) + Vector2(-1.5, -1.5), 4.5, Color(Color("ffe9a8"), a))
	# slice labels, reading outward along the radius
	for k in n:
		var mid: float = _rot + (_fracs[k] + _fracs[k + 1]) / 2.0 * TAU - PI / 2.0
		var seg: Array = MagmaMath.WHEEL[k]
		var kind := String(seg[0])
		var width_deg: float = (_fracs[k + 1] - _fracs[k]) * 360.0
		var fs := int(clampf(width_deg * 1.35, 17.0, 30.0) * _zoom)
		var txt := _slice_text(k)
		var tcol := Color("2a1400") if kind == "gold" else (UIKit.GOLD if kind == "coins" else Color.WHITE)
		if _won > 0.0 and k != _segment:
			tcol = tcol.darkened(0.5 * _won)
		draw_set_transform(c, mid, Vector2.ONE)
		var font := UIKit.display_font()
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var room := R * (0.56 if kind == "jackpot" and int(seg[1]) == 2 else 0.62)
		if tw > room:
			fs = int(fs * room / tw)
			tw = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := R * 0.92 - tw
		var base := Vector2(x, (font.get_ascent(fs) - font.get_descent(fs)) / 2.0)
		draw_string_outline(font, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.6 * a))
		draw_string(font, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(tcol, a))
		if kind == "jackpot" and int(seg[1]) == 2:
			draw_set_transform(c + Vector2(cos(mid), sin(mid)) * R * 0.33, mid + PI / 2.0, Vector2.ONE)
			MagmaArt._crown(self, Vector2.ZERO, 16.0 * _zoom, a, _t)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# bulbs round the rim, chasing faster as the wheel spins faster
	var chase := int(_t * (6.0 + _speed * 3.0))
	for k in BULBS:
		var ang := TAU * k / BULBS
		var p := c + Vector2(cos(ang), sin(ang)) * (R + 22.0)
		var lit := (k + chase) % 3 == 0
		if _state == "landed":
			lit = int(_t * 8.0) % 2 == 0
		elif _state == "waiting":
			lit = (k + int(_t * 4.0)) % 2 == 0
		var bc := MagmaArt.LAVA_HOT if lit else Color("5a2a10")
		if lit:
			UIKit.disc(self, p, 13.0, Color(MagmaArt.LAVA_HOT, 0.22 * a))
		UIKit.disc(self, p, 7.0, Color(bc, a))
		UIKit.disc(self, p + Vector2(-2, -2), 2.5, Color(1, 1, 1, (0.9 if lit else 0.2) * a))
	# hub with Ember
	UIKit.disc(self, c, R * 0.24, Color(Color("1a0b07"), a))
	draw_arc(c, R * 0.24, 0, TAU, 48, Color(Color("ffcf6a"), a), 5.0, true)
	MagmaArt.draw_symbol(self, MagmaMath.EMBER, c + Vector2(0, -R * 0.02), R * 0.17, 0.4, false, _t)
	# pointer, flicked by each peg
	var tip := c + Vector2(0, -R + 26.0)
	var pr := -_flap * 0.45
	var base_y := tip.y - 64.0
	var pts2 := PackedVector2Array([tip, Vector2(c.x - 26.0, base_y), Vector2(c.x + 26.0, base_y)])
	var piv := Vector2(c.x, base_y)
	for j in pts2.size():
		pts2[j] = piv + (pts2[j] - piv).rotated(pr)
	UIKit.poly(self, PackedVector2Array([pts2[0] + Vector2(0, 6), pts2[1] + Vector2(0, 6), pts2[2] + Vector2(0, 6)]), Color(0, 0, 0, 0.5 * a))
	UIKit.poly_colors(self, pts2, PackedColorArray([Color(Color("fff3b0"), a), Color(Color("ff8a1a"), a), Color(Color("c0360c"), a)]))
	var outline := pts2.duplicate()
	outline.append(pts2[0])
	draw_polyline(outline, Color(Color("3a0802"), a), 3.0, true)
	UIKit.disc(self, piv, 12.0, Color(Color("ffcf6a"), a))
	UIKit.disc(self, piv, 6.0, Color(Color("7a4a14"), a))
	# prompt / result
	var below := c + Vector2(0, R + 96.0)
	if _state == "waiting":
		var p := 0.6 + 0.4 * sin(_t * 6.0)
		MagmaArt.outlined(self, "TAP TO SPIN", below, int(44 * (0.95 + 0.05 * p)), Color(Color.WHITE, a * p + 0.2), Color(Color("3a0802"), a), Color(MagmaArt.LAVA, a), 10)
	elif not _banner.is_empty() and _won > 0.0:
		var s := 0.6 + 0.4 * _won
		MagmaArt.outlined(self, _banner[0], below, int(58 * s), Color(_banner[2], a), Color(Color("1a0402"), a), Color(Color("ff6a12"), a), 12)
		draw_string(UIKit.font(800), below + Vector2(-300, 56), _banner[1], HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(UIKit.TEXT, a * _won))
