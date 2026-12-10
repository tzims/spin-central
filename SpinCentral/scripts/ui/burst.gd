class_name Burst
extends Control
## Lightweight spark/coin particles drawn directly (no textures, works on every renderer).

var gravity := 1100.0
var _parts: Array = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func emit(at: Vector2, count: int, colors: Array, speed: float = 750.0, up_bias: float = 0.45) -> void:
	for k in count:
		var ang := randf() * TAU
		var sp := randf_range(0.25, 1.0) * speed
		_parts.append({
			"p": at,
			"v": Vector2(cos(ang), sin(ang)) * sp + Vector2(0, -speed * up_bias),
			"l": 0.0,
			"m": randf_range(0.7, 1.5),
			"c": colors.pick_random(),
			"s": randf_range(4.0, 10.0),
			"coin": randf() < 0.35,
		})


func is_active() -> bool:
	return not _parts.is_empty()


func _process(delta: float) -> void:
	if _parts.is_empty():
		return
	var keep: Array = []
	for p in _parts:
		var v: Vector2 = p["v"]
		v.y += gravity * delta
		v *= 0.995
		p["v"] = v
		p["p"] = p["p"] + v * delta
		p["l"] = p["l"] + delta
		if p["l"] < p["m"]:
			keep.append(p)
	_parts = keep
	queue_redraw()


func _draw() -> void:
	for p in _parts:
		var a: float = 1.0 - p["l"] / p["m"]
		var pos: Vector2 = p["p"]
		var col: Color = p["c"]
		var s: float = p["s"]
		if p["coin"]:
			draw_set_transform(pos, 0.0, Vector2(absf(sin(p["l"] * 9.0)) * 0.9 + 0.1, 1.0))
			UIKit.disc(self, Vector2.ZERO, s * 1.3, Color(UIKit.GOLD, a))
			UIKit.disc(self, Vector2.ZERO, s * 0.8, Color(UIKit.GOLD.darkened(0.25), a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var v: Vector2 = p["v"]
			draw_line(pos, pos - v * 0.025, Color(col, 0.5 * a), s * 0.7, true)
			UIKit.disc(self, pos, s * 1.8, Color(col, 0.15 * a))
			UIKit.disc(self, pos, s * 0.7, Color(col.lerp(Color.WHITE, 0.5), a))
