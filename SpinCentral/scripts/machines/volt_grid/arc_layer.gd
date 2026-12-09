class_name ArcLayer
extends Control
## Crackling lightning between linked cells of a winning cluster.

var _arcs: Array = []
var _timer := 0.0
var _life := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## arcs: Array of {"a": Vector2, "b": Vector2, "color": Color}
func show_arcs(arcs: Array) -> void:
	_arcs = arcs
	_life = 0.0
	queue_redraw()


func clear() -> void:
	_arcs = []
	queue_redraw()


func _process(delta: float) -> void:
	if _arcs.is_empty():
		return
	_life += delta
	_timer += delta
	if _timer > 0.045:
		_timer = 0.0
		queue_redraw()


func _draw() -> void:
	var alpha := 1.0 if _life < 1.2 else lerpf(1.0, 0.45, clampf((_life - 1.2) / 0.8, 0.0, 1.0))
	for arc in _arcs:
		SymbolArt.draw_lightning(self, arc["a"], arc["b"], arc["color"], alpha, 11.0)
