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

## A steady pseudo-random number 0..1 for detail k (texture speckles stay put frame to frame).
static func _h(k: float) -> float:
	return fposmod(sin(k * 12.9898 + 78.233) * 43758.5453, 1.0)


## A rounded bar shaded like a cylinder, lit from the top left.
static func _tube(ci: CanvasItem, p0: Vector2, p1: Vector2, w: float, dark: Color, mid: Color, light: Color, a: float) -> void:
	var d := (p1 - p0).normalized()
	var n := Vector2(-d.y, d.x)
	if n.dot(SymbolArt.LIGHT) < 0.0:
		n = -n
	ci.draw_line(p0, p1, Color(dark, a), w, true)
	ci.draw_circle(p0, w * 0.5, Color(dark, a))
	ci.draw_line(p0 + n * w * 0.08, p1 + n * w * 0.08, Color(mid, a), w * 0.7, true)
	ci.draw_line(p0 + n * w * 0.2, p1 + n * w * 0.2, Color(light, a), w * 0.28, true)
	ci.draw_line(p0 + n * w * 0.3, p1 + n * w * 0.3, Color(1, 1, 1, 0.35 * a), w * 0.08, true)


## A forged steel pickaxe on a hickory handle with a leather grip.
static func _pickaxe(ci: CanvasItem, r: float, a: float, hl: float, t: float) -> void:
	_glow(ci, Vector2(0, -r * 0.2), r * 0.75, Color("9fc4e8"), (0.18 + hl * 0.55) * a)
	var h0 := Vector2(-r * 0.58, r * 0.78)
	var h1 := Vector2(r * 0.22, -r * 0.4)
	var d := (h1 - h0).normalized()
	var side := Vector2(-d.y, d.x)
	# shadow, then the wooden handle with its grain
	ci.draw_line(h0 + Vector2(r * 0.05, r * 0.07), h1 + Vector2(r * 0.05, r * 0.07), Color(0, 0, 0, 0.35 * a), r * 0.2, true)
	_tube(ci, h0, h1 + d * r * 0.1, r * 0.17, Color("4a2a12"), Color("9a6233"), Color("d6a26a"), a)
	for k in 4:
		var off := (k - 1.5) * r * 0.035
		var g := PackedVector2Array()
		for j in 9:
			var u := float(j) / 8.0
			g.append(h0.lerp(h1, 0.3 + u * 0.66) + side * (off + sin(u * 9.0 + k * 2.0) * r * 0.008))
		ci.draw_polyline(g, Color("5a3416", 0.5 * a), maxf(1.0, r * 0.012), true)
	# leather grip wound round the bottom
	for k in 6:
		var u0 := 0.04 + k * 0.045
		var c0 := h0.lerp(h1, u0)
		var c1 := h0.lerp(h1, u0 + 0.05)
		var band := PackedVector2Array([c0 + side * r * 0.1, c1 + side * r * 0.1 + d * r * 0.02, c1 - side * r * 0.1, c0 - side * r * 0.1 - d * r * 0.02])
		ci.draw_colored_polygon(band, Color("3b2414" if k % 2 == 0 else "5c3820", a))
		ci.draw_line(c0 + side * r * 0.09, c0 - side * r * 0.04, Color("8a5a36", 0.7 * a), maxf(1.0, r * 0.015), true)
	# the steel head, built along its own curved axis across the handle
	var ey := (h0 - h1).normalized()
	var ex := Vector2(ey.y, -ey.x)
	var L := r * 0.88
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	var mid := PackedVector2Array()
	for k in 21:
		var u := float(k) / 20.0 * 2.0 - 1.0 # -1 chisel end .. +1 point end
		var x := u * L
		var y := r * 0.3 * u * u
		var th := r * 0.24 * (1.0 - absf(u) * 0.55) if u < 0.0 else r * 0.24 * pow(1.0 - u, 1.15) + r * 0.012
		var c := h1 + ex * x + ey * y
		top.append(c - ey * th * 0.5)
		bot.append(c + ey * th * 0.5)
		mid.append(c - ey * th * 0.18)
	var poly := top.duplicate()
	var cols := PackedColorArray()
	for p in top:
		cols.append(Color("e6edf4", a))
	for k in range(bot.size() - 1, -1, -1):
		poly.append(bot[k])
		cols.append(Color("323a43", a))
	var shadow := SymbolArt._scaled(poly, 1.0, Vector2(r * 0.05, r * 0.07))
	ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.35 * a))
	ci.draw_polygon(poly, cols)
	# polished band, sharpened bevels and a dark outline
	ci.draw_polyline(mid, Color(1, 1, 1, 0.5 * a), r * 0.05, true)
	ci.draw_polyline(top, Color(1, 1, 1, 0.75 * a), maxf(1.2, r * 0.018), true)
	ci.draw_polyline(bot, Color("1a1f25", 0.8 * a), maxf(1.2, r * 0.02), true)
	var rim := poly.duplicate()
	rim.append(poly[0])
	ci.draw_polyline(rim, Color("15191e", 0.7 * a), maxf(1.0, r * 0.02), true)
	# the chisel end's flat face
	ci.draw_line(top[0], bot[0], Color("aab4bf", a), maxf(1.5, r * 0.03), true)
	# socket collar where the handle passes through, with a wedge
	var sc := h1
	var sock := PackedVector2Array([sc - ex * r * 0.13 - ey * r * 0.17, sc + ex * r * 0.13 - ey * r * 0.17, sc + ex * r * 0.13 + ey * r * 0.17, sc - ex * r * 0.13 + ey * r * 0.17])
	ci.draw_polygon(sock, PackedColorArray([Color("c3ccd6", a), Color("8b96a2", a), Color("2e353d", a), Color("4a535d", a)]))
	ci.draw_polyline(PackedVector2Array([sock[0], sock[1], sock[2], sock[3], sock[0]]), Color("15191e", 0.8 * a), maxf(1.0, r * 0.02), true)
	ci.draw_line(sc - ey * r * 0.17 - ex * r * 0.03, sc - ey * r * 0.17 + ex * r * 0.03, Color("7a4a24", a), r * 0.05, true)
	ci.draw_circle(sc + ey * r * 0.06, r * 0.035, Color("dfe6ee", a))
	# a glint running along the blade
	var gx := fposmod(t * 0.45, 1.7) - 0.35
	if gx >= 0.0 and gx <= 1.0:
		SymbolArt._sparkle(ci, MagmaArt.along(top, gx), r * 0.2, a)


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


