class_name MagmaArt
extends RefCounted
## Magma Vaults symbols, drawn in code: forge tools, gold ore, Ember the flame spirit, the
## erupting-volcano Lava Wild, and the Vaults (Stone, Iron, Gold, Crown) with their prizes.
## Index matches MagmaMath symbol ids. Light comes from the top left.

const ORANGE := Color("ff7a1a")
const LAVA := Color("ff4d12")
const LAVA_HOT := Color("ffd04a")
const LAVA_DEEP := Color("a81c08")
const BASALT := Color("2a2422")

const COLORS := [
	Color("c9d2dc"), # Pickaxe
	Color("ffc44d"), # Lantern
	Color("ffd45a"), # Gold Ore
	Color("e0a05a"), # Mine cart
	Color("ff9a2e"), # Ember
	Color("ff5a1f"), # Lava Wild
	Color("ffcf4a"), # Vault
]

const TIER_COLORS := [Color.TRANSPARENT, Color("b3aca2"), Color("8fb4d8"), Color("ffc93d"), Color("d68bff")]
## Vault metals: base, light, dark, shine.
const VAULT_PAL := [
	[],
	[Color("7d776f"), Color("c9c1b4"), Color("37342f"), Color("ece3d3")],
	[Color("4f6e8c"), Color("b4d2ee"), Color("1c2a38"), Color("e2f2ff")],
	[Color("d19a16"), Color("ffe680"), Color("6a4405"), Color("fff6c8")],
	[Color("7e40bb"), Color("e0b0ff"), Color("331350"), Color("ffe6ff")],
]


static func color(sym: int) -> Color:
	return COLORS[clampi(sym, 0, COLORS.size() - 1)]


static func tier_color(tier: int) -> Color:
	return TIER_COLORS[clampi(tier, 0, TIER_COLORS.size() - 1)]


static func _rrect(ci: CanvasItem, rect: Rect2, col: Color, radius: float, border: Color = Color.TRANSPARENT, bw: float = 0.0) -> void:
	ci.draw_style_box(UIKit.box(col, int(radius), border, int(bw)), rect)


static func _glow(ci: CanvasItem, p: Vector2, r: float, col: Color, a: float) -> void:
	for k in 4:
		ci.draw_circle(p, r * (1.0 + k * 0.22), Color(col, a * (0.22 - k * 0.045)))


## Bold display text with a two-layer outline, centred on `center`.
static func outlined(ci: CanvasItem, text: String, center: Vector2, size: int, fill: Color, outer: Color, inner: Color, ow: int) -> void:
	var font := UIKit.display_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := center + Vector2(-w / 2.0, (font.get_ascent(size) - font.get_descent(size)) / 2.0)
	ci.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ow, outer)
	ci.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(1, ow / 2), inner)
	ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, fill)


## A point `u` (0..1) of the way along a polyline.
static func along(pts: PackedVector2Array, u: float) -> Vector2:
	var total := 0.0
	for k in range(1, pts.size()):
		total += pts[k].distance_to(pts[k - 1])
	var d := total * clampf(u, 0.0, 1.0)
	for k in range(1, pts.size()):
		var seg := pts[k].distance_to(pts[k - 1])
		if d <= seg:
			return pts[k - 1].lerp(pts[k], d / maxf(seg, 0.001))
		d -= seg
	return pts[pts.size() - 1]


## Draws `sym` centred at `center`. `r` is the half-size; `tier`/`label` are for Vaults;
## `highlight` 0..1 brightens it; `blurred` stretches it for spinning reels; `t` animates.
static func draw_symbol(ci: CanvasItem, sym: int, center: Vector2, r: float, highlight: float = 0.0, blurred: bool = false, t: float = 0.0, tier: int = 1, label: String = "") -> void:
	var a := 0.6 if blurred else 1.0
	ci.draw_set_transform(center, 0.0, Vector2(0.92, 1.35) if blurred else Vector2.ONE)
	match sym:
		0:
			_pickaxe(ci, r, a, highlight, t)
		1:
			_lantern(ci, r, a, highlight, t)
		2:
			_ore(ci, r, a, highlight, t)
		3:
			_cart(ci, r, a, highlight, t)
		4:
			_ember(ci, r, a, highlight, t)
		5:
			_wild(ci, r, a, highlight, blurred, t)
		6:
			draw_vault(ci, r, tier, label if not blurred else "", a, highlight, t)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- symbols

