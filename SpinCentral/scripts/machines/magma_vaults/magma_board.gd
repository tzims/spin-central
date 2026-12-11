class_name MagmaBoard
extends Control
## The 5x3 Magma Vaults board: spinning reels, payline wins, the lava pour and Vault Lock.
## Spinning works like Volt Grid: start_spin() straight away, await stop_on() once the
## server's result is in.

signal all_stopped

const CELL_W := 124.0
const CELL_H := 176.0
const CELL := Vector2(CELL_W, CELL_H)
const GAP := 8.0
const PAD := 12.0
const STEP_X := CELL_W + GAP
const STEP := CELL_H + GAP
const SPEED := 2700.0
const TEASE_TIME := 1.3
const TEASE_SPEED := 650.0
const ROWS_AHEAD := 4
const LAVA_FILL := 0.5 ## seconds for lava to pour from the top of the screen to the bottom of the board

## Colours for the default ("teal") style: this machine's own volcanic look.
const NATIVE := {"edge": Color("ff7a1a"), "light": Color("ffd04a"), "body": Color(0.13, 0.07, 0.05, 0.86), "slot": Color(0.05, 0.025, 0.02, 0.7)}

var theme_id := "teal"
var bet := 100:
	set(v):
		bet = v
		_relabel()
## Vault Lock: empty spaces glow and Vaults stay put.
var lock_mode := false:
	set(v):
		lock_mode = v
		queue_redraw()

var _strips: Array[Control] = []
var _rows: Array[Dictionary] = []
var _mode: Array[String] = []
var _speed: Array[float] = []
var _teased: Array[bool] = []
var _views: Array = []
var _grid: Array = []
var _tiers: Array = []
var _values: Array = []
var _tweens: Array[Tween] = []
var _pending := 0
var _hurry := false
var _tease := ""
var _rng := RandomNumberGenerator.new()
var _fx: Control
var _floats: Control
var _t := 0.0
## Lava pouring down columns: col -> {start, cool (time it began cooling, or -1)}
var _lava := {}
var _lit_empty := 0.0 ## empty spaces flicker while Vault Lock respins
var _paths: Array = [] ## winning paylines: [points, colour, count, line number, win]
var _paths_t := 0.0 ## when the paylines went up: after a moment they're shown one at a time
var _spinners: Control ## Vault Lock respins: a little reel spinning in each empty space


func _init() -> void:
	custom_minimum_size = Vector2(PAD * 2.0 + CELL_W * MagmaMath.COLS + GAP * (MagmaMath.COLS - 1), PAD * 2.0 + CELL_H * MagmaMath.ROWS + GAP * (MagmaMath.ROWS - 1))
	mouse_filter = MOUSE_FILTER_IGNORE
	_views.resize(MagmaMath.CELLS)


func _ready() -> void:
	_rng.randomize()
	for c in MagmaMath.COLS:
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = MOUSE_FILTER_IGNORE
		clip.position = Vector2(PAD + c * STEP_X, PAD)
		clip.size = Vector2(CELL_W, CELL_H * MagmaMath.ROWS + GAP * (MagmaMath.ROWS - 1))
		add_child(clip)
		var strip := Control.new()
		strip.mouse_filter = MOUSE_FILTER_IGNORE
		clip.add_child(strip)
		_strips.append(strip)
		_rows.append({})
		_mode.append("idle")
		_speed.append(SPEED)
		_teased.append(false)
	_fx = Control.new()
	_fx.mouse_filter = MOUSE_FILTER_IGNORE
	_fx.size = custom_minimum_size
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	_spinners = Control.new()
	_spinners.mouse_filter = MOUSE_FILTER_IGNORE
	_spinners.size = custom_minimum_size
	add_child(_spinners)
	move_child(_spinners, _fx.get_index())
	_floats = Control.new()
	_floats.mouse_filter = MOUSE_FILTER_IGNORE
	_floats.size = custom_minimum_size
	add_child(_floats)
	if _grid.is_empty():
		var sc := MagmaMath.random_screen(_rng)
		set_screen(sc["grid"], sc["tiers"], sc["values"])


func cell_rect(i: int) -> Rect2:
	return Rect2(Vector2(PAD + MagmaMath.col_of(i) * STEP_X, PAD + MagmaMath.row_of(i) * STEP), CELL)


func _colors() -> Dictionary:
	return NATIVE if theme_id == "teal" else MachineThemes.colors(theme_id, _t)


func _label(i: int) -> String:
	return MagmaArt.prize_text(int(_values[i]), bet) if int(_tiers[i]) > 0 else ""


# ---------------------------------------------------------------- showing a screen