## A gold nugget: a lumpy metallic shape with a bright highlight.
static func _nugget(ci: CanvasItem, c: Vector2, s: float, sd: float, a: float) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for k in 9:
		var ang := TAU * k / 9.0 + sd
		var rad := s * (0.78 + 0.32 * _h(sd * 7.0 + k))
		var p := c + Vector2(cos(ang), sin(ang) * 0.82) * rad
		pts.append(p)
		var lit := clampf(0.5 + 0.75 * (p - c).normalized().dot(SymbolArt.LIGHT), 0.0, 1.0)
		cols.append(Color(Color("7a4b06").lerp(Color("ffd84a"), lit), a))
	ci.draw_colored_polygon(SymbolArt._scaled(pts, 1.0, Vector2(s * 0.1, s * 0.16)), Color(0, 0, 0, 0.4 * a))
	ci.draw_polygon(pts, cols)
	ci.draw_colored_polygon(SymbolArt._scaled(pts, 0.5, c * 0.5 + Vector2(-s * 0.18, -s * 0.2)), Color(Color("ffe98a"), 0.55 * a))
	ci.draw_circle(c + Vector2(-s * 0.32, -s * 0.34), s * 0.16, Color(1, 1, 1, 0.85 * a))
	var rim := pts.duplicate()
	rim.append(pts[0])
	ci.draw_polyline(rim, Color("5a3504", 0.7 * a), maxf(1.0, s * 0.08), true)