static func _pickaxe(ci: CanvasItem, r: float, a: float, hl: float, t: float) -> void:
	_glow(ci, Vector2.ZERO, r * 0.8, Color("8fb4d8"), (0.25 + hl * 0.6) * a)
	# wooden handle
	var h0 := Vector2(-r * 0.55, r * 0.7)
	var h1 := Vector2(r * 0.35, -r * 0.42)
	ci.draw_line(h0 + Vector2(0, r * 0.05), h1 + Vector2(0, r * 0.05), Color(0, 0, 0, 0.4 * a), r * 0.2, true)
	ci.draw_line(h0, h1, Color("8a5a32", a), r * 0.17, true)
	ci.draw_line(h0 + Vector2(-r * 0.03, -r * 0.03), h1 + Vector2(-r * 0.03, -r * 0.03), Color("c08a5a", a), r * 0.06, true)
	# steel head: curved blade
	var head := PackedVector2Array()
	for k in 13:
		var u := float(k) / 12.0
		var x := lerpf(-r * 0.75, r * 0.85, u)
		head.append(Vector2(x, -r * 0.5 - r * 0.38 * sin(u * PI)) + Vector2(r * 0.18, 0))
	for k in 13:
		var u := 1.0 - float(k) / 12.0
		var x := lerpf(-r * 0.75, r * 0.85, u)
		head.append(Vector2(x, -r * 0.5 - r * 0.2 * sin(u * PI) + r * 0.14) + Vector2(r * 0.18, 0))
	var cols := PackedColorArray()
	for p in head:
		cols.append(Color(Color("5d6b7a").lerp(Color("e8eef5"), clampf(0.5 - p.y / r * 0.4 - p.x / r * 0.3, 0.0, 1.0)), a))
	ci.draw_polygon(head, cols)
	var rim := head.duplicate()
	rim.append(head[0])
	ci.draw_polyline(rim, Color(1, 1, 1, 0.5 * a), maxf(1.5, r * 0.03), true)
	# a glint sliding along the blade
	var gx := fposmod(t * 0.5, 1.6) - 0.3
	if gx >= 0.0 and gx <= 1.0:
		SymbolArt._sparkle(ci, Vector2(lerpf(-r * 0.55, r * 0.95, gx), -r * 0.5 - r * 0.3 * sin(gx * PI)), r * 0.18, a)


static func _lantern(ci: CanvasItem, r: float, a: float, hl: float, t: float) -> void:
	var flick := 0.85 + 0.15 * sin(t * 9.0) * sin(t * 5.3)
	_glow(ci, Vector2(0, r * 0.12), r * (0.9 + 0.1 * flick), Color("ffb33d"), (0.45 + hl * 0.5) * a)
	# handle
	ci.draw_arc(Vector2(0, -r * 0.62), r * 0.24, PI, TAU, 16, Color("3a3634", a), r * 0.07, true)
	# cap and base
	_rrect(ci, Rect2(-r * 0.42, -r * 0.62, r * 0.84, r * 0.18), Color("4a4542", a), r * 0.06, Color("8a817a", a), 2)
	_rrect(ci, Rect2(-r * 0.46, r * 0.6, r * 0.92, r * 0.18), Color("4a4542", a), r * 0.06, Color("8a817a", a), 2)
	# glass with the flame
	var glass := Rect2(-r * 0.34, -r * 0.44, r * 0.68, r * 1.04)
	_rrect(ci, glass, Color(Color("ffcf6a"), 0.3 * a * flick), r * 0.12, Color("ffe7a8", 0.7 * a), 2)
	var fl := PackedVector2Array()
	for k in 16:
		var ang := TAU * k / 16.0
		var rad := r * 0.17 * (1.0 + 0.35 * maxf(0.0, -sin(ang)))
		fl.append(Vector2(cos(ang) * rad * 0.8, sin(ang) * rad + r * 0.1 - r * 0.14 * pow(maxf(0.0, -sin(ang)), 4.0) * flick))
	ci.draw_colored_polygon(fl, Color("ff9a2e", a))
	ci.draw_colored_polygon(SymbolArt._scaled(fl, 0.55, Vector2(0, r * 0.05)), Color("fff2b0", a))
	# frame bars
	for x in [-r * 0.34, 0.0, r * 0.34]:
		ci.draw_line(Vector2(x, -r * 0.44), Vector2(x, r * 0.6), Color("3a3634", a), maxf(2.0, r * 0.05), true)


