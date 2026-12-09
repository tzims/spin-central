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


func setup(sym: int, cell: float, is_blurred: bool = false) -> SymbolView:
	symbol = sym
	blurred = is_blurred
	size = Vector2(cell, cell)
	pivot_offset = size / 2.0
	mouse_filter = MOUSE_FILTER_IGNORE
	return self


func _draw() -> void:
	SymbolArt.draw_symbol(self, symbol, size / 2.0, size.x * 0.32, highlight, blurred)


func land() -> void:
	scale = Vector2(1.08, 0.86)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func celebrate() -> void:
	if _pulse:
		_pulse.kill()
	highlight = 1.0
	_pulse = create_tween().set_loops(4)
	_pulse.tween_property(self, "scale", Vector2(1.12, 1.12), 0.18).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)


func set_dim(on: bool) -> void:
	create_tween().tween_property(self, "modulate:a", 0.28 if on else 1.0, 0.18)


func reset() -> void:
	if _pulse:
		_pulse.kill()
	highlight = 0.0
	scale = Vector2.ONE
	modulate.a = 1.0