## A steel mine cart heaped with gold, standing on rails.
static func _cart(ci: CanvasItem, r: float, a: float, hl: float, t: float) -> void:
	_glow(ci, Vector2(0, -r * 0.25), r * 0.7, Color("ffc93d"), (0.25 + hl * 0.6) * a)
	# rails and sleepers
	for k in 4:
		var x := -r * 0.75 + k * r * 0.5
		ci.draw_line(Vector2(x - r * 0.16, r * 0.86), Vector2(x + r * 0.16, r * 0.86), Color("4a2d18", a), r * 0.08, true)
	ci.draw_line(Vector2(-r * 0.95, r * 0.8), Vector2(r * 0.95, r * 0.8), Color("5d666f", a), r * 0.05, true)
	ci.draw_line(Vector2(-r * 0.95, r * 0.785), Vector2(r * 0.95, r * 0.785), Color("c4ccd4", 0.8 * a), maxf(1.0, r * 0.015), true)
	# the heap of gold over the top
	var heap := [[-0.42, -0.2, 0.2], [0.4, -0.18, 0.19], [-0.12, -0.36, 0.22], [0.16, -0.38, 0.2], [0.0, -0.18, 0.2], [-0.56, -0.06, 0.14], [0.6, -0.04, 0.13], [-0.28, -0.04, 0.16], [0.28, -0.04, 0.16], [0.02, -0.52, 0.15]]
	for k in heap.size():
		var n: Array = heap[k]
		_nugget(ci, Vector2(n[0], n[1]) * r, float(n[2]) * r, k * 1.7, a)
	for k in 2:
		var u := fposmod(t * 0.5 + k * 0.5, 1.0)
		SymbolArt._sparkle(ci, Vector2(-0.18 + k * 0.42, -0.42 + k * 0.1) * r, r * 0.22 * sin(u * PI), a)
	# the tub: a riveted steel body, wider at the top, shaded like curved metal
	var body := PackedVector2Array([Vector2(-r * 0.8, -r * 0.02), Vector2(r * 0.8, -r * 0.02), Vector2(r * 0.64, r * 0.56), Vector2(-r * 0.64, r * 0.56)])
	ci.draw_colored_polygon(SymbolArt._scaled(body, 1.0, Vector2(r * 0.04, r * 0.06)), Color(0, 0, 0, 0.45 * a))
	ci.draw_polygon(body, PackedColorArray([Color("8a939c", a), Color("5d666f", a), Color("2b3036", a), Color("3c434a", a)]))
	# a curved sheen down the middle panel and rust stains
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.5, r * 0.02), Vector2(-r * 0.3, r * 0.02), Vector2(-r * 0.22, r * 0.52), Vector2(-r * 0.4, r * 0.52)]), Color(1, 1, 1, 0.12 * a))
	for k in 5:
		var p := Vector2(lerpf(-0.5, 0.5, _h(k * 3.1)), lerpf(0.12, 0.48, _h(k * 5.7))) * r
		ci.draw_circle(p, r * (0.03 + 0.04 * _h(k * 9.3)), Color("6b3a1c", 0.45 * a))
	# iron straps with rivets
	for x in [-0.36, 0.36]:
		var top := Vector2(x * r * 1.08, -r * 0.02)
		var bot := Vector2(x * r * 0.86, r * 0.56)
		ci.draw_line(top, bot, Color("23282d", a), r * 0.1, true)
		ci.draw_line(top + Vector2(-r * 0.02, 0), bot + Vector2(-r * 0.02, 0), Color("6e7780", a), r * 0.03, true)
		for k in 3:
			var p := top.lerp(bot, 0.2 + k * 0.3)
			ci.draw_circle(p, r * 0.035, Color("1a1d21", a))
			ci.draw_circle(p + Vector2(-r * 0.01, -r * 0.01), r * 0.018, Color("c4ccd4", a))
	# rolled top lip
	ci.draw_line(Vector2(-r * 0.84, -r * 0.02), Vector2(r * 0.84, -r * 0.02), Color("23282d", a), r * 0.11, true)
	ci.draw_line(Vector2(-r * 0.84, -r * 0.045), Vector2(r * 0.84, -r * 0.045), Color("b8c1ca", a), r * 0.035, true)
	ci.draw_line(Vector2(-r * 0.64, r * 0.56), Vector2(r * 0.64, r * 0.56), Color("1a1d21", a), r * 0.06, true)
	# spoked steel wheels sitting on the rail
	for x in [-0.4, 0.4]:
		var c := Vector2(x * r, r * 0.64)
		var wr := r * 0.17
		ci.draw_circle(c, wr, Color("1d2125", a))
		ci.draw_arc(c, wr * 0.86, 0, TAU, 24, Color("7c858e", a), wr * 0.2, true)
		ci.draw_arc(c, wr * 0.86, PI * 1.05, PI * 1.6, 10, Color("d0d7de", a), wr * 0.1, true)
		for k in 4:
			var ang := t * 1.2 + k * TAU / 4.0
			ci.draw_line(c, c + Vector2(cos(ang), sin(ang)) * wr * 0.75, Color("5d666f", a), maxf(1.0, wr * 0.14), true)
		ci.draw_circle(c, wr * 0.24, Color("aab3bc", a))


