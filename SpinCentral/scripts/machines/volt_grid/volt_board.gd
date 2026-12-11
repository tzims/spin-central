class_name VoltBoard
extends Control
## The 5x3 Volt Grid: spinning columns, charge frames, lightning and win labels.
##
## Spinning is split in two so a server round-trip never shows as lag:
##   start_spin()       columns start scrolling straight away and keep going
##   await stop_on(g)   once the result is known, columns land left to right on grid g

signal all_stopped

const CELL_W := 124.0
const CELL_H := 206.0
const CELL := Vector2(CELL_W, CELL_H)
const GAP := 8.0
const PAD := 12.0
const STEP_X := CELL_W + GAP
const STEP := CELL_H + GAP # vertical distance between rows on a reel strip
const SPEED := 3900.0 # px per second while spinning
const TEASE_TIME := 1.4 # each remaining reel's spin when the feature is one Volt Core away
const TEASE_SPEED := 700.0 # the reels brake down to this crawl while teasing
const NEAR_TIME := 0.35 # small extra pause when two Volt Cores away
const ROWS_AHEAD := 4 # how many rows scroll in before a column lands

var free_mode := false:
	set(v):
		free_mode = v
		queue_redraw()
## The machine style the player picked (MachineThemes / Economy.COSMETICS).
var theme_id := "teal"

var _strips: Array[Control] = []
## Per column: strip row index -> SymbolView. Row k sits at y = k * STEP.
var _rows: Array[Dictionary] = []
## Per column: "idle", "spinning" or "stopping".
var _mode: Array[String] = []
var _views: Array = []
var _grid: Array = []
var _tweens: Array[Tween] = []
var _pending := 0
var _hurry := false
var _rng := RandomNumberGenerator.new()
var _charges: ChargeLayer
var _arcs: ArcLayer
var _floats: Control
var _t := 0.0
var _tease := false
var _speed: Array[float] = []
var _teased: Array[bool] = []
## Reels still to land when two Volt Cores are already showing: a softer anticipation frame.
var _near: Array[bool] = []


func _init() -> void:
	custom_minimum_size = Vector2(PAD * 2.0 + CELL_W * VoltMath.COLS + GAP * (VoltMath.COLS - 1), PAD * 2.0 + CELL_H * VoltMath.ROWS + GAP * (VoltMath.ROWS - 1))
	mouse_filter = MOUSE_FILTER_IGNORE
	_views.resize(VoltMath.CELLS)


func _ready() -> void:
	_rng.randomize()
	for c in VoltMath.COLS:
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = MOUSE_FILTER_IGNORE
		clip.position = Vector2(PAD + c * STEP_X, PAD)
		clip.size = Vector2(CELL_W, CELL_H * VoltMath.ROWS + GAP * (VoltMath.ROWS - 1))
		add_child(clip)
		var strip := Control.new()
		strip.mouse_filter = MOUSE_FILTER_IGNORE
		clip.add_child(strip)
		_strips.append(strip)
		_rows.append({})
		_mode.append("idle")
		_speed.append(SPEED)
		_teased.append(false)
		_near.append(false)
	_charges = ChargeLayer.new()
	_charges.board = self
	_arcs = ArcLayer.new()
	_floats = Control.new()
	_floats.mouse_filter = MOUSE_FILTER_IGNORE
	for layer in [_charges, _arcs, _floats]:
		layer.position = Vector2.ZERO
		layer.size = custom_minimum_size
		add_child(layer)
	if _grid.is_empty():
		set_grid(VoltMath.random_grid(_rng))


func cell_rect(i: int) -> Rect2:
	return Rect2(Vector2(PAD + VoltMath.col_of(i) * STEP_X, PAD + VoltMath.row_of(i) * STEP), CELL)


func current_grid() -> Array:
	return _grid.duplicate()


func set_grid(grid: Array) -> void:
	_grid = grid.duplicate()
	if _strips.is_empty():
		return
	for c in VoltMath.COLS:
		_fill_column(c, _column_of(_grid, c))


## A copy of the charge on each cell.
func charges() -> Array:
	return _charges.charges.duplicate()


func set_charges(arr: Array, animate: bool) -> void:
	_charges.set_charges(arr, animate)