static func _cart(ci: CanvasItem, r: float, a: float, hl: float, t: float) -> void:
	_glow(ci, Vector2(0, -r * 0.2), r * 0.7, Color("ffc93d"), (0.3 + hl * 0.6) * a)
	# gold nuggets heaped in the cart
	var nug := [Vector2(-r * 0.36, -r * 0.18), Vector2(-r * 0.08, -r * 0.32), Vector2(r * 0.22, -r * 0.22), Vector2(r * 0.42, -r * 0.08), Vector2(-r * 0.5, -r * 0.02)]
	for k in nug.size():
		var p: Vector2 = nug[k]
		ci.draw_circle(p, r * 0.2, Color("c98a1c", a))
		ci.draw_circle(p + Vector2(-r * 0.05, -r * 0.05), r * 0.13, Color("ffd45a", a))
		ci.draw_circle(p + Vector2(-r * 0.08, -r * 0.08), r * 0.05, Color(1, 1, 1, 0.7 * a))
	# cart body (a trapezoid of riveted planks)
	var body := PackedVector2Array([Vector2(-r * 0.78, -r * 0.08), Vector2(r * 0.78, -r * 0.08), Vector2(r * 0.6, r * 0.5), Vector2(-r * 0.6, r * 0.5)])
	ci.draw_colored_polygon(SymbolArt._scaled(body, 1.0, Vector2(0, r * 0.06)), Color(0, 0, 0, 0.4 * a))
	ci.draw_polygon(body, PackedColorArray([Color("9a5a2c", a), Color("7a4520", a), Color("4f2c14", a), Color("6a3a1a", a)]))
	ci.draw_line(Vector2(-r * 0.72, r * 0.12), Vector2(r * 0.72, r * 0.12), Color("3a2412", a), maxf(1.5, r * 0.04), true)
	ci.draw_line(Vector2(-r * 0.66, r * 0.32), Vector2(r * 0.66, r * 0.32), Color("3a2412", a), maxf(1.5, r * 0.04), true)
	var rim := body.duplicate()
	rim.append(body[0])
	ci.draw_polyline(rim, Color("c9d2dc", a), maxf(2.0, r * 0.06), true)
	# wheels, turning slowly
	for x in [-r * 0.38, r * 0.38]:
		var c := Vector2(x, r * 0.6)
		ci.draw_circle(c, r * 0.19, Color("2a2a2e", a))
		ci.draw_arc(c, r * 0.19, 0, TAU, 20, Color("9aa4ae", a), maxf(1.5, r * 0.05), true)
		for k in 3:
			var ang := t * 1.5 + k * TAU / 3.0
			ci.draw_line(c, c + Vector2(cos(ang), sin(ang)) * r * 0.16, Color("9aa4ae", a), maxf(1.0, r * 0.03), true)


