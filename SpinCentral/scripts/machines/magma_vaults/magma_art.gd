class_name MagmaArt
extends RefCounted
## Magma Vaults symbols, drawn in code: carved rune stones, forge tools, Ember the flame spirit,
## the Lava Wild and the Vaults (Stone, Iron, Gold, Crown) with their prizes.
## Index matches MagmaMath symbol ids. Light comes from the top left.

const ORANGE := Color("ff7a1a")
const LAVA := Color("ff4d12")
const LAVA_HOT := Color("ffd04a")
const BASALT := Color("2a2422")

const COLORS := [
	Color("ff6a2b"), # Fire rune
	Color("b9a48a"), # Stone rune
	Color("8fe3ff"), # Steam rune
	Color("b48cff"), # Ash rune
	Color("c9d2dc"), # Pickaxe
	Color("ffc44d"), # Lantern
	Color("e0a05a"), # Mine cart
	Color("ff9a2e"), # Ember
	Color("ff5a1f"), # Lava Wild
	Color("ffcf4a"), # Vault
]

const TIER_COLORS := [Color.TRANSPARENT, Color("9a948c"), Color("8fb4d8"), Color("ffc93d"), Color("d68bff")]


static func color(sym: int) -> Color:
	return COLORS[clampi(sym, 0, COLORS.size() - 1)]


static func tier_color(tier: int) -> Color:
	return TIER_COLORS[clampi(tier, 0, TIER_COLORS.size() - 1)]


static func _rrect(ci: CanvasItem, rect: Rect2, col: Color, radius: float, border: Color = Color.TRANSPARENT, bw: float = 0.0) -> void:
	ci.draw_style_box(UIKit.box(col, int(radius), border, int(bw)), rect)


static func _glow(ci: CanvasItem, p: Vector2, r: float, col: Color, a: float) -> void:
	for k in 4:
		ci.draw_circle(p, r * (1.0 + k * 0.22), Color(col, a * (0.22 - k * 0.045)))


## Draws `sym` centred at `center`. `r` is the half-size; `tier`/`label` are for Vaults;
## `highlight` 0..1 brightens it; `blurred` stretches it for spinning reels; `t` animates.
static func draw_symbol(ci: CanvasItem, sym: int, center: Vector2, r: float, highlight: float = 0.0, blurred: bool = false, t: float = 0.0, tier: int = 1, label: String = "") -> void:
	var a := 0.6 if blurred else 1.0
	ci.draw_set_transform(center, 0.0, Vector2(0.92, 1.35) if blurred else Vector2.ONE)
	match sym:
		0, 1, 2, 3:
			_rune(ci, sym, r, a, highlight, t)
		4:
			_pickaxe(ci, r, a, highlight, t)
		5:
			_lantern(ci, r, a, highlight, t)
		6:
			_cart(ci, r, a, highlight, t)
		7:
			_ember(ci, r, a, highlight, t)
		8:
			_wild(ci, r, a, highlight, blurred, t)
		9:
			draw_vault(ci, r, tier, label if not blurred else "", a, highlight, t)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- low symbols: carved rune stones

static func _rune(ci: CanvasItem, sym: int, r: float, a: float, hl: float, t: float) -> void:
	var col := color(sym)
	var stone := Rect2(-r * 0.78, -r * 0.82, r * 1.56, r * 1.64)
	ci.draw_style_box(UIKit.box(Color(0, 0, 0, 0.45 * a), int(r * 0.28)), Rect2(stone.position + Vector2(0, r * 0.08), stone.size))
	# basalt slab, lit top left
	_rrect(ci, stone, Color(BASALT.lerp(col, 0.12), a), r * 0.28, Color(col.darkened(0.3), 0.7 * a), maxf(2.0, r * 0.05))
	_rrect(ci, Rect2(stone.position + Vector2(r * 0.08, r * 0.08), Vector2(stone.size.x - r * 0.16, stone.size.y * 0.45)), Color(1, 1, 1, 0.05 * a), r * 0.22)
	# glowing carved glyph, breathing
	var pulse := 0.75 + 0.25 * sin(t * 2.2 + sym) + hl * 0.4
	var w := maxf(2.5, r * 0.11)
	var glow := Color(col, 0.35 * a * pulse)
	var line := Color(col.lightened(0.35 * pulse), a)
	var pts: Array = _glyph(sym, r)
	for stroke in pts:
		ci.draw_polyline(stroke, glow, w * 2.6, true)
	for stroke in pts:
		ci.draw_polyline(stroke, line, w, true)
	if hl > 0.0:
		_glow(ci, Vector2.ZERO, r * 0.7, col, hl * a)