## One tongue of flame: hot at its root, fading red at the tip, swaying.
static func _tongue(ci: CanvasItem, base: Vector2, w: float, h: float, sway: float, hot: Color, tip: Color, a: float) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var lc := PackedColorArray()
	var n := 14
	for k in n + 1:
		var s := float(k) / n
		var hw := w * 0.5 * pow(1.0 - s, 0.85) * (0.55 + 0.45 * sin(minf(s * 3.0 + 0.5, PI * 0.5)))
		var cx := base.x + sway * s * s
		var y := base.y - h * s
		left.append(Vector2(cx - hw, y))
		right.append(Vector2(cx + hw, y))
		lc.append(Color(hot.lerp(tip, pow(s, 0.8)), a * (1.0 - pow(s, 2.5))))
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	# a rounded root, from the right side round underneath to the left
	var hw0 := right[0].x - base.x
	for k in 7:
		var ang := PI * k / 6.0
		pts.append(base + Vector2(cos(ang) * hw0, sin(ang) * hw0 * 0.45))
		cols.append(Color(hot, a))
	for k in range(1, left.size()):
		pts.append(left[k])
		cols.append(lc[k])
	for k in range(right.size() - 1, 0, -1):
		pts.append(right[k])
		cols.append(lc[k])
	ci.draw_polygon(pts, cols)


## Ember: a fire burning on glowing coals. Tongues of flame flicker and lean, sparks fly up.
static func _ember(ci: CanvasItem, r: float, a: float, hl: float, t: float) -> void:
	_glow(ci, Vector2(0, -r * 0.05), r * 1.0, ORANGE, (0.75 + hl * 0.4) * a)
	_glow(ci, Vector2(0, r * 0.1), r * 0.55, Color("ffd06a"), 0.5 * a)
	var base := Vector2(0, r * 0.56)
	# glow on the ground under the fire

	ci.draw_circle(base + Vector2(0, r * 0.12), r * 0.55, Color(Color("ff7a1a"), 0.16 * a))
	# outer red tongues, then orange, then the yellow-white heart
	var layers := [
		[Color("ff5a12"), Color("8a0f04"), 1.0, [-0.34, 0.0, 0.3, -0.16, 0.16]],
		[Color("ffb020"), Color("e2361b"), 0.78, [-0.2, 0.06, 0.24]],
		[Color("fff3c0"), Color("ffb020"), 0.52, [-0.06, 0.1]],
	]
	for L in layers:
		var xs: Array = L[3]
		for k in xs.size():
			var x: float = xs[k]
			var ph := k * 1.9 + x * 7.0
			var flick := 0.82 + 0.18 * sin(t * 8.0 + ph) * sin(t * 5.1 + ph * 0.7)
			var hgt := r * float(L[2]) * (1.62 - absf(x) * 1.1) * flick
			var w := r * float(L[2]) * 0.74
			_tongue(ci, base + Vector2(x * r, 0), w, hgt, r * 0.22 * sin(t * 2.6 + ph) - x * r * 0.4, L[0], L[1], a)
	# a blue root where it's hottest
	ci.draw_colored_polygon(SymbolArt._poly(14, r * 0.14, 0.0, base + Vector2(0, -r * 0.02), Vector2(1.8, 0.6)), Color(Color("8fd4ff"), 0.45 * a))
	# glowing coals
	var coals := [[-0.4, 0.64, 0.17], [-0.1, 0.7, 0.19], [0.22, 0.66, 0.18], [0.48, 0.72, 0.14], [-0.62, 0.74, 0.12], [0.06, 0.78, 0.13]]
	for k in coals.size():
		var cd: Array = coals[k]
		var c := Vector2(cd[0], cd[1]) * r
		var s: float = cd[2] * r
		var rock := SymbolArt._poly(7, s, k * 0.9, c, Vector2(1.25, 0.8))
		ci.draw_colored_polygon(rock, Color("1d1310", a))
		var heat := 0.55 + 0.45 * sin(t * 2.2 + k * 1.3)
		ci.draw_colored_polygon(SymbolArt._scaled(rock, 0.62, c * 0.38 + Vector2(0, -s * 0.15)), Color(Color("ff5a12").lerp(Color("ffc44a"), heat * 0.5), (0.55 + 0.4 * heat) * a))
		ci.draw_line(c + Vector2(-s * 0.5, -s * 0.1), c + Vector2(s * 0.3, s * 0.15), Color(Color("ffd06a"), 0.6 * heat * a), maxf(1.0, s * 0.12), true)
	# sparks drifting up out of the fire
	for k in 5:
		var u := fposmod(t * 0.55 + k * 0.21, 1.0)
		var p := Vector2(sin(k * 2.3 + t * 1.5) * r * 0.35 + (u * u) * r * 0.2 * sin(k * 4.0), lerpf(-r * 0.2, -r * 1.0, u))
		ci.draw_circle(p, r * 0.035 * (1.0 - u) + 0.8, Color(Color("ffd06a"), (1.0 - u) * a))