## Ember, the flame spirit: the top symbol. Flickers, blinks, and grins.
static func _ember(ci: CanvasItem, r: float, a: float, hl: float, t: float) -> void:
	_glow(ci, Vector2(0, r * 0.1), r * 0.95, ORANGE, (0.5 + hl * 0.5) * a)
	var layers := [[1.0, Color("e2361b")], [0.78, Color("ff7a1a")], [0.56, Color("ffc14a")], [0.34, Color("fff0b0")]]
	for L in layers:
		var k: float = L[0]
		var pts := PackedVector2Array()
		for j in 24:
			var ang := TAU * j / 24.0
			var up := maxf(0.0, -sin(ang))
			var wob := 1.0 + 0.08 * sin(t * 7.0 + j * 1.7) * up
			var rad := r * 0.62 * k * wob
			pts.append(Vector2(cos(ang) * rad * 0.9, sin(ang) * rad * 0.8 + r * 0.22) + Vector2(sin(t * 3.0) * r * 0.06 * up, -r * 0.62 * k * pow(up, 3.0)))
		ci.draw_colored_polygon(pts, Color(L[1], a))
	# face
	var blink := 0.15 if fmod(t, 3.7) < 0.12 else 1.0
	for side in [-1.0, 1.0]:
		var e := Vector2(side * r * 0.17, r * 0.12)
		if blink > 0.5:
			ci.draw_circle(e, r * 0.08, Color("3a1206", a))
			ci.draw_circle(e + Vector2(-r * 0.025, -r * 0.03), r * 0.028, Color(1, 1, 1, a))
		else:
			ci.draw_line(e - Vector2(r * 0.07, 0), e + Vector2(r * 0.07, 0), Color("3a1206", a), maxf(1.5, r * 0.04), true)
	ci.draw_arc(Vector2(0, r * 0.24), r * 0.13, 0.2, PI - 0.2, 12, Color("3a1206", a), maxf(1.5, r * 0.045), true)
	# drifting sparks
	for k in 3:
		var u := fposmod(t * 0.6 + k * 0.33, 1.0)
		SymbolArt._sparkle(ci, Vector2(sin(k * 2.1 + t) * r * 0.5, lerpf(-r * 0.3, -r * 1.0, u)), r * 0.11 * (1.0 - u), a * (1.0 - u))


## Gold ore: a faceted chunk of dark rock run through with glowing gold veins and nuggets.
static func _ore(ci: CanvasItem, r: float, a: float, hl: float, t: float) -> void:
	_glow(ci, Vector2.ZERO, r * 0.82, Color("ffc93d"), (0.28 + hl * 0.6) * a)
	var rock := PackedVector2Array()
	for p in [Vector2(-0.72, 0.08), Vector2(-0.52, -0.44), Vector2(-0.1, -0.68), Vector2(0.42, -0.54), Vector2(0.74, -0.08), Vector2(0.62, 0.44), Vector2(0.1, 0.64), Vector2(-0.48, 0.52)]:
		rock.append(p * r)
	ci.draw_colored_polygon(SymbolArt._scaled(rock, 1.0, Vector2(0, r * 0.08)), Color(0, 0, 0, 0.45 * a))
	var cols := PackedColorArray()
	for p in rock:
		cols.append(Color(Color("26212b").lerp(Color("6e6474"), clampf(0.5 + 0.6 * p.normalized().dot(SymbolArt.LIGHT), 0.0, 1.0)), a))
	ci.draw_polygon(rock, cols)
	# facets: each face from a ridge point, lit or shaded by which way it faces
	var ridge := Vector2(-0.08, -0.12) * r
	for k in rock.size():
		var p0 := rock[k]
		var p1 := rock[(k + 1) % rock.size()]
		var n := ((p0 + p1) / 2.0).normalized()
		var lit := n.dot(SymbolArt.LIGHT)
		var tint := Color(1, 1, 1, 0.1 * lit * a) if lit > 0.0 else Color(0, 0, 0, -0.22 * lit * a)
		ci.draw_colored_polygon(PackedVector2Array([ridge, p0, p1]), tint)
		ci.draw_line(ridge, p0, Color(1, 1, 1, 0.07 * a), maxf(1.0, r * 0.02), true)
	var rim := rock.duplicate()
	rim.append(rock[0])
	ci.draw_polyline(rim, Color(1, 1, 1, 0.22 * a), maxf(1.5, r * 0.03), true)
	# gold veins, pulsing gently
	var pulse := 0.8 + 0.2 * sin(t * 2.4) + hl * 0.3
	var veins := [
		[Vector2(-0.58, 0.06), Vector2(-0.28, -0.1), Vector2(0.02, 0.08), Vector2(0.32, -0.06), Vector2(0.62, 0.1)],
		[Vector2(-0.24, -0.5), Vector2(-0.08, -0.24), Vector2(0.22, -0.34)],
		[Vector2(0.02, 0.08), Vector2(-0.06, 0.34), Vector2(0.16, 0.52)],
	]
	for v in veins:
		var pl := PackedVector2Array()
		for p in v:
			pl.append(p * r)
		ci.draw_polyline(pl, Color(Color("8a5a08"), a), maxf(3.0, r * 0.1), true)
		ci.draw_polyline(pl, Color(Color("ffd45a").lightened(0.2 * pulse), a), maxf(1.5, r * 0.045), true)
	# nuggets: chunky gold crystals
	for n in [[Vector2(-0.32, 0.28), 0.2], [Vector2(0.3, 0.24), 0.16], [Vector2(0.08, -0.36), 0.14], [Vector2(-0.46, -0.16), 0.1]]:
		var c: Vector2 = n[0] * r
		var s: float = n[1] * r
		var hexa := SymbolArt._poly(6, s, 0.3, c, Vector2(1.0, 0.85))
		var hc := PackedColorArray()
		for p in hexa:
			hc.append(Color(Color("a8700c").lerp(Color("fff0a0"), clampf(0.5 + 0.7 * (p - c).normalized().dot(SymbolArt.LIGHT), 0.0, 1.0)), a))
		ci.draw_polygon(hexa, hc)
		ci.draw_circle(c + Vector2(-s * 0.25, -s * 0.3), s * 0.22, Color(1, 1, 1, 0.75 * a))
	for k in 3:
		var u := fposmod(t * 0.45 + k * 0.37, 1.0)
		SymbolArt._sparkle(ci, (Vector2(-0.32, 0.28) if k == 0 else Vector2(0.3, 0.24) if k == 1 else Vector2(0.08, -0.36)) * r + Vector2(-r * 0.06, -r * 0.08), r * 0.2 * sin(u * PI), a)