func set_screen(grid: Array, tiers: Array, values: Array) -> void:
	_grid = grid.duplicate()
	_tiers = tiers.duplicate()
	_values = values.duplicate()
	if _strips.is_empty():
		return
	for c in MagmaMath.COLS:
		_fill_column(c)


func _relabel() -> void:
	for i in MagmaMath.CELLS:
		var v: MagmaCell = _views[i]
		if is_instance_valid(v) and v.symbol == MagmaMath.VAULT and not _tiers.is_empty():
			v.label = _label(i)
			v.queue_redraw()


func _fill_column(c: int) -> void:
	_clear_strip(c)
	_strips[c].position = Vector2.ZERO
	for r in MagmaMath.ROWS:
		var i := MagmaMath.idx(c, r)
		var sym: int = _grid[i]
		if lock_mode and int(_tiers[i]) == 0:
			sym = -1
		_put(c, r, sym, false, int(_tiers[i]) if int(_tiers[i]) > 0 else 1, _label(i))
		_views[i] = _rows[c][r]


## Replaces one cell (Vault Lock).
func set_cell(i: int, sym: int, tier: int, value: int, pop: bool = false) -> void:
	_grid[i] = sym
	_tiers[i] = tier
	_values[i] = value
	var c := MagmaMath.col_of(i)
	var r := MagmaMath.row_of(i)
	_put(c, r, sym if (tier > 0 or sym != MagmaMath.VAULT) else -1, false, maxi(tier, 1), _label(i))
	_views[i] = _rows[c][r]
	if pop and sym >= 0:
		(_views[i] as MagmaCell).pop_in()


## A Vault falling into an empty space and slamming down.
func drop_vault(i: int, tier: int, value: int) -> void:
	set_cell(i, MagmaMath.VAULT, tier, value)
	(_views[i] as MagmaCell).drop_in(STEP * 0.9)
	await get_tree().create_timer(0.22).timeout
	Sfx.play("thud", 0.95 + randf() * 0.1)
	GameState.haptic(35, 0.9)
	shake(5.0)


func view(i: int) -> MagmaCell:
	return _views[i]


func shake(amount: float) -> void:
	if GameState.reduce_motion():
		return
	for c in MagmaMath.COLS:
		var ch: Control = _strips[c].get_parent()
		var base := Vector2(PAD + c * STEP_X, PAD)
		var tw := create_tween()
		for k in 5:
			var f := amount * (1.0 - k / 5.0)
			tw.tween_property(ch, "position", base + Vector2(randf_range(-f, f), randf_range(-f, f) * 0.5), 0.03)
		tw.tween_property(ch, "position", base, 0.04)


# ---------------------------------------------------------------- drawing

var _idle_acc := 0.0
var _fx_drawn := false


func _process(delta: float) -> void:
	_t += delta
	_lit_empty = maxf(0.0, _lit_empty - delta)
	# The frame (embers, cracks, tease and lock glows) redraws every frame while anything moves,
	# otherwise 30 times a second. The effects layer only redraws while it has something to show.
	_idle_acc += delta
	var moving := _tease != "" or _lit_empty > 0.0 or not _mode.all(func(m: String) -> bool: return m == "idle")
	if moving or _idle_acc >= UIKit.IDLE_STEP:
		_idle_acc = 0.0
		queue_redraw()
	var fx_busy := not _paths.is_empty() or not _lava.is_empty()
	if fx_busy or _fx_drawn:
		_fx.queue_redraw()
		_fx_drawn = fx_busy
	for c in MagmaMath.COLS:
		if _mode[c] == "spinning":
			_strips[c].position.y += _speed[c] * delta
			_ensure_rows(c)