## Gold ore: a chunk of speckled granite split by seams of gold, with nuggets bulging out.
static func _ore(ci: CanvasItem, r: float, a: float, hl: float, t: float) -> void:
	_glow(ci, Vector2.ZERO, r * 0.8, Color("ffc93d"), (0.22 + hl * 0.6) * a)
	var rock := PackedVector2Array()
	for p in [Vector2(-0.76, 0.12), Vector2(-0.6, -0.36), Vector2(-0.22, -0.66), Vector2(0.24, -0.62), Vector2(0.62, -0.3), Vector2(0.78, 0.14), Vector2(0.5, 0.56), Vector2(-0.02, 0.66), Vector2(-0.5, 0.52)]:
		rock.append(p * r)
	ci.draw_colored_polygon(SymbolArt._scaled(rock, 1.02, Vector2(r * 0.05, r * 0.09)), Color(0, 0, 0, 0.5 * a))
	ci.draw_colored_polygon(rock, Color("3a3438", a))
	# facets, each shaded by the way it faces the light
	var ridge := Vector2(-0.1, -0.16) * r
	for k in rock.size():
		var p0 := rock[k]
		var p1 := rock[(k + 1) % rock.size()]
		var lit := ((p0 + p1) / 2.0).normalized().dot(SymbolArt.LIGHT)
		var col := Color("2a2529").lerp(Color("8a8088"), clampf(0.45 + lit * 0.55, 0.0, 1.0))
		ci.draw_polygon(PackedVector2Array([ridge, p0, p1]), PackedColorArray([Color(col.lightened(0.12), a), Color(col, a), Color(col.darkened(0.15), a)]))
		ci.draw_line(ridge, p0, Color(1, 1, 1, 0.08 * a), maxf(1.0, r * 0.018), true)
	# granite speckle and tiny quartz glints
	for k in 46:
		var p := Vector2(lerpf(-0.6, 0.6, _h(k * 1.37)), lerpf(-0.5, 0.5, _h(k * 2.71))) * r
		if not Geometry2D.is_point_in_polygon(p, rock):
			continue
		var s := r * (0.012 + 0.022 * _h(k * 4.13))
		var kind := _h(k * 6.07)
		ci.draw_circle(p, s, Color(1, 1, 1, 0.28 * a) if kind > 0.75 else Color(0, 0, 0, 0.3 * a))
	var rim := rock.duplicate()
	rim.append(rock[0])
	ci.draw_polyline(rim, Color("141114", 0.8 * a), maxf(1.2, r * 0.025), true)
	# gold seams cracking through the rock
	var pulse := 0.85 + 0.15 * sin(t * 2.4) + hl * 0.3
	var seams := [
		[Vector2(-0.66, 0.1), Vector2(-0.4, -0.04), Vector2(-0.14, 0.06), Vector2(0.12, -0.08), Vector2(0.4, 0.02), Vector2(0.7, -0.06)],
		[Vector2(-0.14, 0.06), Vector2(-0.22, 0.3), Vector2(-0.08, 0.56)],
		[Vector2(0.12, -0.08), Vector2(0.06, -0.34), Vector2(0.2, -0.56)],
	]
	for v in seams:
		var pl := PackedVector2Array()
		for p in v:
			pl.append(p * r)
		ci.draw_polyline(pl, Color("1a1208", 0.8 * a), maxf(3.5, r * 0.12), true)
		ci.draw_polyline(pl, Color(Color("b07a10"), a), maxf(2.5, r * 0.08), true)
		ci.draw_polyline(pl, Color(Color("ffe070").lightened(0.15 * pulse), a), maxf(1.2, r * 0.035), true)
	# nuggets of gold bulging from the seams
	for n in [[Vector2(-0.38, -0.04), 0.17, 1.0], [Vector2(0.38, 0.02), 0.15, 2.0], [Vector2(-0.2, 0.34), 0.13, 3.0], [Vector2(0.1, -0.36), 0.12, 4.0], [Vector2(0.12, 0.3), 0.09, 5.0]]:
		_nugget(ci, (n[0] as Vector2) * r, float(n[1]) * r, float(n[2]), a)
	for k in 3:
		var u := fposmod(t * 0.45 + k * 0.37, 1.0)
		var at: Vector2 = [Vector2(-0.44, -0.1), Vector2(0.33, -0.04), Vector2(0.05, -0.42)][k]
		SymbolArt._sparkle(ci, at * r, r * 0.22 * sin(u * PI), a)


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
