class_name MagmaBoard
extends Control
## The 5x4 Magma Vaults board: spinning reels, way wins, lava, and Vault Lock.
## Spinning works like Volt Grid: start_spin() straight away, await stop_on() once the
## server's result is in.

signal all_stopped

const CELL_W := 124.0
const CELL_H := 150.0
const CELL := Vector2(CELL_W, CELL_H)
const GAP := 8.0
const PAD := 12.0
const STEP_X := CELL_W + GAP
const STEP := CELL_H + GAP
const SPEED := 3600.0
const TEASE_TIME := 1.3
const TEASE_SPEED := 650.0
const ROWS_AHEAD := 4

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
var _tease := false
var _rng := RandomNumberGenerator.new()
var _floats: Control
var _t := 0.0
## Lava pouring down columns: col -> [start time, colour]
var _lava := {}
var _lit_empty := 0.0 ## empty spaces flicker while Vault Lock respins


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


## Replaces one cell (Vault Lock and Eruption).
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


func view(i: int) -> MagmaCell:
	return _views[i]


# ---------------------------------------------------------------- drawing

func _process(delta: float) -> void:
	_t += delta
	_lit_empty = maxf(0.0, _lit_empty - delta)
	queue_redraw()
	for c in MagmaMath.COLS:
		if _mode[c] == "spinning":
			_strips[c].position.y += _speed[c] * delta
			_ensure_rows(c)


func _draw() -> void:
	var th := _colors()
	var edge: Color = Color(th["edge"], 0.65)
	var glow := Color(th["edge"], 0.16 + 0.06 * sin(_t * 2.0))
	if _tease:
		edge = MagmaArt.LAVA_HOT
		glow = Color(MagmaArt.LAVA_HOT, 0.35 + 0.3 * sin(_t * 14.0))
	elif lock_mode:
		edge = MagmaArt.LAVA_HOT
		glow = Color(MagmaArt.LAVA, 0.45 + 0.25 * sin(_t * 4.0))
	draw_style_box(UIKit.box(Color.TRANSPARENT, 32, Color.TRANSPARENT, 0, glow, 30), Rect2(Vector2.ZERO, size))
	draw_style_box(UIKit.box(th["body"], 30, edge, 3), Rect2(Vector2.ZERO, size))
	# glowing cracks in the volcanic glass frame
	for k in 6:
		var x := size.x * (0.1 + 0.16 * k)
		var a := 0.25 + 0.2 * sin(_t * 1.7 + k * 1.3)
		draw_polyline(PackedVector2Array([Vector2(x, 2), Vector2(x + 6, 7), Vector2(x - 3, 11)]), Color(MagmaArt.LAVA, a), 2.0, true)
		draw_polyline(PackedVector2Array([Vector2(x + 20, size.y - 2), Vector2(x + 14, size.y - 8), Vector2(x + 22, size.y - 12)]), Color(MagmaArt.LAVA, a), 2.0, true)
	var slot := UIKit.box(th["slot"], 16, Color(th["edge"], 0.1), 1)
	for i in MagmaMath.CELLS:
		var r := cell_rect(i)
		draw_style_box(slot, r)
		if lock_mode and int(_tiers[i]) == 0:
			var e := 0.08 + 0.06 * sin(_t * 3.0 + i) + 0.35 * _lit_empty * absf(sin(_t * 25.0 + i * 1.7))
			draw_style_box(UIKit.box(Color(MagmaArt.LAVA, e), 16, Color(MagmaArt.LAVA_HOT, e * 1.6), 2), r.grow(-6.0))
	for c in MagmaMath.COLS:
		if _teased[c] and _mode[c] != "idle":
			var col_rect := Rect2(cell_rect(MagmaMath.idx(c, 0)).position, Vector2(CELL_W, CELL_H * MagmaMath.ROWS + GAP * (MagmaMath.ROWS - 1))).grow(5.0)
			var a := 0.55 + 0.45 * sin(_t * 12.0)
			draw_style_box(UIKit.box(Color(MagmaArt.LAVA_HOT, 0.08 * a), 20, Color(MagmaArt.LAVA_HOT, a), 4, Color(MagmaArt.LAVA, 0.5 * a), 22), col_rect)
	_draw_lava()
	# marquee embers running round the frame
	var per := 2.0 * (size.x + size.y)
	for k in 14:
		var d := fposmod(_t * 150.0 + k * per / 14.0, per)
		var p := _perimeter_point(d)
		var lit := Color(MagmaArt.LAVA_HOT if (_tease or lock_mode) else th["light"], 0.8)
		draw_circle(p, 7.0, Color(lit, 0.18))
		draw_circle(p, 3.0, lit)