## The Lava Wild: an erupting volcano on a basalt medallion, lava running down its sides,
## under a molten WILD wordmark.
static func _wild(ci: CanvasItem, r: float, a: float, hl: float, blurred: bool, t: float) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 3.2)
	_glow(ci, Vector2(0, -r * 0.1), r * 0.98, LAVA, (0.55 + 0.25 * pulse + hl * 0.45) * a)
	# medallion
	var disc := SymbolArt._poly(48, r * 0.86)
	var dc := PackedColorArray()
	for p in disc:
		dc.append(Color(Color("3d1208").lerp(Color("0f0605"), clampf(0.45 + p.y / r * 0.6, 0.0, 1.0)), a))
	ci.draw_polygon(disc, dc)
	# sky lit by the eruption
	ci.draw_circle(Vector2(0, -r * 0.3), r * 0.5, Color(LAVA, (0.18 + 0.12 * pulse) * a))
	ci.draw_circle(Vector2(0, -r * 0.24), r * 0.28, Color(LAVA_HOT, (0.12 + 0.1 * pulse) * a))
	var crater := Vector2(0, -r * 0.2)
	# eruption plume: three flame layers bursting from the crater
	for L in [[1.0, Color("d42a10")], [0.72, Color("ff8a1a")], [0.46, Color("ffe07a")], [0.24, Color("fff8d8")]]:
		var k: float = L[0]
		var pts := PackedVector2Array()
		for j in 22:
			var ang := TAU * j / 22.0
			var up := maxf(0.0, -sin(ang))
			var wob := 1.0 + 0.16 * sin(t * 10.0 + j * 2.3) * up
			var rad := r * 0.24 * k * wob
			pts.append(crater + Vector2(cos(ang) * rad * 1.1, sin(ang) * rad * 0.55 - r * 0.62 * k * pow(up, 2.2)))
		ci.draw_colored_polygon(pts, Color(L[1], a))
	# flying lava bombs
	for k in 6:
		var u := fposmod(t * 0.9 + k * 0.17, 1.0)
		var dir := (k - 2.5) * 0.17
		var p := crater + Vector2(dir * r * 1.5 * u, -r * 0.95 * (u * 2.0 - u * u * 1.6))
		ci.draw_circle(p, r * 0.05 * (1.1 - u * 0.6), Color(LAVA_HOT.lerp(LAVA, u), a * (1.0 - u * 0.7)))
	# the cone, lit from the left
	var cone := PackedVector2Array([Vector2(-0.74, 0.44), Vector2(-0.4, 0.06), Vector2(-0.2, -0.2), Vector2(-0.08, -0.15), Vector2(0.08, -0.17), Vector2(0.2, -0.21), Vector2(0.42, 0.08), Vector2(0.74, 0.44), Vector2(0, 0.5)])
	for k in cone.size():
		cone[k] *= r
	var cc := PackedColorArray()
	for p in cone:
		cc.append(Color(Color("5c3224").lerp(Color("1c0d09"), clampf(0.5 + p.x / r * 0.8, 0.0, 1.0)), a))
	ci.draw_polygon(cone, cc)
	# ridges
	ci.draw_polyline(PackedVector2Array([Vector2(-0.2, -0.2) * r, Vector2(-0.3, 0.06) * r, Vector2(-0.52, 0.42) * r]), Color(1, 0.8, 0.6, 0.12 * a), maxf(1.5, r * 0.03), true)
	# glowing crater lip
	var lip := PackedVector2Array([Vector2(-0.2, -0.2) * r, Vector2(-0.08, -0.15) * r, Vector2(0.08, -0.17) * r, Vector2(0.2, -0.21) * r])
	ci.draw_polyline(lip, Color(LAVA, 0.7 * a), maxf(4.0, r * 0.12), true)
	ci.draw_polyline(lip, Color(LAVA_HOT, a), maxf(2.0, r * 0.05), true)
	# lava rivers with molten blobs flowing down them
	var rivers := [
		[Vector2(-0.12, -0.16), Vector2(-0.2, -0.02), Vector2(-0.16, 0.1), Vector2(-0.32, 0.26), Vector2(-0.38, 0.44)],
		[Vector2(0.04, -0.16), Vector2(0.12, 0.0), Vector2(0.06, 0.16), Vector2(0.18, 0.3), Vector2(0.14, 0.46)],
		[Vector2(0.16, -0.19), Vector2(0.32, -0.02), Vector2(0.44, 0.16), Vector2(0.58, 0.4)],
	]
	for k in rivers.size():
		var pl := PackedVector2Array()
		for p in rivers[k]:
			pl.append(p * r)
		ci.draw_polyline(pl, Color(LAVA_DEEP, 0.9 * a), maxf(4.0, r * 0.12), true)
		ci.draw_polyline(pl, Color(LAVA, a), maxf(2.5, r * 0.07), true)
		ci.draw_polyline(pl, Color(LAVA_HOT, 0.85 * a), maxf(1.0, r * 0.025), true)
		for j in 2:
			var u := fposmod(t * 0.55 + k * 0.29 + j * 0.5, 1.0)
			ci.draw_circle(along(pl, u), maxf(1.5, r * 0.045), Color(Color("fff4c0"), a * sin(u * PI)))
	# medallion rims
	ci.draw_arc(Vector2.ZERO, r * 0.86, 0, TAU, 56, Color(Color("ff9a3a"), a), maxf(2.0, r * 0.06), true)
	ci.draw_arc(Vector2.ZERO, r * 0.93, 0, TAU, 56, Color(LAVA_HOT, (0.35 + 0.35 * pulse) * a), maxf(1.5, r * 0.03), true)
	SymbolArt._sparkle(ci, Vector2(-r * 0.55, -r * 0.5), r * 0.16 * (0.6 + 0.4 * sin(t * 3.7)), 0.8 * a)
	if not blurred:
		outlined(ci, "WILD", Vector2(0, r * 0.66), int(r * 0.5), Color("fff3b0").lerp(Color.WHITE, 0.3 * pulse), Color(Color("3a0802"), a), Color(Color("ff6a12"), a), maxi(4, int(r * 0.16)))