func _column_of(grid: Array, c: int) -> Array:
	return [grid[VoltMath.idx(c, 0)], grid[VoltMath.idx(c, 1)], grid[VoltMath.idx(c, 2)]]


# ---------------------------------------------------------------- drawing

var _idle_acc := 0.0


func _process(delta: float) -> void:
	_t += delta
	# Marquee lights and tease frames: every frame while reels move or a tease pulses,
	# otherwise 30 times a second.
	_idle_acc += delta
	if _tease or not _mode.all(func(m: String) -> bool: return m == "idle") or _idle_acc >= UIKit.IDLE_STEP:
		_idle_acc = 0.0
		queue_redraw()
	for c in VoltMath.COLS:
		if _mode[c] == "spinning":
			_strips[c].position.y += _speed[c] * delta
			_ensure_rows(c)


func _draw() -> void:
	var th := MachineThemes.colors(theme_id, _t)
	var edge: Color = Color(th["edge"], 0.6)
	var glow := Color(th["edge"], 0.14 + 0.05 * sin(_t * 2.0))
	if _tease:
		edge = UIKit.GOLD
		glow = Color(UIKit.GOLD, 0.35 + 0.3 * sin(_t * 14.0))
	elif free_mode:
		edge = UIKit.BLUE
		glow = Color(UIKit.PINK, 0.4 + 0.25 * sin(_t * 5.0))
	var styled := MachineThemes.themed(theme_id)
	if styled:
		# a bought style brings its own bezel, cabinet pattern and ornaments
		MachineThemes.draw_board(self, size, theme_id, _t, edge, glow)
	else:
		var halo := UIKit.box(Color.TRANSPARENT, 32, Color.TRANSPARENT, 0, glow, 30)
		draw_style_box(halo, Rect2(Vector2.ZERO, size))
		UIKit.draw_box(self, Rect2(Vector2.ZERO, size), th["body"], 30, edge, 3)
	var slot := MachineThemes.slot_box(theme_id, _t) if styled else UIKit.box(th["slot"], 18, Color(th["edge"], 0.08), 1)
	for i in VoltMath.CELLS:
		draw_style_box(slot, cell_rect(i))
	# Reels still spinning during a tease get a pulsing gold frame.
	for c in VoltMath.COLS:
		if _teased[c] and _mode[c] != "idle":
			var col_rect := Rect2(cell_rect(VoltMath.idx(c, 0)).position, Vector2(CELL_W, CELL_H * VoltMath.ROWS + GAP * (VoltMath.ROWS - 1))).grow(5.0)
			var a := 0.55 + 0.45 * sin(_t * 12.0)
			UIKit.draw_box(self, col_rect, Color(UIKit.GOLD, 0.08 * a), 20, Color(UIKit.GOLD, a), 4, Color(UIKit.GOLD, 0.5 * a), 22)
	# Two Volt Cores showing: a softer electric frame on the reels still spinning.
	for c in VoltMath.COLS:
		if _near[c] and not _teased[c] and _mode[c] != "idle":
			var nr := Rect2(cell_rect(VoltMath.idx(c, 0)).position, Vector2(CELL_W, CELL_H * VoltMath.ROWS + GAP * (VoltMath.ROWS - 1))).grow(4.0)
			var na := 0.4 + 0.3 * sin(_t * 9.0 + c)
			UIKit.draw_box(self, nr, Color(UIKit.CYAN, 0.05 * na), 20, Color(UIKit.CYAN, na), 3, Color(UIKit.CYAN, 0.35 * na), 16)
	# Marquee lights running around the frame.
	if styled:
		MachineThemes.draw_marquee(self, size, theme_id, _t, UIKit.GOLD if (_tease or free_mode) else Color.TRANSPARENT)
		return
	var per := 2.0 * (size.x + size.y)
	for k in 14:
		var d := fposmod(_t * 160.0 + k * per / 14.0, per)
		var p := _perimeter_point(d)
		var lit := Color(UIKit.GOLD if (_tease or free_mode) else MachineThemes.colors(theme_id, _t, k * 0.07)["light"], 0.8)
		UIKit.disc(self, p, 7.0, Color(lit, 0.18))
		UIKit.disc(self, p, 3.0, lit)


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


# ---------------------------------------------------------------- strip management