## Lava pours down a column, glows, then cools away.
func _draw_lava() -> void:
	for c in _lava.keys():
		var age: float = _t - float(_lava[c])
		if age > 1.6:
			_lava.erase(c)
			continue
		var top := cell_rect(MagmaMath.idx(c, 0)).position - Vector2(4, 4)
		var full := CELL_H * MagmaMath.ROWS + GAP * (MagmaMath.ROWS - 1) + 8.0
		var h := full * clampf(age / 0.45, 0.0, 1.0)
		var fade := 1.0 - clampf((age - 0.9) / 0.7, 0.0, 1.0)
		var rect := Rect2(top, Vector2(CELL_W + 8, h))
		draw_style_box(UIKit.box(Color(MagmaArt.LAVA, 0.55 * fade), 18, Color(MagmaArt.LAVA_HOT, 0.9 * fade), 3, Color(MagmaArt.LAVA, 0.6 * fade), 26), rect)
		# bright molten front and drips
		draw_rect(Rect2(top + Vector2(0, maxf(0.0, h - 10)), Vector2(CELL_W + 8, 10)), Color(MagmaArt.LAVA_HOT, 0.8 * fade))
		for k in 4:
			var x := top.x + 14 + k * 30
			var y := top.y + fposmod(age * 500.0 + k * 90.0, maxf(h, 1.0))
			draw_circle(Vector2(x, y), 5.0, Color(MagmaArt.LAVA_HOT, 0.7 * fade))


func pour_lava(c: int) -> void:
	_lava[c] = _t


func flicker_empty(seconds: float) -> void:
	_lit_empty = seconds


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
		_strips[c].remove_child(ch)
		ch.queue_free()
	_rows[c].clear()


func _put(c: int, k: int, sym: int, blurred: bool, tier: int = 1, label: String = "") -> void:
	var rows: Dictionary = _rows[c]
	if rows.has(k):
		var old: MagmaCell = rows[k]
		_strips[c].remove_child(old)
		old.queue_free()
	var v := MagmaCell.new().setup(sym, CELL, blurred, tier, label)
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
			var v: MagmaCell = rows[k]
			_strips[c].remove_child(v)
			v.queue_free()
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


## Lands the reels on the result, left to right. When 4 or 5 Vaults are already showing and
## there are reels to come, the rest slow right down, glowing, before they land.
func stop_on(grid: Array, tiers: Array, values: Array, quick: bool = false) -> void:
	_grid = grid.duplicate()
	_tiers = tiers.duplicate()
	_values = values.duplicate()
	_pending = MagmaMath.COLS
	var stagger := 0.07 if quick else 0.13
	var vaults := 0
	for c in MagmaMath.COLS:
		if c > 0 and not _hurry:
			var d := stagger
			if vaults >= MagmaMath.LOCK_TRIGGER - 2 and vaults < MagmaMath.LOCK_TRIGGER:
				if not _tease:
					_tease = true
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
			if int(tiers[MagmaMath.idx(c, r)]) > 0:
				vaults += 1
	if _pending > 0:
		await all_stopped
	_tease = false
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
		tw.tween_property(strip, "position:y", target + 18.0, travel).set_trans(Tween.TRANS_LINEAR)
	tw.tween_callback(func() -> void:
		Sfx.play("stop", 0.9 + c * 0.05, -2.0)
		GameState.haptic(10, 0.35))
	tw.tween_property(strip, "position:y", target, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.finished.connect(_on_column_stopped.bind(c))
	_tweens.append(tw)


func hurry() -> void:
	_hurry = true
	for tw in _tweens:
		if tw.is_valid() and tw.is_running():
			tw.set_speed_scale(3.0)


func _on_column_stopped(c: int) -> void:
	_mode[c] = "idle"
	_fill_column(c)
	var vault := false
	var wild := false
	for r in MagmaMath.ROWS:
		var i := MagmaMath.idx(c, r)
		(_views[i] as MagmaCell).land()
		vault = vault or int(_tiers[i]) > 0
		wild = wild or int(_grid[i]) == MagmaMath.WILD
	if vault:
		Sfx.play("wild_land", 0.8 + c * 0.05)
		GameState.haptic(25, 0.8)
	elif wild:
		Sfx.play("wild_land", 1.1 + c * 0.05, -4.0)
	_pending -= 1
	if _pending == 0:
		all_stopped.emit()


# ---------------------------------------------------------------- wins

func show_ways(ways: Array) -> void:
	var winning := {}
	for w in ways:
		var cells: Array = w["cells"]
		var centroid := Vector2.ZERO
		for i in cells:
			winning[i] = true
			centroid += cell_rect(i).get_center()
		centroid /= maxf(cells.size(), 1)
		var text := "+" + UIKit.fmt(int(w["win"]))
		if int(w["ways"]) > 1:
			text += "  %d WAYS" % int(w["ways"])
		add_float(text, centroid, MagmaArt.color(int(w["symbol"])))
	for i in MagmaMath.CELLS:
		var v: MagmaCell = _views[i]
		if winning.has(i):
			v.celebrate()
		else:
			v.set_dim(true)


func clear_wins() -> void:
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
