class_name Burst
extends Control
## Lightweight spark/coin particles drawn directly (no textures, works on every renderer).

## Most particles alive at once, so the biggest celebrations stay cheap to draw.
const MAX_PARTS := 250

var gravity := 1100.0
var _parts: Array = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func emit(at: Vector2, count: int, colors: Array, speed: float = 750.0, up_bias: float = 0.45) -> void:
	for k in mini(count, MAX_PARTS - _parts.size()):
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


## Drawn in passes (all trails, then all glows, then all cores, then coins) so draws of the same
## kind sit next to each other and batch together.
func _draw() -> void:
	for p in _parts:
		if not p["coin"]:
			var a: float = 1.0 - p["l"] / p["m"]
			var v: Vector2 = p["v"]
			draw_line(p["p"], p["p"] - v * 0.025, Color(p["c"], 0.5 * a), p["s"] * 0.7)
	for p in _parts:
		if not p["coin"]:
			UIKit.disc(self, p["p"], p["s"] * 1.8, Color(p["c"], 0.15 * (1.0 - p["l"] / p["m"])))
	for p in _parts:
		if not p["coin"]:
			var col: Color = p["c"]
			UIKit.disc(self, p["p"], p["s"] * 0.7, Color(col.lerp(Color.WHITE, 0.5), 1.0 - p["l"] / p["m"]))
	for p in _parts:
		if p["coin"]:
			var a: float = 1.0 - p["l"] / p["m"]
			var s: float = p["s"]
			draw_set_transform(p["p"], 0.0, Vector2(absf(sin(p["l"] * 9.0)) * 0.9 + 0.1, 1.0))
			UIKit.disc(self, Vector2.ZERO, s * 1.3, Color(UIKit.GOLD, a))
			UIKit.disc(self, Vector2.ZERO, s * 0.8, Color(UIKit.GOLD.darkened(0.25), a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