static func _glyph(sym: int, r: float) -> Array:
	match sym:
		0: # fire: a flame outline
			var f := PackedVector2Array()
			for k in 13:
				var u := float(k) / 12.0
				var ang := lerpf(PI * 0.5, PI * 2.5, u)
				var rad := r * (0.36 + 0.14 * sin(u * TAU * 2.0))
				f.append(Vector2(cos(ang) * rad * 0.8, sin(ang) * rad * 0.6 + r * 0.12) + Vector2(0, -r * 0.42 * pow(maxf(0.0, -sin(ang)), 3.0)))
			return [f]
		1: # stone: twin peaks
			return [PackedVector2Array([Vector2(-r * 0.5, r * 0.36), Vector2(-r * 0.16, -r * 0.34), Vector2(r * 0.06, r * 0.02), Vector2(r * 0.22, -r * 0.18), Vector2(r * 0.5, r * 0.36), Vector2(-r * 0.5, r * 0.36)])]
		2: # steam: three rising waves
			var out := []
			for k in 3:
				var wv := PackedVector2Array()
				for j in 9:
					var y := lerpf(r * 0.42, -r * 0.42, j / 8.0)
					wv.append(Vector2((k - 1) * r * 0.3 + sin(j * 0.9 + k) * r * 0.08, y))
				out.append(wv)
			return out
		3: # ash: a spiral
			var sp := PackedVector2Array()
			for j in 28:
				var ang := j * 0.42
				sp.append(Vector2(cos(ang), sin(ang)) * r * (0.05 + j * 0.016))
			return [sp]
	return []


# ---------------------------------------------------------------- high symbols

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


static func _wild(ci: CanvasItem, r: float, a: float, hl: float, blurred: bool, t: float) -> void:
	_glow(ci, Vector2.ZERO, r * 0.9, LAVA, (0.55 + 0.25 * sin(t * 3.0) + hl * 0.4) * a)
	# molten orb with a cooled crust
	var orb := SymbolArt._poly(30, r * 0.72)
	var oc := PackedColorArray()
	for p in orb:
		oc.append(Color(Color("2a0f08").lerp(Color("7a2410"), clampf(0.5 + 0.5 * p.normalized().dot(SymbolArt.LIGHT), 0.0, 1.0)), a))
	ci.draw_polygon(orb, oc)
	# glowing cracks that pulse
	var hot := Color(LAVA_HOT.lerp(Color.WHITE, 0.2 * sin(t * 4.0)), a)
	var cracks := [
		[Vector2(-r * 0.5, -r * 0.3), Vector2(-r * 0.15, -r * 0.05), Vector2(r * 0.05, -r * 0.4), Vector2(r * 0.4, -r * 0.2)],
		[Vector2(-r * 0.15, -r * 0.05), Vector2(-r * 0.05, r * 0.3), Vector2(r * 0.35, r * 0.4)],
		[Vector2(-r * 0.05, r * 0.3), Vector2(-r * 0.45, r * 0.35)],
	]
	for cr in cracks:
		var pl := PackedVector2Array(cr)
		ci.draw_polyline(pl, Color(LAVA, 0.6 * a), maxf(3.0, r * 0.14), true)
		ci.draw_polyline(pl, hot, maxf(1.5, r * 0.05), true)
	ci.draw_arc(Vector2.ZERO, r * 0.72, 0, TAU, 40, Color(ORANGE.lightened(0.2), 0.9 * a), maxf(1.5, r * 0.05), true)
	SymbolArt._sparkle(ci, SymbolArt.LIGHT * r * 0.45, r * 0.16 * (0.7 + 0.3 * sin(t * 3.7)), 0.8 * a)
	if not blurred:
		var pill := Rect2(-r * 0.6, r * 0.5, r * 1.2, r * 0.42)
		ci.draw_style_box(UIKit.box(LAVA, 999, Color(1, 0.9, 0.6, 0.8), 2), pill)
		UIKit.draw_text_centered(ci, "WILD", pill.get_center(), int(r * 0.3), Color.WHITE)


