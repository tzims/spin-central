class_name SymbolArt
extends RefCounted
## Volt Grid symbols, drawn as faceted, lit gems (no image files, sharp at any size).
## Index matches VoltMath symbol ids. Light comes from the top left.

const COLORS := [
	Color("2ee6cf"), # Tri - teal
	Color("3b82ff"), # Block - electric blue
	Color("35d37c"), # Ring - emerald
	Color("9a7cff"), # Prism - amethyst
	Color("ff5a64"), # Hex - ruby
	Color("ffc83d"), # Bolt - gold
	Color("9fe8ff"), # Volt Core (wild)
]

const LIGHT := Vector2(-0.55, -0.83)

const BOLT_SHAPE := [
	Vector2(0.2, -1.0), Vector2(-0.45, 0.12), Vector2(-0.02, 0.12),
	Vector2(-0.22, 1.0), Vector2(0.48, -0.18), Vector2(0.05, -0.18),
]


static func color(sym: int) -> Color:
	return COLORS[clampi(sym, 0, COLORS.size() - 1)]


static func _poly(n: int, r: float, rot: float = 0.0, offset: Vector2 = Vector2.ZERO, squash: Vector2 = Vector2.ONE) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := rot + TAU * k / n
		pts.append(offset + Vector2(cos(a), sin(a)) * r * squash)
	return pts


static func bolt_points(r: float, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in BOLT_SHAPE:
		pts.append(offset + p * r)
	return pts


static func _scaled(pts: PackedVector2Array, k: float, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p * k + offset)
	return out


static func _shade(col: Color, b: float) -> Color:
	return col.lightened(0.55 * b) if b > 0.0 else col.darkened(-0.5 * b)


## A cut gem: outer outline, bevelled facets lit from the top left, a bright table and a sparkle.
static func _gem(ci: CanvasItem, outer: PackedVector2Array, col: Color, r: float, a: float, inner_k: float = 0.56, highlight: float = 0.0, t: float = 0.0, shine: float = -1.0) -> void:
	var n := outer.size()
	# soft coloured glow and contact shadow
	ci.draw_colored_polygon(_scaled(outer, 1.2), Color(col, (0.08 + 0.22 * highlight) * a))
	ci.draw_colored_polygon(_scaled(outer, 1.0, Vector2(0, r * 0.09)), Color(0, 0, 0, 0.4 * a))
	var inner := _scaled(outer, inner_k, LIGHT * r * 0.05)
	# bevel facets
	for i in n:
		var j := (i + 1) % n
		var mid := (outer[i] + outer[j]) * 0.5
		var b := mid.normalized().dot(LIGHT)
		var c_out := _shade(col, b * 0.9 - 0.25)
		var c_in := _shade(col, b * 0.9 + 0.1)
		c_out.a = a
		c_in.a = a
		ci.draw_polygon(PackedVector2Array([outer[i], outer[j], inner[j], inner[i]]), PackedColorArray([c_out, c_out, c_in, c_in]))
	# table with a light-to-dark gradient
	var tc := PackedColorArray()
	for p in inner:
		var c := _shade(col, 0.35 + 0.45 * p.normalized().dot(LIGHT))
		c.a = a
		tc.append(c)
	ci.draw_polygon(inner, tc)
	# crisp edges
	var ring := outer.duplicate()
	ring.append(outer[0])
	ci.draw_polyline(ring, Color(col.lightened(0.6), 0.9 * a), maxf(1.5, r * 0.04), true)
	var iring := inner.duplicate()
	iring.append(inner[0])
	ci.draw_polyline(iring, Color(1, 1, 1, 0.28 * a), maxf(1.0, r * 0.025), true)
	_shine(ci, outer, r, shine, a)
	# sparkle (twinkles over time)
	var tw := 0.75 + 0.25 * sin(t * 3.1)
	_sparkle(ci, LIGHT * r * 0.42, r * 0.2 * tw, a * 0.9)
	if highlight > 0.0:
		_sparkle(ci, Vector2(r * 0.45, r * 0.3), r * 0.14 * (0.5 + 0.5 * sin(t * 4.3 + 1.0)), a * highlight)


## A bright diagonal band sliding across the shape. pos 0..1 is how far across it is.
static func _shine(ci: CanvasItem, shape: PackedVector2Array, r: float, pos: float, a: float) -> void:
	if pos < 0.0 or pos > 1.0:
		return
	var x := lerpf(-r * 1.8, r * 1.8, pos)
	var w := r * 0.32
	var band := PackedVector2Array([Vector2(x - w - r, -r * 1.3), Vector2(x + w - r, -r * 1.3), Vector2(x + w + r, r * 1.3), Vector2(x - w + r, r * 1.3)])
	for piece in Geometry2D.intersect_polygons(shape, band):
		ci.draw_colored_polygon(piece, Color(1, 1, 1, 0.38 * a))
	var thin := PackedVector2Array([Vector2(x + w * 1.6 - r, -r * 1.3), Vector2(x + w * 2.0 - r, -r * 1.3), Vector2(x + w * 2.0 + r, r * 1.3), Vector2(x + w * 1.6 + r, r * 1.3)])
	for piece in Geometry2D.intersect_polygons(shape, thin):
		ci.draw_colored_polygon(piece, Color(1, 1, 1, 0.25 * a))


static func _sparkle(ci: CanvasItem, p: Vector2, s: float, a: float) -> void:
	if s < 1.5 or a <= 0.01:
		return # too small to see (and a zero-size star can't be drawn)
	var w := s * 0.18
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(w, 0), p + Vector2(0, s), p + Vector2(-w, 0)]), Color(1, 1, 1, a))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.7, 0), p + Vector2(0, w), p + Vector2(s * 0.7, 0), p + Vector2(0, -w)]), Color(1, 1, 1, a))
	ci.draw_circle(p, s * 0.16, Color(1, 1, 1, a))