func _draw() -> void:
	var th := _colors()
	var edge: Color = Color(th["edge"], 0.65)
	var glow := Color(th["edge"], 0.16 + 0.06 * sin(_t * 2.0))
	if _tease != "":
		edge = MagmaArt.LAVA_HOT
		glow = Color(MagmaArt.LAVA_HOT, 0.35 + 0.3 * sin(_t * 14.0))
	elif lock_mode:
		edge = MagmaArt.LAVA_HOT
		glow = Color(MagmaArt.LAVA, 0.45 + 0.25 * sin(_t * 4.0))
	var styled := MachineThemes.themed(theme_id)
	if styled:
		# a bought style brings its own bezel, cabinet pattern and ornaments
		MachineThemes.draw_board(self, size, theme_id, _t, edge, glow)
	else:
		UIKit.draw_box(self, Rect2(Vector2.ZERO, size), Color.TRANSPARENT, 32, Color.TRANSPARENT, 0, glow, 30)
		UIKit.draw_box(self, Rect2(Vector2.ZERO, size), th["body"], 30, edge, 3)
		# glowing cracks in the volcanic glass frame
		for k in 6:
			var x := size.x * (0.1 + 0.16 * k)
			var a := 0.25 + 0.2 * sin(_t * 1.7 + k * 1.3)
			draw_polyline(PackedVector2Array([Vector2(x, 2), Vector2(x + 6, 7), Vector2(x - 3, 11)]), Color(MagmaArt.LAVA, a), 2.0, true)
			draw_polyline(PackedVector2Array([Vector2(x + 20, size.y - 2), Vector2(x + 14, size.y - 8), Vector2(x + 22, size.y - 12)]), Color(MagmaArt.LAVA, a), 2.0, true)
	var slot := MachineThemes.slot_box(theme_id, _t) if styled else UIKit.box(th["slot"], 16, Color(th["edge"], 0.1), 1)
	for i in MagmaMath.CELLS:
		var r := cell_rect(i)
		draw_style_box(slot, r)
		if lock_mode and int(_tiers[i]) == 0:
			var e := 0.08 + 0.06 * sin(_t * 3.0 + i) + 0.35 * _lit_empty * absf(sin(_t * 25.0 + i * 1.7))
			UIKit.draw_box(self, r.grow(-6.0), Color(MagmaArt.LAVA, e), 16, Color(MagmaArt.LAVA_HOT, e * 1.6), 2)
	for c in MagmaMath.COLS:
		if _teased[c] and _mode[c] != "idle":
			var col_rect := Rect2(cell_rect(MagmaMath.idx(c, 0)).position, Vector2(CELL_W, CELL_H * MagmaMath.ROWS + GAP * (MagmaMath.ROWS - 1))).grow(5.0)
			var a := 0.55 + 0.45 * sin(_t * 12.0)
			var tc := MagmaArt.LAVA if _tease == "wild" else MagmaArt.LAVA_HOT
			UIKit.draw_box(self, col_rect, Color(tc, 0.08 * a), 20, Color(tc, a), 4, Color(MagmaArt.LAVA, 0.5 * a), 22)
	# marquee embers running round the frame
	if styled:
		MachineThemes.draw_marquee(self, size, theme_id, _t, MagmaArt.LAVA_HOT if (_tease != "" or lock_mode) else Color.TRANSPARENT)
		return
	var per := 2.0 * (size.x + size.y)
	for k in 14:
		var d := fposmod(_t * 150.0 + k * per / 14.0, per)
		var p := _perimeter_point(d)
		var lit := Color(MagmaArt.LAVA_HOT if (_tease != "" or lock_mode) else th["light"], 0.8)
		UIKit.disc(self, p, 7.0, Color(lit, 0.18))
		UIKit.disc(self, p, 3.0, lit)


