class_name SymbolArt
extends RefCounted
## Volt Grid symbols, drawn in code as real gem cuts (sharp at any size, no image files).
## Index matches VoltMath symbol ids, lowest value first:
##   0 Amethyst (trillion)  1 Topaz (pear)  2 Emerald (step cut)  3 Sapphire (oval)
##   4 Ruby (heart)  5 Diamond (round brilliant)  6 Volt Core (wild)
## The light drifts slowly, so facets catch it and glint; the diamond throws rainbow fire.

const COLORS := [
	Color("a066ff"), # Amethyst
	Color("ffb02e"), # Topaz
	Color("19d27a"), # Emerald
	Color("2f6dff"), # Sapphire
	Color("ff2d55"), # Ruby
	Color("cfeeff"), # Diamond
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


# ---------------------------------------------------------------- gem outlines

static func _outline(sym: int, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match sym:
		0: # trillion: a triangle with softly curved sides
			for k in 15:
				var a := -PI / 2.0 + TAU * k / 15.0
				var rad := r * (0.8 + 0.28 * pow(absf(cos(1.5 * (a + PI / 2.0))), 3.0))
				pts.append(Vector2(cos(a), sin(a)) * rad + Vector2(0, r * 0.1))
		1: # pear: pointed top, round bottom
			for k in 18:
				var a := TAU * k / 18.0
				var w := 0.3 + 0.7 * (1.0 - cos(a)) / 2.0
				pts.append(Vector2(sin(a) * r * 0.8 * w, -cos(a) * r * 1.05 + r * 0.06))
		2: # emerald cut: tall rectangle with clipped corners
			var w := r * 0.76
			var h := r * 1.02
			var c := r * 0.26
			pts = PackedVector2Array([Vector2(-w + c, -h), Vector2(w - c, -h), Vector2(w, -h + c), Vector2(w, h - c), Vector2(w - c, h), Vector2(-w + c, h), Vector2(-w, h - c), Vector2(-w, -h + c)])
		3: # oval
			pts = _poly(18, r, -PI / 2.0, Vector2.ZERO, Vector2(0.8, 1.04))
		4: # heart
			for k in 20:
				var a := TAU * k / 20.0
				var x := 16.0 * pow(sin(a), 3.0)
				var y := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
				pts.append(Vector2(x, y + 2.5) * r / 16.0)
		5: # round brilliant
			pts = _poly(16, r * 0.98, -PI / 2.0)
		_:
			pts = _poly(8, r)
	return pts


# ---------------------------------------------------------------- facet drawing

## Light direction at time t: drifts a little so facets catch it in turn.
static func _light(t: float) -> Vector2:
	return LIGHT.rotated(0.55 * sin(t * 0.7) + 0.2 * sin(t * 1.9))


## Flash on one facet now and then: a sharp spike that comes round every few seconds.
static func _glint(idx: int, t: float) -> float:
	return pow(maxf(0.0, sin(t * 1.7 + idx * 2.399)), 18.0)


static func _facet(ci: CanvasItem, pts: PackedVector2Array, col: Color, b: float, a: float) -> void:
	var c := _shade(col, clampf(b, -1.0, 1.0))
	c.a = a
	ci.draw_colored_polygon(pts, c)


## Brilliant-style facets for any outline: upper girdle, kite and star facets around a table.
static func _brilliant(ci: CanvasItem, outer: PackedVector2Array, col: Color, r: float, a: float, t: float, fire: bool) -> void:
	var n := outer.size()
	var lt := _light(t)
	var centre := Vector2.ZERO
	for p in outer:
		centre += p
	centre /= n
	var table := PackedVector2Array()
	var mid := PackedVector2Array()
	for k in n:
		table.append(centre + (outer[k] - centre) * 0.5 + LIGHT * r * 0.02)
		mid.append(centre + ((outer[k] + outer[(k + 1) % n]) * 0.5 - centre) * 0.8)
	var idx := 0
	for k in n:
		var j := (k + 1) % n
		var tris := [
			[PackedVector2Array([outer[k], outer[j], mid[k]]), -0.15],
			[PackedVector2Array([outer[k], mid[k], table[k]]), 0.0],
			[PackedVector2Array([outer[j], table[j], mid[k]]), 0.05],
			[PackedVector2Array([mid[k], table[k], table[j]]), 0.25],
		]
		for tri in tris:
			var pts: PackedVector2Array = tri[0]
			var cen: Vector2 = (pts[0] + pts[1] + pts[2]) / 3.0 - centre
			var face := cen.normalized() if cen.length() > 0.001 else Vector2.ZERO
			var g := _glint(idx, t)
			var b: float = float(tri[1]) + 0.75 * face.dot(lt) + 0.9 * g
			_facet(ci, pts, col, b, a)
			if fire and g > 0.15:
				ci.draw_colored_polygon(pts, Color.from_hsv(fposmod(idx * 0.137 + t * 0.15, 1.0), 0.7, 1.0, 0.55 * g * a))
			idx += 1
	# table: bright, lit from the light side
	var tc := PackedColorArray()
	for p in table:
		var c := _shade(col, 0.3 + 0.4 * (p - centre).normalized().dot(lt))
		c.a = a
		tc.append(c)
	ci.draw_polygon(table, tc)
	# fine facet edges
	var edge := Color(1, 1, 1, 0.16 * a)
	var w := maxf(1.0, r * 0.018)
	for k in n:
		ci.draw_line(outer[k], mid[k], edge, w, true)
		ci.draw_line(mid[k], table[k], edge, w, true)
		ci.draw_line(mid[k], table[(k + 1) % n], edge, w, true)
	var tr := table.duplicate()
	tr.append(table[0])
	ci.draw_polyline(tr, Color(1, 1, 1, 0.3 * a), w, true)


## Step cut (emerald): rings of long facets stepping down to a flat table, like a hall of mirrors.
static func _step(ci: CanvasItem, outer: PackedVector2Array, col: Color, r: float, a: float, t: float) -> void:
	var n := outer.size()
	var lt := _light(t)
	var rings := [outer, _scaled(outer, 0.8), _scaled(outer, 0.62), _scaled(outer, 0.46)]
	var idx := 0
	for s in 3:
		var o: PackedVector2Array = rings[s]
		var i: PackedVector2Array = rings[s + 1]
		for k in n:
			var j := (k + 1) % n
			var face := ((o[k] + o[j]) * 0.5).normalized()
			var b := 0.8 * face.dot(lt) - 0.2 + s * 0.12 + 0.8 * _glint(idx, t)
			_facet(ci, PackedVector2Array([o[k], o[j], i[j], i[k]]), col, b, a)
			idx += 1
	var table: PackedVector2Array = rings[3]
	_facet(ci, table, col, 0.35, a)
	# reflections across the table
	var refl := 0.18 + 0.12 * sin(t * 1.3)
	for k in 2:
		var x := lerpf(-r * 0.25, r * 0.2, float(k)) + sin(t * 0.8) * r * 0.06
		var band := PackedVector2Array([Vector2(x, -r), Vector2(x + r * 0.08, -r), Vector2(x + r * 0.08, r), Vector2(x, r)])
		for piece in Geometry2D.intersect_polygons(table, band):
			ci.draw_colored_polygon(piece, Color(1, 1, 1, refl * a))
	for ring in rings:
		var rr: PackedVector2Array = ring.duplicate()
		rr.append(ring[0])
		ci.draw_polyline(rr, Color(1, 1, 1, 0.18 * a), maxf(1.0, r * 0.018), true)


## A whole gem: glow, shadow, facets, rim, light sweep and sparkles.
static func _gem(ci: CanvasItem, sym: int, r: float, a: float, highlight: float, t: float, shine: float) -> void:
	var outer := _outline(sym, r)
	var col := color(sym)
	ci.draw_colored_polygon(_scaled(outer, 1.2), Color(col, (0.08 + 0.22 * highlight) * a))
	ci.draw_colored_polygon(_scaled(outer, 1.0, Vector2(0, r * 0.09)), Color(0, 0, 0, 0.4 * a))
	if sym == 2:
		_step(ci, outer, col, r, a, t)
	else:
		_brilliant(ci, outer, col if sym != 5 else Color("9fc4e0"), r, a, t, sym == 5)
	var ring := outer.duplicate()
	ring.append(outer[0])
	ci.draw_polyline(ring, Color(col.lightened(0.6), 0.9 * a), maxf(1.5, r * 0.04), true)
	_shine(ci, outer, r, shine, a)
	# sparkles: one always twinkling, more when it's part of a win (and on the diamond)
	var lt := _light(t)
	_sparkle(ci, lt * r * 0.42, r * 0.2 * (0.6 + 0.4 * sin(t * 3.1)), a * 0.9)
	if highlight > 0.0 or sym == 5:
		var k := maxf(highlight, 0.7)
		_sparkle(ci, Vector2(r * 0.42, r * 0.28), r * 0.16 * maxf(0.0, sin(t * 4.3 + 1.0)), a * k)
		_sparkle(ci, Vector2(-r * 0.3, r * 0.45), r * 0.12 * maxf(0.0, sin(t * 3.7 + 2.5)), a * k)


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


## Draws `sym` centred at `center` with radius `r`. `highlight` 0..1 brightens it for wins;
## `blurred` stretches it vertically for spinning reels; `t` drives the glints and sparkles.
static func draw_symbol(ci: CanvasItem, sym: int, center: Vector2, r: float, highlight: float = 0.0, blurred: bool = false, t: float = 0.0, shine: float = -1.0) -> void:
	var a := 0.6 if blurred else 1.0
	ci.draw_set_transform(center, 0.0, Vector2(0.92, 1.4) if blurred else Vector2.ONE)
	if sym == VoltMath.WILD:
		_volt_core(ci, r, a, highlight, blurred, t, shine)
	else:
		_gem(ci, sym, r, a, highlight, t, shine)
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