static func _outline(sym: int, r: float) -> PackedVector2Array:
	match sym:
		0:
			return _poly(3, r * 1.08, -PI / 2.0, Vector2(0, r * 0.16))
		1:
			# cushion square with cut corners
			var k := r * 0.86
			var c := r * 0.26
			return PackedVector2Array([Vector2(-k + c, -k), Vector2(k - c, -k), Vector2(k, -k + c), Vector2(k, k - c), Vector2(k - c, k), Vector2(-k + c, k), Vector2(-k, k - c), Vector2(-k, -k + c)])
		2:
			return _poly(14, r * 0.92, 0.0)
		3:
			return PackedVector2Array([Vector2(0, -r * 1.08), Vector2(r * 0.74, -r * 0.18), Vector2(0, r * 1.08), Vector2(-r * 0.74, -r * 0.18)])
		4:
			return _poly(6, r * 0.98, 0.0)
		5:
			return bolt_points(r * 1.05)
	return _poly(8, r)


## Draws `sym` centred at `center` with radius `r`. `highlight` 0..1 brightens it for wins;
## `blurred` stretches it vertically for spinning reels. `t` animates the Volt Core.
static func draw_symbol(ci: CanvasItem, sym: int, center: Vector2, r: float, highlight: float = 0.0, blurred: bool = false, t: float = 0.0, shine: float = -1.0) -> void:
	var col := color(sym)
	var a := 0.6 if blurred else 1.0
	ci.draw_set_transform(center, 0.0, Vector2(0.92, 1.4) if blurred else Vector2.ONE)
	if sym == VoltMath.WILD:
		_volt_core(ci, r, a, highlight, blurred, t, shine)
	else:
		_gem(ci, _outline(sym, r), col, r, a, 0.5 if sym == 5 else 0.56, highlight, t, shine)
		if sym == 2:
			# emerald ring: a dark centre so it reads as a ring at a glance
			ci.draw_circle(Vector2(0, r * 0.02), r * 0.26, Color(0.02, 0.06, 0.04, 0.85 * a))
			ci.draw_arc(Vector2(0, r * 0.02), r * 0.26, 0, TAU, 32, Color(col.lightened(0.5), 0.8 * a), maxf(1.5, r * 0.04), true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The wild: a crackling energy core with orbiting arcs and a gold bolt.
static func _volt_core(ci: CanvasItem, r: float, a: float, highlight: float, blurred: bool, t: float, shine: float = -1.0) -> void:
	var blue := Color("3b82ff")
	var cyan := Color("8ff3ff")
	for k in 4:
		ci.draw_circle(Vector2.ZERO, r * (1.35 - k * 0.12), Color(blue, (0.05 + 0.06 * highlight) * a))
	ci.draw_circle(Vector2(0, r * 0.08), r * 0.98, Color(0, 0, 0, 0.45 * a))
	# dark glass sphere with a lit top
	var sphere := _poly(32, r * 0.92)
	var sc := PackedColorArray()
	for p in sphere:
		var c := Color("0b1a3a").lerp(Color("2f5fd0"), clampf(0.5 + 0.6 * p.normalized().dot(LIGHT), 0.0, 1.0))
		c.a = a
		sc.append(c)
	ci.draw_polygon(sphere, sc)
	# energy core
	ci.draw_circle(Vector2.ZERO, r * 0.58, Color(cyan, 0.35 * a))
	ci.draw_circle(Vector2.ZERO, r * 0.44, Color(0.85, 0.97, 1.0, 0.95 * a))
	# orbiting arcs
	for k in 3:
		var start := t * (2.4 + k * 0.7) + k * TAU / 3.0
		ci.draw_arc(Vector2.ZERO, r * (0.74 + k * 0.06), start, start + 1.6, 18, Color(cyan, 0.9 * a), maxf(2.0, r * 0.06), true)
	ci.draw_arc(Vector2.ZERO, r * 0.92, 0, TAU, 48, Color(cyan.lightened(0.3), 0.85 * a), maxf(1.5, r * 0.045), true)
	var bolt := bolt_points(r * 0.42)
	ci.draw_colored_polygon(_scaled(bolt, 1.0, Vector2(0, r * 0.03)), Color(0.2, 0.1, 0.0, 0.5 * a))
	ci.draw_colored_polygon(bolt, Color("ffc83d", a))
	ci.draw_colored_polygon(bolt_points(r * 0.22, Vector2(0, -r * 0.04)), Color(1, 1, 1, 0.7 * a))
	_shine(ci, sphere, r, shine, a)
	_sparkle(ci, LIGHT * r * 0.6, r * 0.18 * (0.7 + 0.3 * sin(t * 3.7)), 0.9 * a)
	if not blurred:
		# crackling sparks jump off the core a few times a second
		var tick := int(t * 7.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = tick * 7919 + int(r)
		for k in 2 + int(highlight * 3.0):
			var ang := rng.randf() * TAU
			var from := Vector2(cos(ang), sin(ang)) * r * 0.9
			var to := Vector2(cos(ang + rng.randf_range(-0.4, 0.4)), sin(ang + rng.randf_range(-0.4, 0.4))) * r * rng.randf_range(1.12, 1.3)
			var fade := 1.0 - fmod(t * 7.0, 1.0)
			draw_lightning(ci, from, to, Color("8ff3ff"), fade * (0.55 + 0.45 * highlight) * a, r * 0.07)
		var pill := Rect2(-r * 0.62, r * 0.74, r * 1.24, r * 0.44)
		ci.draw_style_box(UIKit.box(UIKit.PINK, 999, Color(1, 1, 1, 0.6), 2), pill)
		UIKit.draw_text_centered(ci, "WILD", pill.get_center(), int(r * 0.3), Color.WHITE)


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
