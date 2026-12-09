class_name SymbolArt
extends RefCounted
## Vector-drawn neon symbols for Volt Grid. No image assets needed, and they stay
## sharp at any screen size. Index matches VoltMath symbol ids.

const COLORS := [
	Color("35e8ff"), # Tri - cyan
	Color("3d7bff"), # Block - electric blue
	Color("4dffb4"), # Ring - mint
	Color("b14dff"), # Prism - purple
	Color("ff3fa4"), # Hex - pink
	Color("ffd23f"), # Bolt - gold
	Color("ffffff"), # Volt Core (wild)
]

const BOLT_SHAPE := [
	Vector2(0.2, -1.0), Vector2(-0.45, 0.12), Vector2(-0.02, 0.12),
	Vector2(-0.22, 1.0), Vector2(0.48, -0.18), Vector2(0.05, -0.18),
]


static func color(sym: int) -> Color:
	return COLORS[clampi(sym, 0, COLORS.size() - 1)]


static func _poly(n: int, r: float, rot: float = 0.0, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := rot + TAU * k / n
		pts.append(offset + Vector2(cos(a), sin(a)) * r)
	return pts


static func bolt_points(r: float, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in BOLT_SHAPE:
		pts.append(offset + p * r)
	return pts


static func _neon(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float, a: float, fill: float = 0.16) -> void:
	ci.draw_colored_polygon(pts, Color(col, fill * a))
	var c := pts.duplicate()
	c.append(pts[0])
	ci.draw_polyline(c, Color(col, 0.12 * a), w * 3.4, true)
	ci.draw_polyline(c, Color(col, 0.3 * a), w * 1.9, true)
	ci.draw_polyline(c, Color(col, a), w, true)
	ci.draw_polyline(c, Color(1, 1, 1, 0.65 * a), maxf(1.2, w * 0.3), true)


static func _neon_ring(ci: CanvasItem, r: float, col: Color, w: float, a: float) -> void:
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(col, 0.12 * a), w * 3.4, true)
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(col, 0.3 * a), w * 1.9, true)
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(col, a), w, true)
	ci.draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(1, 1, 1, 0.65 * a), maxf(1.2, w * 0.3), true)


## Draws `sym` centred at `center` with radius `r`. `highlight` 0..1 brightens the halo;
## `blurred` stretches it vertically for spinning reels.
static func draw_symbol(ci: CanvasItem, sym: int, center: Vector2, r: float, highlight: float = 0.0, blurred: bool = false) -> void:
	var col := color(sym)
	var a := 0.55 if blurred else 1.0
	var w := maxf(2.0, r * 0.1)
	ci.draw_set_transform(center, 0.0, Vector2(0.9, 1.35) if blurred else Vector2.ONE)
	ci.draw_circle(Vector2.ZERO, r * 1.3, Color(col, (0.05 + 0.2 * highlight) * a))
	match sym:
		0:
			_neon(ci, _poly(3, r, -PI / 2.0, Vector2(0, r * 0.12)), col, w, a)
		1:
			_neon(ci, _poly(4, r * 1.0, PI / 4.0), col, w, a)
			ci.draw_colored_polygon(_poly(4, r * 0.42, PI / 4.0), Color(col, 0.5 * a))
		2:
			_neon_ring(ci, r * 0.78, col, w, a)
			ci.draw_circle(Vector2.ZERO, r * 0.22, Color(col, 0.85 * a))
		3:
			var d := PackedVector2Array([Vector2(0, -r * 1.05), Vector2(r * 0.72, 0), Vector2(0, r * 1.05), Vector2(-r * 0.72, 0)])
			_neon(ci, d, col, w, a)
			ci.draw_line(Vector2(-r * 0.72, 0), Vector2(r * 0.72, 0), Color(col, 0.7 * a), w * 0.6, true)
			ci.draw_line(Vector2(0, -r * 1.05), Vector2(0, r * 1.05), Color(col, 0.35 * a), w * 0.5, true)
		4:
			_neon(ci, _poly(6, r, 0.0), col, w, a)
			_neon(ci, _poly(6, r * 0.45, 0.0), col, w * 0.6, a * 0.7, 0.3)
		5:
			var b := bolt_points(r * 1.02)
			ci.draw_colored_polygon(b, Color(col, 0.9 * a))
			_neon(ci, b, col, w * 0.8, a, 0.0)
			ci.draw_colored_polygon(bolt_points(r * 0.5, Vector2(0, -r * 0.05)), Color(1, 1, 1, 0.5 * a))
		6:
			ci.draw_circle(Vector2.ZERO, r * 1.05, Color(UIKit.PINK, 0.22 * a))
			ci.draw_circle(Vector2.ZERO, r * 0.86, Color(UIKit.PURPLE, 0.45 * a))
			_neon_ring(ci, r * 0.92, UIKit.CYAN, w * 0.8, a)
			ci.draw_circle(Vector2.ZERO, r * 0.62, Color(1, 1, 1, 0.96 * a))
			ci.draw_colored_polygon(bolt_points(r * 0.5), Color(UIKit.PURPLE, a))
			if not blurred:
				var pill := Rect2(-r * 0.62, r * 0.7, r * 1.24, r * 0.46)
				ci.draw_style_box(UIKit.box(UIKit.PINK, 999), pill)
				UIKit.draw_text_centered(ci, "WILD", pill.get_center(), int(r * 0.32), Color.WHITE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A jagged lightning line between two points, with glow.
static func draw_lightning(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, alpha: float = 1.0, jitter: float = 12.0) -> void:
	var pts := PackedVector2Array([a])
	var dir := b - a
	var normal := Vector2(-dir.y, dir.x).normalized()
	var segs := 6
	for k in range(1, segs):
		var t := float(k) / segs
		pts.append(a + dir * t + normal * randf_range(-jitter, jitter))
	pts.append(b)
	ci.draw_polyline(pts, Color(col, 0.18 * alpha), 16.0, true)
	ci.draw_polyline(pts, Color(col, 0.55 * alpha), 7.0, true)
	ci.draw_polyline(pts, Color(1, 1, 1, 0.95 * alpha), 2.5, true)