func _clear_strip(c: int) -> void:
	for ch in _strips[c].get_children():
		_release(c, ch)
	_rows[c].clear()


## Spinning symbols are recycled rather than freed: a reel shows about 18 new symbols a second.
var _pool: Array[SymbolView] = []


func _release(c: int, v: Node) -> void:
	_strips[c].remove_child(v)
	if v is SymbolView and (v as SymbolView).blurred and _pool.size() < 48:
		_pool.append(v)
	else:
		v.queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for v in _pool:
			v.free()
		_pool.clear()


func _put(c: int, k: int, sym: int, blurred: bool) -> void:
	var rows: Dictionary = _rows[c]
	if rows.has(k):
		_release(c, rows[k])
	var v: SymbolView = _pool.pop_back() if blurred and not _pool.is_empty() else SymbolView.new()
	v.setup(sym, CELL, blurred)
	v.position = Vector2(0, k * STEP)
	_strips[c].add_child(v)
	rows[k] = v


func _fill_column(c: int, syms: Array) -> void:
	_clear_strip(c)
	_strips[c].position = Vector2.ZERO
	for r in VoltMath.ROWS:
		_put(c, r, syms[r], false)
		_views[VoltMath.idx(c, r)] = _rows[c][r]


func _top_row(c: int) -> int:
	return floori(-_strips[c].position.y / STEP)


## Keeps blurred rows ready above the window (rows scroll downwards) and drops ones far below.
func _ensure_rows(c: int) -> void:
	var top := _top_row(c)
	var rows: Dictionary = _rows[c]
	for k in range(top - ROWS_AHEAD - 3, top + 1):
		if not rows.has(k):
			_put(c, k, VoltMath.roll_symbol(_rng), true)
	for k in rows.keys():
		if k > top + VoltMath.ROWS + 1:
			_release(c, rows[k])
			rows.erase(k)


# ---------------------------------------------------------------- spin