# ---------------------------------------------------------------- vaults

## A vault door: riveted plate, a turning dial, tier colour, and its prize on a plate below.
static func draw_vault(ci: CanvasItem, r: float, tier: int, label: String, a: float = 1.0, hl: float = 0.0, t: float = 0.0) -> void:
	var col := tier_color(tier)
	if tier >= 3:
		_glow(ci, Vector2.ZERO, r * 0.85, col, (0.35 + 0.2 * sin(t * 2.5) + hl * 0.4) * a)
	elif hl > 0.0:
		_glow(ci, Vector2.ZERO, r * 0.85, col, hl * 0.6 * a)
	var door := Rect2(-r * 0.76, -r * 0.78, r * 1.52, r * 1.4)
	ci.draw_style_box(UIKit.box(Color(0, 0, 0, 0.5 * a), int(r * 0.2)), Rect2(door.position + Vector2(0, r * 0.08), door.size))
	var plate := col.darkened(0.45)
	ci.draw_style_box(UIKit.box(Color(plate, a), int(r * 0.2), Color(col.lightened(0.25), a), int(maxf(2.0, r * 0.06))), door)
	_rrect(ci, Rect2(door.position + Vector2(r * 0.1, r * 0.1), Vector2(door.size.x - r * 0.2, door.size.y * 0.4)), Color(1, 1, 1, 0.08 * a), r * 0.14)
	# rivets
	for p in [Vector2(-r * 0.62, -r * 0.64), Vector2(r * 0.62, -r * 0.64), Vector2(-r * 0.62, r * 0.48), Vector2(r * 0.62, r * 0.48)]:
		ci.draw_circle(p, r * 0.05, Color(col.lightened(0.4), a))
	# dial
	var dc := Vector2(0, -r * 0.1)
	ci.draw_circle(dc, r * 0.36, Color(col.darkened(0.6), a))
	ci.draw_arc(dc, r * 0.36, 0, TAU, 32, Color(col.lightened(0.3), a), maxf(2.0, r * 0.05), true)
	for k in 6:
		var ang := t * 0.6 + k * TAU / 6.0
		ci.draw_line(dc + Vector2(cos(ang), sin(ang)) * r * 0.12, dc + Vector2(cos(ang), sin(ang)) * r * 0.3, Color(col.lightened(0.2), a), maxf(1.5, r * 0.045), true)
	ci.draw_circle(dc, r * 0.1, Color(col.lightened(0.5), a))
	if tier == 4:
		_crown(ci, Vector2(0, -r * 0.86), r * 0.42, a, t)
	# prize plate
	if label != "":
		var pl := Rect2(-r * 0.86, r * 0.4, r * 1.72, r * 0.5)
		ci.draw_style_box(UIKit.box(Color(0.06, 0.04, 0.03, 0.92 * a), 999, Color(col, a), 2), pl)
		UIKit.draw_text_centered(ci, label, pl.get_center(), int(r * (0.34 if label.length() <= 4 else 0.28)), Color(Color("fff2c8") if tier < 3 else LAVA_HOT, a))
	SymbolArt._sparkle(ci, Vector2(-r * 0.45, -r * 0.5), r * 0.14 * maxf(0.0, sin(t * 2.3 + tier)), a * (0.6 if tier >= 2 else 0.3))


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
