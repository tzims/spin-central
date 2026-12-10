class_name MiniPreview
extends Control
## Animated attract-mode preview of Volt Grid for the lobby card.

var _grid: Array = []
var _pop: Array = []
var _arcs: Array = []
var _arc_t := 0.0
var _next := 0.5
var _clock := 0.0
var _idle_acc := 0.0
var _rng := RandomNumberGenerator.new()
const CALM_STEP := 0.25


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_rng.randomize()
	_grid = VoltMath.random_grid(_rng)
	_pop.resize(VoltMath.CELLS)
	_pop.fill(0.0)


func _process(delta: float) -> void:
	_clock += delta
	_next -= delta
	_arc_t = maxf(0.0, _arc_t - delta)
	var moving := _arc_t > 0.0
	for i in VoltMath.CELLS:
		_pop[i] = maxf(0.0, _pop[i] - delta * 1.8)
		moving = moving or _pop[i] > 0.0
	if _next <= 0.0:
		_next = 1.8
		_make_cluster()
	# redrawing 15 symbols is costly: full rate only while a cluster lights up, slowly otherwise
	_idle_acc += delta
	if _idle_acc >= (UIKit.IDLE_STEP if moving else CALM_STEP) and UIKit.on_screen(self):
		_idle_acc = 0.0
		queue_redraw()


func _make_cluster() -> void:
	_grid = VoltMath.random_grid(_rng)
	var sym := _rng.randi_range(0, VoltMath.BOLT)
	var cells := [_rng.randi_range(0, VoltMath.CELLS - 1)]
	var tries := 0
	while cells.size() < 4 and tries < 30:
		tries += 1
		var from: int = cells.pick_random()
		var n: int = VoltMath.neighbours(from).pick_random()
		if not cells.has(n):
			cells.append(n)
	_arcs.clear()
	for i in cells:
		_grid[i] = sym
		_pop[i] = 1.0
		for n in VoltMath.neighbours(i):
			if n > i and cells.has(n):
				_arcs.append([i, n, sym])
	_arc_t = 0.9


func _cell_rect(i: int) -> Rect2:
	var cell := minf(size.x / VoltMath.COLS, size.y / VoltMath.ROWS)
	var origin := (size - Vector2(cell * VoltMath.COLS, cell * VoltMath.ROWS)) / 2.0
	return Rect2(origin + Vector2(VoltMath.col_of(i), VoltMath.row_of(i)) * cell, Vector2(cell, cell)).grow(-4.0)


func _draw() -> void:
	var slot := UIKit.box(UIKit.SLOT, 14, Color(1, 1, 1, 0.06), 1)
	for i in VoltMath.CELLS:
		var r := _cell_rect(i)
		draw_style_box(slot, r)
		SymbolArt.draw_symbol(self, _grid[i], r.get_center(), r.size.x * 0.32 * (1.0 + _pop[i] * 0.15), _pop[i], false, _clock)
	if _arc_t > 0.0:
		for a in _arcs:
			SymbolArt.draw_lightning(self, _cell_rect(a[0]).get_center(), _cell_rect(a[1]).get_center(), SymbolArt.color(a[2]), minf(1.0, _arc_t * 2.0), 7.0)