## Drawn over the symbols: winning paylines and the lava pour.
func _draw_fx() -> void:
	# all winning lines together first, then each in turn with what it paid
	var focus := -1
	if _paths.size() > 1 and _t - _paths_t > 1.4:
		focus = int((_t - _paths_t - 1.4) / 1.1) % _paths.size()
	for pi in _paths.size():
		var path: Array = _paths[pi]
		var pts: PackedVector2Array = path[0]
		var col: Color = path[1]
		var won: PackedVector2Array = pts.slice(0, int(path[2]))
		var a := 0.75 + 0.25 * sin(_t * 6.0)
		if focus >= 0 and pi != focus:
			_fx.draw_polyline(won, Color(col, 0.12), 4.0, true)
			continue
		_fx.draw_polyline(pts, Color(col, 0.25), 3.0, true)
		if focus >= 0:
			var tag := "LINE %d  +%s" % [int(path[3]) + 1, UIKit.fmt(int(path[4]))]
			var at := won[won.size() - 1] + Vector2(0, 62)
			var fs := 22
			var tw := UIKit.font(900).get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var box := Rect2(Vector2(clampf(at.x - tw / 2.0 - 14.0, 4.0, size.x - tw - 32.0), at.y - 20.0), Vector2(tw + 28.0, 40.0))
			UIKit.draw_box(_fx, box, Color(0.06, 0.03, 0.02, 0.92), 999, col, 2)
			_fx.draw_string(UIKit.font(900), Vector2(box.position.x + 14.0, box.position.y + 28.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		_fx.draw_polyline(won, Color(col, 0.22 * a), 22.0, true)
		_fx.draw_polyline(won, Color(col, 0.9 * a), 8.0, true)
		_fx.draw_polyline(won, Color(1, 1, 1, 0.85 * a), 2.5, true)
		UIKit.disc(_fx, MagmaArt.along(won, fposmod(_t * 0.7, 1.0)), 7.0, Color(1, 1, 1, 0.9))
	for c in _lava.keys():
		_draw_lava(c)


func _draw_lava(c: int) -> void:
	var L: Dictionary = _lava[c]
	var age: float = _t - float(L["start"])
	var cool := 0.0
	if float(L["cool"]) >= 0.0:
		cool = clampf((_t - float(L["cool"])) / 0.9, 0.0, 1.0)
		if cool >= 1.0:
			_lava.erase(c)
			return
	var fade := 1.0 - cool
	var top0 := (get_global_transform_with_canvas().affine_inverse() * Vector2.ZERO).y - 40.0 # the top of the screen, also when the board is scaled
	var bottom := size.y - PAD + 6.0
	var u := clampf(age / LAVA_FILL, 0.0, 1.0)
	var front := lerpf(top0, bottom, 1.0 - pow(1.0 - u, 2.2))
	var cx := PAD + c * STEP_X + CELL_W / 2.0
	var w := CELL_W / 2.0 + 6.0
	var crust := Color("2a0d07")
	var hot := MagmaArt.LAVA_HOT.lerp(crust, cool * 0.9)
	var mid := MagmaArt.LAVA.lerp(crust, cool * 0.9)
	var deep := MagmaArt.LAVA_DEEP.lerp(crust, cool)
	# heat haze around the flow
	UIKit.draw_box(_fx, Rect2(cx - w, top0, w * 2.0, front - top0 + 20.0), Color(MagmaArt.LAVA, 0.1 * fade), 40, Color.TRANSPARENT, 0, Color(MagmaArt.LAVA, 0.4 * fade), 34)
	# the molten body, in strips: wobbling edges, hottest at the front
	var y := top0
	while y < front - 0.5:
		var y1 := minf(y + 16.0, front)
		var c0 := Color(_lava_col(front - y, hot, mid, deep), fade)
		var c1 := Color(_lava_col(front - y1, hot, mid, deep), fade)
		UIKit.poly_colors(_fx, PackedVector2Array([Vector2(cx - w + _wobble(y, c, 0.0), y), Vector2(cx + w + _wobble(y, c, 2.0), y), Vector2(cx + w + _wobble(y1, c, 2.0), y1), Vector2(cx - w + _wobble(y1, c, 0.0), y1)]), PackedColorArray([c0, c0, c1, c1]))
		y = y1
	# the bulging molten front
	var bulge := 20.0 + 6.0 * sin(_t * 7.0 + c)
	var xl := cx - w + _wobble(front, c, 0.0)
	var xr := cx + w + _wobble(front, c, 2.0)
	var fp := PackedVector2Array()
	var fc := PackedColorArray()
	for k in 13:
		var v := float(k) / 12.0
		fp.append(Vector2(lerpf(xl, xr, v), front + bulge * sin(v * PI)))
		fc.append(Color(hot.lerp(Color.WHITE, 0.25 * sin(v * PI)), fade))
	UIKit.poly_colors(_fx, fp, fc)
	# bright core stream down the middle
	var core := PackedVector2Array()
	y = top0
	while y < front + bulge * 0.7:
		core.append(Vector2(cx + sin(y * 0.03 + _t * 4.0 + c) * w * 0.2, y))
		y += 20.0
	if core.size() >= 2:
		_fx.draw_polyline(core, Color(hot, 0.45 * fade), w * 0.5, true)
		_fx.draw_polyline(core, Color(Color("fff6d0"), 0.35 * fade), w * 0.14, true)
	# cooling crust plates riding down the flow
	var span := maxf(front - top0, 1.0)
	for k in 9:
		var py := top0 + fposmod(_t * 160.0 + k * 83.0, span)
		if py > front - 24.0:
			continue
		var px := cx + sin(k * 2.3 + c) * w * 0.5
		var plate := SymbolArt._poly(7, 13.0 + (k % 3) * 5.0, k * 0.7, Vector2(px, py), Vector2(1.3, 0.7))
		UIKit.poly(_fx, plate, Color(Color("4a1406").lerp(crust, cool), (0.55 + 0.4 * cool) * fade))
		var rim := plate.duplicate()
		rim.append(plate[0])
		_fx.draw_polyline(rim, Color(hot, 0.7 * fade), 2.0, true)
	# drips falling ahead of the front, sparks rising off the surface
	if u < 1.0:
		for k in 4:
			var dy := fposmod(_t * 900.0 + k * 37.0, 90.0)
			UIKit.disc(_fx, Vector2(cx + (k - 1.5) * w * 0.4, front + bulge + dy), 6.0 - dy * 0.05, Color(hot, (1.0 - dy / 90.0) * fade))
	else:
		# splash at the bottom
		var sa := clampf((age - LAVA_FILL) / 0.6, 0.0, 1.0)
		if sa < 1.0:
			for k in 10:
				var side := -1.0 if k % 2 == 0 else 1.0
				var sp := 0.6 + (k % 5) * 0.2
				var p := Vector2(cx + side * (w * 0.6 + sa * 90.0 * sp), bottom + bulge * 0.4 - 120.0 * sp * (sa * 1.6 - sa * sa * 1.4))
				UIKit.disc(_fx, p, 6.0 * (1.0 - sa), Color(hot, (1.0 - sa) * fade))
	for k in 6:
		var su := fposmod(_t * 0.8 + k * 0.17, 1.0)
		var p := Vector2(cx + sin(k * 3.1 + _t * 2.0) * w * 0.9, lerpf(front, front - 240.0, su))
		if p.y > top0:
			UIKit.disc(_fx, p, 3.0 * (1.0 - su), Color(MagmaArt.LAVA_HOT, (1.0 - su) * fade))


func _wobble(y: float, c: int, phase: float) -> float:
	return sin(y * 0.045 + _t * 3.0 + c + phase) * 5.0 + sin(y * 0.11 - _t * 5.0 + phase) * 2.5


func _lava_col(d: float, hot: Color, mid: Color, deep: Color) -> Color:
	if d < 90.0:
		return hot.lerp(mid, d / 90.0)
	return mid.lerp(deep, clampf((d - 90.0) / 380.0, 0.0, 1.0))


## Lava pours from the top of the screen down these reels.
func pour_lava(cols: Array) -> void:
	for c in cols:
		_lava[int(c)] = {"start": _t, "cool": -1.0}


## The lava cools to a dark crust and fades.
func cool_lava() -> void:
	for c in _lava.keys():
		if float(_lava[c]["cool"]) < 0.0:
			_lava[c]["cool"] = _t


func flicker_empty(seconds: float) -> void:
	_lit_empty = seconds


## One Vault Lock respin: every empty space spins its own little reel with Vaults rolling past,
## then they stop one by one. `landed` is the server's [cell, tier, value] for new Vaults.
## With only a few spaces left, the last one slows right down before it lands.
func respin(landed: Array) -> void:
	var wins := {}
	for l in landed:
		wins[int(l[0])] = l
	var empties := []
	for i in MagmaMath.CELLS:
		if int(_tiers[i]) == 0:
			empties.append(i)
	if empties.is_empty():
		return
	empties.sort_custom(func(a: int, b: int) -> bool: return MagmaMath.col_of(a) * 10 + MagmaMath.row_of(a) < MagmaMath.col_of(b) * 10 + MagmaMath.row_of(b))
	var reels := {}
	for i in empties:
		var s := RespinReel.new()
		s.bet = bet
		s.position = cell_rect(i).position
		s.size = CELL
		s.speed = 2200.0 + _rng.randf() * 300.0
		_spinners.add_child(s)
		reels[i] = s
	Sfx.play("spin", 1.25, -8.0)
	await get_tree().create_timer(0.25 if _hurry else 0.4).timeout
	# spaces stop a column at a time; with only a few left, the very last one crawls
	var crawl: int = empties[-1] if empties.size() <= 3 and not _hurry else -1
	var by_col := {}
	for i in empties:
		if i == crawl:
			continue
		var c := MagmaMath.col_of(i)
		if not by_col.has(c):
			by_col[c] = []
		by_col[c].append(i)
	var cols := by_col.keys()
	cols.sort()
	for c in cols:
		for i in by_col[c]:
			_stop_respin(reels[i], i, wins.get(i))
		await (reels[by_col[c][-1]] as RespinReel).stopped
		await get_tree().create_timer(0.04 if _hurry else 0.12).timeout
	if crawl >= 0:
		var s: RespinReel = reels[crawl]
		Sfx.play("tease", 1.15, -3.0)
		create_tween().tween_property(s, "speed", 520.0, 0.5).set_ease(Tween.EASE_OUT)
		s.glow = true
		await get_tree().create_timer(1.1).timeout
		_stop_respin(s, crawl, wins.get(crawl))
		await s.stopped


## Stops one respin space and lands a Vault there if the server says one landed.
func _stop_respin(s: RespinReel, i: int, w: Variant) -> void:
	var tier := 0 if w == null else int(w[1])
	var value := 0 if w == null else int(w[2])
	s.stop_on(tier, MagmaArt.prize_text(value, bet) if tier > 0 else "")
	await s.stopped
	if tier > 0:
		Sfx.silence(["spin", "stop", "tease"])
		Sfx.play("thud", 0.95 + randf() * 0.1)
		GameState.haptic(40, 1.0)
		shake(6.0)
		set_cell(i, MagmaMath.VAULT, tier, value)
		(_views[i] as MagmaCell).thud()
	else:
		Sfx.play("stop", 1.2, -12.0)
	s.queue_free()


func _perimeter_point(d: float) -> Vector2:
	var w := size.x - 4.0
	var h := size.y - 4.0
	if d < w:
		return Vector2(2.0 + d, 2.0)
	d -= w
	if d < h:
		return Vector2(2.0 + w, 2.0 + d)
	d -= h
	if d < w:
		return Vector2(2.0 + w - d, 2.0 + h)
	d -= w
	return Vector2(2.0, 2.0 + h - minf(d, h))


# ---------------------------------------------------------------- reel strips

func _clear_strip(c: int) -> void:
	for ch in _strips[c].get_children():
		_release(c, ch)
	_rows[c].clear()


## Spinning cells are recycled rather than freed: a reel shows about 15 new symbols a second.
var _pool: Array[MagmaCell] = []


func _release(c: int, v: Node) -> void:
	_strips[c].remove_child(v)
	if v is MagmaCell and (v as MagmaCell).blurred and _pool.size() < 48:
		_pool.append(v)
	else:
		v.queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for v in _pool:
			v.free()
		_pool.clear()


func _put(c: int, k: int, sym: int, blurred: bool, tier: int = 1, label: String = "") -> void:
	var rows: Dictionary = _rows[c]
	if rows.has(k):
		_release(c, rows[k])
	var v: MagmaCell = _pool.pop_back() if blurred and not _pool.is_empty() else MagmaCell.new()
	v.setup(sym, CELL, blurred, tier, label)
	v.position = Vector2(0, k * STEP)
	_strips[c].add_child(v)
	rows[k] = v


func _random_symbol(c: int) -> int:
	var s := [_rng.randi_range(1, 2147483646)]
	return MagmaMath._pick(s, MagmaMath.WEIGHTS_FIRST if c == 0 else MagmaMath.WEIGHTS)


func _top_row(c: int) -> int:
	return floori(-_strips[c].position.y / STEP)


func _ensure_rows(c: int) -> void:
	var top := _top_row(c)
	var rows: Dictionary = _rows[c]
	for k in range(top - ROWS_AHEAD - 3, top + 1):
		if not rows.has(k):
			_put(c, k, _random_symbol(c), true, _rng.randi_range(1, 3))
	for k in rows.keys():
		if k > top + MagmaMath.ROWS + 1:
			_release(c, rows[k])
			rows.erase(k)


func start_spin() -> void:
	_hurry = false
	_tweens.clear()
	for c in MagmaMath.COLS:
		_mode[c] = "kick"
		_speed[c] = SPEED
		_teased[c] = false
		_ensure_rows(c)
		var tw := create_tween()
		tw.tween_property(_strips[c], "position:y", _strips[c].position.y - 22.0, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(c * 0.03)
		tw.tween_callback(func() -> void: _mode[c] = "spinning")


## Lands the reels on the result, left to right. With 4 or 5 Vaults showing, or 2 Lava Wilds,
## and reels still to come, the rest slow right down, glowing, before they land.
func stop_on(grid: Array, tiers: Array, values: Array, quick: bool = false) -> void:
	_grid = grid.duplicate()
	_tiers = tiers.duplicate()
	_values = values.duplicate()
	_pending = MagmaMath.COLS
	var stagger := 0.12 if quick else 0.18
	var vaults := 0
	var wilds := 0
	for c in MagmaMath.COLS:
		if c > 0 and not _hurry:
			var d := stagger
			# one Vault short, or two short with at least two reels still to land
			var to_go := MagmaMath.COLS - c
			var vault_near := vaults == MagmaMath.LOCK_TRIGGER - 1 or (vaults == MagmaMath.LOCK_TRIGGER - 2 and to_go >= 2)
			var wild_near := wilds == MagmaMath.WHEEL_TRIGGER - 1
			if vault_near or wild_near:
				if _tease == "":
					_tease = "wild" if wild_near and not vault_near else "vault"
					for k in range(c, MagmaMath.COLS):
						_teased[k] = true
						var col_i := k
						create_tween().tween_method(func(s: float) -> void: _speed[col_i] = s, SPEED, TEASE_SPEED, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
				Sfx.play("tease", 1.0 + 0.08 * (c - 1))
				GameState.haptic(30, 0.5)
				d = TEASE_TIME * (0.65 if quick else 1.0)
			await get_tree().create_timer(d).timeout
		_stop_column(c)
		for r in MagmaMath.ROWS:
			var i := MagmaMath.idx(c, r)
			if int(tiers[i]) > 0:
				vaults += 1
			if int(grid[i]) == MagmaMath.WILD:
				wilds += 1
	if _pending > 0:
		await all_stopped
	_tease = ""
	queue_redraw()


func _stop_column(c: int) -> void:
	while _mode[c] == "kick":
		await get_tree().process_frame
	_mode[c] = "stopping"
	var strip := _strips[c]
	var f := _top_row(c) - ROWS_AHEAD
	_put(c, f - 1, _random_symbol(c), false)
	for r in MagmaMath.ROWS:
		var i := MagmaMath.idx(c, r)
		_put(c, f + r, _grid[i], false, maxi(int(_tiers[i]), 1), _label(i))
	var target := -f * STEP
	var teased := _teased[c] and not _hurry
	var travel := (target + 18.0 - strip.position.y) / maxf(_speed[c], 1.0)
	var tw := create_tween()
	if _hurry:
		tw.set_speed_scale(3.0)
	if teased:
		tw.tween_property(strip, "position:y", target + 18.0, travel * 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		# glide in the last stretch so the landing symbols can be read
		tw.tween_property(strip, "position:y", target + 18.0, travel * 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var slam := _live_vault(c)
	tw.tween_callback(func() -> void:
		if slam:
			# the Vault takes over: reel noise cuts out and the thud lands on its own
			Sfx.silence(["spin", "stop", "tease", "charge"])
			Sfx.play("thud", 0.9 + c * 0.04)
		else:
			Sfx.play("stop", 0.9 + c * 0.05, -2.0)
		GameState.haptic(10, 0.35))
	tw.tween_property(strip, "position:y", target, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.finished.connect(_on_column_stopped.bind(c))
	_tweens.append(tw)


## True when this reel brings a Vault while six could still land this spin.
func _live_vault(c: int) -> bool:
	var vaults := 0
	var here := false
	for i in MagmaMath.idx(c + 1, 0):
		if int(_tiers[i]) > 0:
			vaults += 1
			here = here or MagmaMath.col_of(i) == c
	return here and vaults + MagmaMath.ROWS * (MagmaMath.COLS - 1 - c) >= MagmaMath.LOCK_TRIGGER


func hurry() -> void:
	_hurry = true
	for tw in _tweens:
		if tw.is_valid() and tw.is_running():
			tw.set_speed_scale(3.0)


func _on_column_stopped(c: int) -> void:
	_mode[c] = "idle"
	_fill_column(c)
	# Can six Vaults still land? Count them up to this reel, plus every space still to come.
	var vaults := 0
	var wilds := 0
	for i in MagmaMath.idx(c + 1, 0):
		if int(_tiers[i]) > 0:
			vaults += 1
		if int(_grid[i]) == MagmaMath.WILD:
			wilds += 1
	var live := vaults + MagmaMath.ROWS * (MagmaMath.COLS - 1 - c) >= MagmaMath.LOCK_TRIGGER
	var vault := false
	var wild := false
	for r in MagmaMath.ROWS:
		var i := MagmaMath.idx(c, r)
		var v: MagmaCell = _views[i]
		var is_vault := int(_tiers[i]) > 0
		if is_vault and live:
			v.thud()
		else:
			v.land()
		vault = vault or is_vault
		wild = wild or int(_grid[i]) == MagmaMath.WILD
	if vault and live:
		GameState.haptic(45, 1.0)
		shake(4.0 + vaults * 0.8)
	if wild:
		Sfx.play("wild_land", 1.0 + wilds * 0.08, -2.0)
		GameState.haptic(25, 0.8)
		if wilds >= MagmaMath.WHEEL_TRIGGER - 1:
			Sfx.play("charge", 0.8 + wilds * 0.1, -4.0)
	_pending -= 1
	if _pending == 0:
		all_stopped.emit()


# ---------------------------------------------------------------- wins

## Lights each winning payline across the reels and labels what it paid.
func show_lines(lines: Array) -> void:
	var winning := {}
	_paths.clear()
	_paths_t = _t
	var total := 0
	for l in lines:
		var rows: Array = MagmaMath.LINES[int(l["line"])]
		var pts := PackedVector2Array()
		for c in MagmaMath.COLS:
			pts.append(cell_rect(MagmaMath.idx(c, rows[c])).get_center())
		_paths.append([pts, MagmaArt.color(int(l["symbol"])), int(l["count"]), int(l["line"]), int(l["win"])])
		for i in l["cells"]:
			winning[i] = true
		total += int(l["win"])
	if lines.size() <= 3:
		for l in lines:
			var cells: Array = l["cells"]
			add_float("+" + UIKit.fmt(int(l["win"])), cell_rect(int(cells[cells.size() - 1])).get_center() + Vector2(0, -20), MagmaArt.color(int(l["symbol"])))
	else:
		add_float("+%s  ·  %d LINES" % [UIKit.fmt(total), lines.size()], size / 2.0, UIKit.GOLD)
	for i in MagmaMath.CELLS:
		var v: MagmaCell = _views[i]
		if winning.has(i):
			v.celebrate()
		else:
			v.set_dim(true)


func clear_wins() -> void:
	_paths.clear()
	for ch in _floats.get_children():
		ch.queue_free()
	for v in _views:
		if is_instance_valid(v):
			v.reset()


func add_float(text: String, pos: Vector2, col: Color, size_px: int = 28) -> void:
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", UIKit.box(Color(0.06, 0.03, 0.02, 0.88), 999, col, 2, Color(col, 0.5), 12, 8.0))
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.add_child(UIKit.label(text, size_px, Color.WHITE, 900, HORIZONTAL_ALIGNMENT_CENTER))
	_floats.add_child(holder)
	await get_tree().process_frame
	if not is_instance_valid(holder):
		return
	holder.size = holder.get_combined_minimum_size()
	holder.position = (pos - holder.size / 2.0).clamp(Vector2.ZERO, size - holder.size)
	holder.pivot_offset = holder.size / 2.0
	holder.scale = Vector2(0.3, 0.3)
	create_tween().tween_property(holder, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func clear_floats() -> void:
	for ch in _floats.get_children():
		ch.queue_free()


## A little reel in one empty Vault Lock space: Vaults and gaps rolling past.
class RespinReel:
	extends Control
	signal stopped
	var bet := 100
	var speed := 2200.0
	var glow := false
	var _scroll := 0.0
	var _items := {} ## item number -> tier (0 = a gap)
	var _labels := {}
	var _state := "spin"
	var _t := 0.0
	var _rng := RandomNumberGenerator.new()

	func _init() -> void:
		clip_contents = true
		mouse_filter = MOUSE_FILTER_IGNORE
		_rng.randomize()

	func _item(n: int) -> int:
		if not _items.has(n):
			var r := _rng.randf()
			_items[n] = 0 if r < 0.45 else (1 if r < 0.8 else (2 if r < 0.95 else 3))
			if int(_items[n]) > 0:
				var x: int = [0, 1, 4, 15][int(_items[n])] * (1 + _rng.randi_range(0, 2))
				_labels[n] = MagmaArt.prize_text(x, bet)
		return _items[n]

	func _process(delta: float) -> void:
		_t += delta
		if _state == "spin":
			_scroll += speed * delta
		queue_redraw()

	## Rolls on a little, then settles on this tier (0 = stays empty) with a bounce.
	func stop_on(tier: int, label: String) -> void:
		_state = "stopping"
		var h := size.y
		var n := floori(_scroll / h) + 2
		_items[n] = tier
		_labels[n] = label
		var target := n * h
		var travel := (target + 16.0 - _scroll) / maxf(speed, 300.0)
		var tw := create_tween()
		tw.tween_property(self, "_scroll", target + 16.0, clampf(travel * 1.4, 0.12, 0.9)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "_scroll", target, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			_state = "done"
			stopped.emit())

	func _draw() -> void:
		var h := size.y
		var a := 0.12 + (0.25 + 0.2 * sin(_t * 16.0) if glow else 0.0)
		UIKit.draw_box(self, Rect2(Vector2.ZERO, size).grow(-4.0), Color(MagmaArt.LAVA, a), 16, Color(MagmaArt.LAVA_HOT, 0.25 + (0.6 if glow else 0.0)), 2)
		var blurred := _state == "spin" and speed > 900.0
		var base := floori(_scroll / h)
		for n in range(base - 1, base + 2):
			var y := _scroll - n * h
			if y <= -h or y >= h:
				continue
			var tier := _item(n)
			if tier <= 0:
				continue
			var c := Vector2(size.x / 2.0, y + h / 2.0)
			MagmaArt.draw_symbol(self, MagmaMath.VAULT, c, minf(size.x * 0.44, h * 0.4), 0.0, blurred, _t, tier, String(_labels.get(n, "")))


## Fusing: the two outer Vaults slide into the middle one.
func fuse(cells: Array, into: int, tier: int, value: int) -> void:
	for i in cells:
		if i == into:
			continue
		var v: MagmaCell = _views[i]
		var from := cell_rect(i).position
		var to := cell_rect(into).position
		var tw := create_tween().set_parallel()
		tw.tween_property(v, "position", v.position + (to - from), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(v, "scale", Vector2(0.5, 0.5), 0.28)
		tw.tween_property(v, "modulate:a", 0.0, 0.28)
	await get_tree().create_timer(0.3).timeout
	for i in cells:
		if i != into:
			set_cell(i, MagmaMath.VAULT, 0, 0)
	set_cell(into, MagmaMath.VAULT, tier, value, true)
