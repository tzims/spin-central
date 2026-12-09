class_name SymbolView
extends Control
## One symbol on the Volt Grid board.

var symbol := 0
var blurred := false
var highlight := 0.0:
	set(v):
		highlight = v
		queue_redraw()
var _pulse: Tween
var _flash := 0.0
var _t := 0.0


func setup(sym: int, cell: Vector2, is_blurred: bool = false) -> SymbolView:
	symbol = sym
	blurred = is_blurred
	size = cell
	pivot_offset = size / 2.0
	mouse_filter = MOUSE_FILTER_IGNORE
	_t = randf() * 10.0
	set_process(sym == VoltMath.WILD and not is_blurred)
	return self


func _process(delta: float) -> void:
	_t += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.4)
	queue_redraw()


func radius() -> float:
	return minf(size.x * 0.4, size.y * 0.3)


func _draw() -> void:
	var c := size / 2.0 + Vector2(0, -size.y * 0.02)
	if _flash > 0.0:
		var k := 1.0 - _flash
		var col := SymbolArt.color(symbol)
		draw_circle(c, radius() * (0.8 + k * 0.9), Color(col, 0.22 * _flash))
		draw_arc(c, radius() * (0.9 + k * 1.1), 0, TAU, 40, Color(col.lightened(0.4), 0.9 * _flash), 3.0 + 5.0 * _flash, true)
	SymbolArt.draw_symbol(self, symbol, c, radius(), highlight, blurred, _t)


## Landing: a squash and settle. High symbols and Volt Cores also flash.
func land() -> void:
	scale = Vector2(1.1, 0.84)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if symbol >= VoltMath.HEX:
		_flash = 1.0
		set_process(true)


func celebrate() -> void:
	if _pulse:
		_pulse.kill()
	highlight = 1.0
	_flash = 1.0
	set_process(true)
	_pulse = create_tween().set_loops(4)
	_pulse.tween_property(self, "scale", Vector2(1.14, 1.14), 0.18).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)


func set_dim(on: bool) -> void:
	create_tween().tween_property(self, "modulate:a", 0.25 if on else 1.0, 0.18)


func reset() -> void:
	if _pulse:
		_pulse.kill()
	highlight = 0.0
	scale = Vector2.ONE
	modulate.a = 1.0
