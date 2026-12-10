class_name MagmaPreview
extends Control
## Animated preview of Magma Vaults for the lobby card: Vaults glow and lava runs down a reel.

var _screen: Dictionary = {}
var _pop: Array = []
var _lava := -1
var _lava_t := 0.0
var _next := 0.6
var _clock := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_rng.randomize()
	_pop.resize(MagmaMath.CELLS)
	_pop.fill(0.0)
	_roll()


func _roll() -> void:
	_screen = MagmaMath.random_screen(_rng)
	# always show a few Vaults, so the card says what the game is about
	for k in 3:
		var i := _rng.randi_range(0, MagmaMath.CELLS - 1)
		_screen["grid"][i] = MagmaMath.VAULT
		_screen["tiers"][i] = [1, 1, 2, 3][_rng.randi_range(0, 3)]
		_screen["values"][i] = MagmaMath.VALUES[_screen["tiers"][i]].pick_random()
		_pop[i] = 1.0
	_lava = _rng.randi_range(0, MagmaMath.COLS - 1)
	_lava_t = 1.2


func _process(delta: float) -> void:
	_clock += delta
	_next -= delta
	_lava_t = maxf(0.0, _lava_t - delta)
	for i in MagmaMath.CELLS:
		_pop[i] = maxf(0.0, _pop[i] - delta * 1.5)
	if _next <= 0.0:
		_next = 1.8
		_roll()
	queue_redraw()


func _cell_rect(i: int) -> Rect2:
	var cell := minf(size.x / MagmaMath.COLS, size.y / MagmaMath.ROWS)
	var origin := (size - Vector2(cell * MagmaMath.COLS, cell * MagmaMath.ROWS)) / 2.0
	return Rect2(origin + Vector2(MagmaMath.col_of(i), MagmaMath.row_of(i)) * cell, Vector2(cell, cell)).grow(-3.0)


func _draw() -> void:
	var slot := UIKit.box(Color(0.06, 0.03, 0.02, 0.8), 12, Color(MagmaArt.ORANGE, 0.12), 1)
	for i in MagmaMath.CELLS:
		draw_style_box(slot, _cell_rect(i))
	if _lava >= 0 and _lava_t > 0.0:
		var top := _cell_rect(MagmaMath.idx(_lava, 0))
		var bottom := _cell_rect(MagmaMath.idx(_lava, MagmaMath.ROWS - 1))
		var k := clampf((1.2 - _lava_t) / 0.4, 0.0, 1.0)
		var fade := minf(1.0, _lava_t / 0.4)
		var rect := Rect2(top.position, Vector2(top.size.x, (bottom.end.y - top.position.y) * k))
		draw_style_box(UIKit.box(Color(MagmaArt.LAVA, 0.45 * fade), 12, Color(MagmaArt.LAVA_HOT, 0.8 * fade), 2), rect)
	for i in MagmaMath.CELLS:
		var r := _cell_rect(i)
		var sym: int = _screen["grid"][i]
		var t: int = _screen["tiers"][i]
		var label := UIKit.fmt_short(int(_screen["values"][i]) * 100) if sym == MagmaMath.VAULT else ""
		MagmaArt.draw_symbol(self, sym, r.get_center(), r.size.x * 0.4 * (1.0 + _pop[i] * 0.15), _pop[i], false, _clock, maxi(t, 1), label)