# ---------------------------------------------------------------- vaults

## A bank-vault door: a bevelled frame, hinges, locking bolts, a ring of rivets, a spoked handle
## behind a combination dial, a finish for its tier, and its prize on a plate below.
static func draw_vault(ci: CanvasItem, r: float, tier: int, label: String, a: float = 1.0, hl: float = 0.0, t: float = 0.0) -> void:
	tier = clampi(tier, 1, 4)
	var pal: Array = VAULT_PAL[tier]
	var base: Color = pal[0]
	var light: Color = pal[1]
	var dark: Color = pal[2]
	var shine: Color = pal[3]
	var col := tier_color(tier)
	if tier >= 3:
		_glow(ci, Vector2.ZERO, r * 0.9, col, (0.4 + 0.2 * sin(t * 2.5) + hl * 0.4) * a)
	elif hl > 0.0:
		_glow(ci, Vector2.ZERO, r * 0.9, col, hl * 0.6 * a)
	var outer := Rect2(-r * 0.82, -r * 0.84, r * 1.64, r * 1.56)
	ci.draw_style_box(UIKit.box(Color(0, 0, 0, 0.5 * a), int(r * 0.2)), Rect2(outer.position + Vector2(0, r * 0.1), outer.size))
	# frame with a bevel
	ci.draw_style_box(UIKit.box(Color(dark, a), int(r * 0.2), Color(light.darkened(0.15), a), int(maxf(2.0, r * 0.045))), outer)
	ci.draw_line(outer.position + Vector2(r * 0.2, r * 0.05), Vector2(outer.end.x - r * 0.2, outer.position.y + r * 0.05), Color(shine, 0.55 * a), maxf(1.5, r * 0.03), true)
	# door
	var door := outer.grow(-r * 0.1)
	ci.draw_style_box(UIKit.box(Color(base, a), int(r * 0.13), Color(dark.darkened(0.3), a), int(maxf(1.0, r * 0.03))), door)
	var inner := door.grow(-r * 0.08)
	ci.draw_polygon(PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]), PackedColorArray([Color(1, 1, 1, 0.26 * a), Color(1, 1, 1, 0.1 * a), Color(0, 0, 0, 0.3 * a), Color(0, 0, 0, 0.12 * a)]))
	# tier finish
	match tier:
		1: # stone: cracked
			for cr in [[Vector2(-0.5, -0.52), Vector2(-0.34, -0.38), Vector2(-0.4, -0.2)], [Vector2(0.52, 0.1), Vector2(0.38, 0.22), Vector2(0.44, 0.36)]]:
				ci.draw_polyline(PackedVector2Array([cr[0] * r, cr[1] * r, cr[2] * r]), Color(0, 0, 0, 0.45 * a), maxf(1.0, r * 0.025), true)
		2: # iron: riveted straps
			for y in [-0.5, 0.26]:
				ci.draw_rect(Rect2(inner.position.x, y * r, inner.size.x, r * 0.1), Color(dark, 0.55 * a))
				for x in [-0.5, -0.2, 0.2, 0.5]:
					ci.draw_circle(Vector2(x * r, (y + 0.05) * r), r * 0.03, Color(light, a))
		3: # gold: a shine sweeping across
			var s := fposmod(t * 0.45, 2.4) - 0.7
			var x0 := clampf(s, -0.62, 0.62) * r
			var x1 := clampf(s + 0.22, -0.62, 0.62) * r
			var x2 := clampf(s + 0.06, -0.62, 0.62) * r
			var x3 := clampf(s - 0.16, -0.62, 0.62) * r
			if x1 > x0 or x2 > x3:
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, inner.position.y), Vector2(x1, inner.position.y), Vector2(x2, inner.end.y), Vector2(x3, inner.end.y)]), Color(1, 1, 1, 0.28 * a))
		4: # crown: jewel studs
			for p in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.3), Vector2(0.5, 0.3)]:
				ci.draw_circle(p * r, r * 0.06, Color(Color("ff4d8a"), a))
				ci.draw_circle(p * r + Vector2(-r * 0.02, -r * 0.02), r * 0.022, Color(1, 1, 1, 0.8 * a))
	# hinges (left) and locking bolts (right)
	for y in [-0.5, 0.14]:
		var h := Rect2(outer.position.x - r * 0.02, y * r, r * 0.17, r * 0.22)
		_rrect(ci, h, Color(dark.darkened(0.2), a), r * 0.04, Color(light, 0.7 * a), 1.0)
		ci.draw_circle(h.get_center(), r * 0.035, Color(shine, a))
	for y in [-0.42, -0.12, 0.18]:
		_rrect(ci, Rect2(outer.end.x - r * 0.12, y * r, r * 0.14, r * 0.09), Color(light.darkened(0.1), a), r * 0.03, Color(dark, a), 1.0)
	# rivet ring
	for k in 12:
		var u := float(k) / 12.0
		var p := Vector2(cos(u * TAU), sin(u * TAU)) * Vector2(r * 0.58, r * 0.54) + Vector2(0, -r * 0.1)
		ci.draw_circle(p, r * 0.04, Color(dark.darkened(0.2), a))
		ci.draw_circle(p + Vector2(-r * 0.012, -r * 0.012), r * 0.022, Color(shine, 0.9 * a))
	# spoked handle behind the dial, turning slowly
	var dc := Vector2(0, -r * 0.1)
	for k in 3:
		var ang := t * 0.45 + k * TAU / 3.0
		var tip := dc + Vector2(cos(ang), sin(ang)) * r * 0.44
		ci.draw_line(dc, tip, Color(dark.darkened(0.2), a), maxf(3.0, r * 0.09), true)
		ci.draw_line(dc, tip, Color(light, a), maxf(1.5, r * 0.035), true)
		ci.draw_circle(tip, r * 0.075, Color(light, a))
		ci.draw_circle(tip + Vector2(-r * 0.02, -r * 0.02), r * 0.03, Color(shine, a))
	# combination dial with ticks
	ci.draw_circle(dc, r * 0.3, Color(dark, a))
	ci.draw_arc(dc, r * 0.3, 0, TAU, 40, Color(light, a), maxf(2.0, r * 0.04), true)
	for k in 24:
		var ang := -t * 0.3 + k * TAU / 24.0
		var d := Vector2(cos(ang), sin(ang))
		ci.draw_line(dc + d * r * (0.2 if k % 3 == 0 else 0.23), dc + d * r * 0.27, Color(shine, 0.8 * a), maxf(1.0, r * 0.018), true)
	for k in 4:
		var rr := r * (0.17 - k * 0.035)
		ci.draw_circle(dc + Vector2(-k, -k) * r * 0.008, rr, Color(base.lerp(shine, k * 0.25), a))
	ci.draw_circle(dc + Vector2(0, -r * 0.13), r * 0.025, Color(Color("ff4d2a") if tier < 4 else Color("ffe14a"), a))
	if tier == 4:
		_crown(ci, Vector2(0, -r * 0.9), r * 0.42, a, t)
	# prize plate
	if label != "":
		var pl := Rect2(-r * 0.9, r * 0.42, r * 1.8, r * 0.52)
		ci.draw_style_box(UIKit.box(Color(0.05, 0.03, 0.02, 0.94 * a), 999, Color(col, a), int(maxf(2.0, r * 0.04))), pl)
		ci.draw_line(pl.position + Vector2(r * 0.2, r * 0.06), Vector2(pl.end.x - r * 0.2, pl.position.y + r * 0.06), Color(1, 1, 1, 0.15 * a), maxf(1.0, r * 0.025), true)
		UIKit.draw_text_centered(ci, label, pl.get_center(), int(r * (0.36 if label.length() <= 4 else 0.3)), Color(Color("fff2c8") if tier < 3 else LAVA_HOT, a))
	SymbolArt._sparkle(ci, Vector2(-r * 0.5, -r * 0.56), r * 0.16 * maxf(0.0, sin(t * 2.3 + tier)), a * (0.7 if tier >= 2 else 0.35))


static func _crown(ci: CanvasItem, p: Vector2, s: float, a: float, t: float) -> void:
	var pts := PackedVector2Array([p + Vector2(-s, s * 0.35), p + Vector2(-s, -s * 0.3), p + Vector2(-s * 0.5, s * 0.05), p + Vector2(0, -s * 0.55), p + Vector2(s * 0.5, s * 0.05), p + Vector2(s, -s * 0.3), p + Vector2(s, s * 0.35)])
	ci.draw_colored_polygon(pts, Color("ffcf3a", a))
	var rim := pts.duplicate()
	rim.append(pts[0])
	ci.draw_polyline(rim, Color("fff2b0", a), maxf(1.5, s * 0.08), true)
	for q in [p + Vector2(-s, -s * 0.3), p + Vector2(0, -s * 0.55), p + Vector2(s, -s * 0.3)]:
		ci.draw_circle(q, s * 0.12, Color("ff3d6a", a))
	SymbolArt._sparkle(ci, p + Vector2(0, -s * 0.55), s * 0.35 * maxf(0.0, sin(t * 3.0)), a)


## The coin text on a Vault: its prize at the current bet, kept short.
static func prize_text(x: int, bet: int) -> String:
	return UIKit.fmt_short(x * bet)