func start_spin() -> void:
	_hurry = false
	_tweens.clear()
	for c in VoltMath.COLS:
		_mode[c] = "kick"
		_speed[c] = SPEED
		_teased[c] = false
		_near[c] = false
		_ensure_rows(c)
		var tw := create_tween()
		tw.tween_property(_strips[c], "position:y", _strips[c].position.y - 22.0, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(c * 0.03)
		tw.tween_callback(func() -> void: _mode[c] = "spinning")


## Lands the columns on `final_grid`, left to right. Await it.
## When the reels already landed hold one Volt Core short of the feature (Overload, or +3
## spins during it), the remaining reels spin on a little longer with a rising sound.
func stop_on(final_grid: Array, quick: bool = false) -> void:
	_pending = VoltMath.COLS
	var stagger := 0.07 if quick else 0.13
	var need: int = VoltMath.RETRIGGER_WILDS if free_mode else VoltMath.TRIGGER_WILDS
	var wilds := 0
	for c in VoltMath.COLS:
		if c > 0 and not _hurry:
			var d := stagger
			if wilds == need - 1:
				# One Volt Core away: every reel still spinning brakes to a crawl, glows gold,
				# and lands one at a time with a rising sound.
				if not _tease:
					_tease = true
					for k in range(c, VoltMath.COLS):
						_teased[k] = true
						var col_i := k
						create_tween().tween_method(func(s: float) -> void: _speed[col_i] = s, SPEED, TEASE_SPEED, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
				Sfx.play("tease", 1.0 + 0.08 * (c - 1))
				GameState.haptic(30, 0.5)
				d = TEASE_TIME * (0.65 if quick else 1.0)
			elif not free_mode and wilds == need - 2:
				# Two Volt Cores showing: they flash, the reels still to land get a soft
				# pulsing frame and a charge-up sound, and each lands a beat later.
				if not _near[c]:
					for k in range(c, VoltMath.COLS):
						_near[k] = true
					for i in VoltMath.CELLS:
						if VoltMath.col_of(i) < c and is_instance_valid(_views[i]) and _views[i] is SymbolView and (_views[i] as SymbolView).symbol == VoltMath.WILD:
							(_views[i] as SymbolView).glint()
					Sfx.play("charge", 1.1, -4.0)
				d = stagger + NEAR_TIME * (0.5 if quick else 1.0)
			await get_tree().create_timer(d).timeout
		var finals := _column_of(final_grid, c)
		_stop_column(c, finals)
		for s in finals:
			if s == VoltMath.WILD:
				wilds += 1
	if _pending > 0:
		await all_stopped
	_tease = false
	for k in VoltMath.COLS:
		_near[k] = false
	queue_redraw()
	_grid = final_grid.duplicate()


func _stop_column(c: int, finals: Array) -> void:
	while _mode[c] == "kick":
		await get_tree().process_frame
	_mode[c] = "stopping"
	var strip := _strips[c]
	var f := _top_row(c) - ROWS_AHEAD
	_put(c, f - 1, VoltMath.roll_symbol(_rng), false)
	for r in VoltMath.ROWS:
		_put(c, f + r, finals[r], false)
	var target := -f * STEP
	var teased := _teased[c] and not _hurry
	var travel := (target + 18.0 - strip.position.y) / maxf(_speed[c], 1.0)
	var tw := create_tween()
	if _hurry:
		tw.set_speed_scale(3.0)
	if teased:
		# creeps in, slowing right down before the last symbol settles
		tw.tween_property(strip, "position:y", target + 18.0, travel * 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(strip, "position:y", target + 18.0, travel).set_trans(Tween.TRANS_LINEAR)
	tw.tween_callback(func() -> void:
		Sfx.play("stop", 0.92 + c * 0.06, -2.0)
		GameState.haptic(10, 0.35))
	tw.tween_property(strip, "position:y", target, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.finished.connect(_on_column_stopped.bind(c, finals))
	_tweens.append(tw)


func hurry() -> void:
	_hurry = true
	for tw in _tweens:
		if tw.is_valid() and tw.is_running():
			tw.set_speed_scale(3.0)


func _on_column_stopped(c: int, finals: Array) -> void:
	_mode[c] = "idle"
	_fill_column(c, finals)
	var has_wild := false
	for r in VoltMath.ROWS:
		_views[VoltMath.idx(c, r)].land()
		if finals[r] == VoltMath.WILD:
			has_wild = true
	if has_wild:
		Sfx.play("wild_land", 1.0 + c * 0.05)
		GameState.haptic(25, 0.8)
	_pending -= 1
	if _pending == 0:
		all_stopped.emit()


# ---------------------------------------------------------------- wins

func show_clusters(clusters: Array) -> void:
	var winning := {}
	var arcs := []
	for cl in clusters:
		var col := SymbolArt.color(cl["symbol"])
		var cells: Array = cl["cells"]
		var members := {}
		for i in cells:
			members[i] = true
			winning[i] = true
		var centroid := Vector2.ZERO
		for i in cells:
			centroid += cell_rect(i).get_center()
			for n in VoltMath.neighbours(i):
				if n > i and members.has(n):
					arcs.append({"a": cell_rect(i).get_center(), "b": cell_rect(n).get_center(), "color": col})
		centroid /= cells.size()
		var text := "+" + UIKit.fmt(cl["win"])
		if cl["multiplier"] > 1:
			text += "  x%d" % cl["multiplier"]
		_add_float(text, centroid, col)
	for i in VoltMath.CELLS:
		var v: SymbolView = _views[i]
		if winning.has(i):
			v.celebrate()
		else:
			v.set_dim(true)
	_arcs.show_arcs(arcs)


func clear_wins() -> void:
	_arcs.clear()
	for ch in _floats.get_children():
		ch.queue_free()
	for v in _views:
		if is_instance_valid(v):
			v.reset()


func _add_float(text: String, pos: Vector2, col: Color) -> void:
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.BG_DEEP, 0.85), 999, col, 2, Color(col, 0.5), 12, 8.0))
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	var l := UIKit.label(text, 30, Color.WHITE, 900, HORIZONTAL_ALIGNMENT_CENTER)
	holder.add_child(l)
	_floats.add_child(holder)
	await get_tree().process_frame
	if not is_instance_valid(holder):
		return
	holder.size = holder.get_combined_minimum_size()
	holder.position = (pos - holder.size / 2.0).clamp(Vector2.ZERO, size - holder.size)
	holder.pivot_offset = holder.size / 2.0
	holder.scale = Vector2(0.3, 0.3)
	create_tween().tween_property(holder, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
