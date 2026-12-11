class_name MachineThemes
extends RefCounted
## Machine styles players buy with coins (Economy.COSMETICS has prices, levels and names).
## Each style is a whole theme, not just a colour: a metal bezel with ornaments on its corners and
## a crest on top, a pattern in the cabinet, its own marquee bulbs, a matching spin button and an
## animated scene behind the machine (snowfall, drifting petals, rising embers...). Every machine
## can wear every style. "teal" is each machine's own original look and draws nothing extra.

const THEMES := {
	"teal": {"tag": "The machine's own look.", "edge": Color("2ee6cf"), "light": Color("2ee6cf"), "body": Color(0.10, 0.11, 0.14, 0.78), "slot": Color(0.03, 0.035, 0.05, 0.55)},
	"crimson": {"tag": "Red velvet, gold studs and ruby corners.", "edge": Color("ff5a6e"), "light": Color("ffd36b"), "body": Color(0.24, 0.04, 0.08, 0.94), "slot": Color(0.09, 0.015, 0.035, 0.76), "trim": Color("e8b04a"), "pattern": "tufted", "orn": "ruby", "bulb": "bulb", "fx": "lounge", "sky": [Color("5e1022"), Color("16040a")]},
	"emerald": {"tag": "Carved stone, creeping vines and falling leaves.", "edge": Color("3ee59f"), "light": Color("c4ff7a"), "body": Color(0.07, 0.15, 0.1, 0.94), "slot": Color(0.02, 0.06, 0.035, 0.76), "trim": Color("a9b99b"), "pattern": "vines", "orn": "leaf", "bulb": "dot", "fx": "jungle", "sky": [Color("124227"), Color("03100a")]},
	"violet": {"tag": "Neon grid, a retro sun and laser lights.", "edge": Color("ff4fd8"), "light": Color("4ff0ff"), "body": Color(0.1, 0.04, 0.19, 0.94), "slot": Color(0.04, 0.015, 0.08, 0.76), "trim": Color("b46bff"), "pattern": "grid", "orn": "chevron", "bulb": "dot", "fx": "synth", "sky": [Color("2c0a58"), Color("0a0418")]},
	"gold": {"tag": "Art-deco fans and a full ring of bulbs.", "edge": Color("ffcc4d"), "light": Color("fff1b0"), "body": Color(0.17, 0.12, 0.04, 0.94), "slot": Color(0.06, 0.045, 0.015, 0.76), "trim": Color("ffd36b"), "pattern": "deco", "orn": "fan", "bulb": "bulb", "fx": "palace", "sky": [Color("4e3608"), Color("140e02")]},
	"rose": {"tag": "Blossom branches and drifting petals.", "edge": Color("ff9ecb"), "light": Color("ffe0ef"), "body": Color(0.22, 0.09, 0.15, 0.94), "slot": Color(0.08, 0.03, 0.05, 0.74), "trim": Color("ffc2dc"), "pattern": "blossom", "orn": "flower", "bulb": "petal", "fx": "petals", "sky": [Color("4e1c38"), Color("160612")]},
	"arctic": {"tag": "Icicles, frosted glass and falling snow.", "edge": Color("bfefff"), "light": Color("ffffff"), "body": Color(0.1, 0.17, 0.24, 0.92), "slot": Color(0.03, 0.06, 0.1, 0.74), "trim": Color("dff6ff"), "pattern": "frost", "orn": "flake", "bulb": "flake", "fx": "snow", "edges": "ice", "sky": [Color("143c60"), Color("040c18")]},
	"obsidian": {"tag": "Cracked black rock with molten seams.", "edge": Color("ff6b3d"), "light": Color("ffb03b"), "body": Color(0.045, 0.04, 0.045, 0.96), "slot": Color(0.0, 0.0, 0.0, 0.76), "trim": Color("5e6372"), "pattern": "cracks", "orn": "spike", "bulb": "ember", "fx": "forge", "edges": "fire", "sky": [Color("3e1206"), Color("0a0302")]},
	"abyss": {"tag": "Sunken pearls, rising bubbles and glowing jellyfish.", "edge": Color("3ad1ff"), "light": Color("9ffff0"), "body": Color(0.02, 0.08, 0.14, 0.94), "slot": Color(0.0, 0.03, 0.06, 0.76), "trim": Color("6fd6c8"), "pattern": "waves", "orn": "pearl", "bulb": "bubble", "fx": "deep", "sky": [Color("06375a"), Color("010a14")]},
	"storm": {"tag": "Storm clouds, driving rain and lightning strikes.", "edge": Color("8fb4ff"), "light": Color("fff7a8"), "body": Color(0.07, 0.08, 0.12, 0.94), "slot": Color(0.02, 0.025, 0.04, 0.76), "trim": Color("a8b4c8"), "pattern": "rain", "orn": "bolt", "bulb": "dot", "fx": "storm", "sky": [Color("252c3e"), Color("07080e")]},
	"celestial": {"tag": "Golden orbits, a crescent moon and the constellations.", "edge": Color("ffd98a"), "light": Color("ffffff"), "body": Color(0.05, 0.04, 0.14, 0.94), "slot": Color(0.015, 0.01, 0.05, 0.76), "trim": Color("ffd98a"), "pattern": "orbits", "orn": "moon", "bulb": "star", "fx": "celestial", "sky": [Color("1a1450"), Color("04030f")]},
	"carnival": {"tag": "Featured style. Big-top stripes, bulbs and confetti.", "edge": Color("ff4a5e"), "light": Color("ffe066"), "body": Color(0.2, 0.05, 0.08, 0.94), "slot": Color(0.07, 0.015, 0.03, 0.76), "trim": Color("ffd36b"), "pattern": "stripes", "orn": "balloon", "bulb": "bulb", "fx": "carnival", "sky": [Color("4a0d1c"), Color("12030a")]},
	"haunted": {"tag": "Featured style. Cobwebs, candles and bats by moonlight.", "edge": Color("a77bff"), "light": Color("ffb03b"), "body": Color(0.07, 0.05, 0.1, 0.95), "slot": Color(0.02, 0.015, 0.035, 0.78), "trim": Color("7d7390"), "pattern": "webs", "orn": "skull", "bulb": "candle", "fx": "haunted", "sky": [Color("231a3a"), Color("06040c")]},
	"candy": {"tag": "Featured style. Candy stripes, lollipops and sprinkles.", "edge": Color("ff7ac8"), "light": Color("8ff0ff"), "body": Color(0.24, 0.1, 0.2, 0.94), "slot": Color(0.1, 0.03, 0.08, 0.72), "trim": Color("fff0f8"), "pattern": "candy", "orn": "lollipop", "bulb": "petal", "fx": "candy", "sky": [Color("5a1f4e"), Color("1a0616")]},
	"prismatic": {"tag": "A starfield frame that shifts through every colour.", "edge": Color.WHITE, "light": Color.WHITE, "body": Color(0.06, 0.05, 0.13, 0.94), "slot": Color(0.02, 0.02, 0.05, 0.72), "trim": Color.WHITE, "rainbow": true, "pattern": "stars", "orn": "prism", "bulb": "star", "fx": "cosmic", "sky": [Color("201048"), Color("05040f")]},
	# club-only styles (Economy.COSMETICS club_rank): earned by a club's rank, never bought
	"club_ember": {"tag": "Club exclusive. Living flames round the frame.", "edge": Color("ff7a1a"), "light": Color("ffd36b"), "body": Color(0.18, 0.07, 0.03, 0.94), "slot": Color(0.07, 0.025, 0.01, 0.76), "pulse": Color("ff3d1f"), "trim": Color("ff9a3c"), "pattern": "cracks", "orn": "crest", "bulb": "ember", "fx": "flames", "edges": "fire", "sky": [Color("501a06"), Color("120402")]},
	"club_frost": {"tag": "Club exclusive. Aurora skies over a frozen frame.", "edge": Color("7fe7ff"), "light": Color("e6fbff"), "body": Color(0.06, 0.13, 0.2, 0.92), "slot": Color(0.02, 0.05, 0.09, 0.74), "pulse": Color("3d8bff"), "trim": Color("9fe8ff"), "pattern": "frost", "orn": "crest", "bulb": "flake", "fx": "aurora", "edges": "ice", "sky": [Color("082c48"), Color("020814")]},
	"club_legend": {"tag": "Club exclusive. Royal gold filigree and a crown.", "edge": Color("ffd75e"), "light": Color("ffffff"), "body": Color(0.09, 0.05, 0.16, 0.94), "slot": Color(0.03, 0.02, 0.06, 0.76), "pulse": Color("b06bff"), "trim": Color("ffd75e"), "pattern": "filigree", "orn": "crown", "bulb": "bulb", "fx": "royal", "sky": [Color("2e1254"), Color("0a0414")]},
}


## True for every style that brings its own frame and scene (everything but the original look).
static func themed(id: String) -> bool:
	return id != "teal" and THEMES.has(id)


## The name players see (the original look takes the machine's own name).
static func title(id: String, machine_id: String = "") -> String:
	if id == "teal":
		return "Molten" if machine_id == MagmaMath.MACHINE_ID else "Volt Teal"
	for c in Economy.COSMETICS:
		if c["id"] == id:
			return String(c["name"])
	return id


static func tagline(id: String) -> String:
	return String(THEMES.get(id, THEMES["teal"]).get("tag", ""))


## The style's colours at time t (the prismatic style cycles through the rainbow).
static func colors(id: String, t: float = 0.0, offset: float = 0.0) -> Dictionary:
	var d: Dictionary = THEMES.get(id, THEMES["teal"]).duplicate()
	if d.get("rainbow", false):
		d["edge"] = Color.from_hsv(fposmod(t * 0.12 + offset, 1.0), 0.6, 1.0)
		d["light"] = Color.from_hsv(fposmod(t * 0.12 + offset + 0.5, 1.0), 0.5, 1.0)
	elif d.has("pulse"):
		# club styles breathe between two colours
		var k := 0.5 + 0.5 * sin(t * 1.6 + offset * TAU)
		d["edge"] = (d["edge"] as Color).lerp(d["pulse"], k * 0.55)
	return d


## The metal of the bezel and ornaments.
static func trim(id: String, t: float = 0.0) -> Color:
	var d: Dictionary = THEMES.get(id, THEMES["teal"])
	if d.get("rainbow", false):
		return Color.from_hsv(fposmod(t * 0.12, 1.0), 0.35, 1.0)
	return d.get("trim", d["edge"])


static func _kind(id: String, key: String) -> String:
	return String(THEMES.get(id, {}).get(key, ""))


## A repeatable pseudo-random number in 0..1 for particle k.
static func _h(k: int, salt: float) -> float:
	return fposmod(sin(k * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


## A point d pixels round the edge of rect, clockwise from the top-left corner.
static func _perim(rect: Rect2, d: float) -> Vector2:
	var w := rect.size.x
	var h := rect.size.y
	d = fposmod(d, 2.0 * (w + h))
	if d < w:
		return rect.position + Vector2(d, 0)
	d -= w
	if d < h:
		return rect.position + Vector2(w, d)
	d -= h
	if d < w:
		return rect.position + Vector2(w - d, h)
	d -= w
	return rect.position + Vector2(0, h - d)


# ---------------------------------------------------------------- the machine's cabinet

## The styled cabinet behind the reels: halo, metal bezel, the cabinet with its pattern, then the
## ornaments. `edge` and `glow` come from the board, which turns them gold during a tease.
static func draw_board(ci: CanvasItem, sz: Vector2, id: String, t: float, edge: Color, glow: Color) -> void:
	var th := colors(id, t)
	var metal := trim(id, t)
	var rect := Rect2(Vector2.ZERO, sz)
	UIKit.draw_box(ci, rect.grow(8), Color.TRANSPARENT, 40, Color.TRANSPARENT, 0, glow, 26)
	# the bezel: dark metal, a bright outer rim and an engraved inner line
	UIKit.draw_box(ci, rect.grow(12), Color(0.02, 0.02, 0.03), 42)
	UIKit.draw_box(ci, rect.grow(10), metal.darkened(0.5), 40, metal, 3)
	UIKit.draw_box(ci, rect.grow(5), Color.TRANSPARENT, 36, Color(metal.lightened(0.4), 0.6), 1)
	UIKit.draw_box(ci, rect, th["body"], 30, edge, 3)
	_pattern(ci, rect, id, t, th, metal)
	_edges(ci, rect, id, t, metal)
	var orn := _kind(id, "orn")
	for corner in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
		draw_ornament(ci, orn, corner, 17.0, id, t)
	draw_ornament(ci, orn, Vector2(rect.get_center().x, rect.position.y - 3.0), 15.0, id, t)
	draw_ornament(ci, orn, Vector2(rect.get_center().x, rect.end.y + 3.0), 12.0, id, t)


## The reel slots: the style's dark glass with a fine edge in its metal.
static func slot_box(id: String, t: float) -> StyleBoxFlat:
	var th := colors(id, t)
	return UIKit.box(th["slot"], 18, Color(trim(id, t), 0.22), 1)


## The marquee bulbs running round the bezel. `over` (when set) lights them all one colour, as a
## tease or free spins do.
static func draw_marquee(ci: CanvasItem, sz: Vector2, id: String, t: float, over: Color) -> void:
	var kind := _kind(id, "bulb")
	var rect := Rect2(Vector2.ZERO, sz).grow(5.0)
	var per := 2.0 * (rect.size.x + rect.size.y)
	if kind == "bulb":
		# a full ring of theatre bulbs with a chase running round it
		var n := 44
		for k in n:
			var p := _perim(rect, per * k / n)
			var on := fposmod(k - t * 9.0, 4.0) < 2.0
			var col: Color = over if over.a > 0.0 else colors(id, t, k * 0.03)["light"]
			draw_bulb(ci, kind, p, col, on, 1.0, t, k)
		return
	for k in 16:
		var p := _perim(rect, t * 160.0 + k * per / 16.0)
		var col: Color = over if over.a > 0.0 else colors(id, t, k * 0.07)["light"]
		draw_bulb(ci, kind, p, col, true, 1.0, t, k)


## One marquee light in the style's shape.
static func draw_bulb(ci: CanvasItem, kind: String, p: Vector2, col: Color, on: bool, s: float, t: float, k: int) -> void:
	match kind:
		"bulb":
			UIKit.disc(ci, p, 6.0 * s, Color(0.08, 0.06, 0.03))
			if on:
				UIKit.disc(ci, p, 11.0 * s, Color(col, 0.22))
			UIKit.disc(ci, p, 4.4 * s, col if on else col.darkened(0.55))
			if on:
				UIKit.disc(ci, p + Vector2(-1, -1) * s, 1.7 * s, Color.WHITE)
		"flake":
			if on:
				UIKit.disc(ci, p, 8.0 * s, Color(col, 0.18))
			for a in 3:
				var d := Vector2.from_angle(a * PI / 3.0 + t * 0.6) * 5.0 * s
				ci.draw_line(p - d, p + d, Color(col, 0.95 if on else 0.45), maxf(1.2, 1.6 * s), true)
		"petal":
			for a in 5:
				UIKit.disc(ci, p + Vector2.from_angle(a * TAU / 5.0 + k) * 2.6 * s, 2.3 * s, Color(col, 0.95 if on else 0.5))
			UIKit.disc(ci, p, 1.4 * s, Color("ffd36b"))
		"ember":
			var f := 0.6 + 0.4 * sin(t * 13.0 + k * 2.3)
			UIKit.disc(ci, p, 8.0 * s, Color(col.lerp(Color("ff4a1a"), 0.5), 0.22 * f))
			UIKit.disc(ci, p, 3.2 * s, Color(col, f))
		"star":
			BadgeArt.draw_icon(ci, "spark", p, 6.0 * s * (0.8 + 0.2 * sin(t * 6.0 + k)), Color(col, 0.95 if on else 0.5))
		"bubble":
			var bob := Vector2(0, sin(t * 3.0 + k) * 1.5 * s)
			ci.draw_arc(p + bob, 4.5 * s, 0, TAU, 14, Color(col, 0.9 if on else 0.4), maxf(1.0, 1.4 * s), true)
			UIKit.disc(ci, p + bob + Vector2(-1.5, -1.5) * s, 1.2 * s, Color(1, 1, 1, 0.8 if on else 0.3))
		"candle":
			var f := 0.7 + 0.3 * sin(t * 15.0 + k * 1.9)
			ci.draw_rect(Rect2(p + Vector2(-2.0, 0) * s, Vector2(4.0, 6.0) * s), Color("e8dcc0"))
			UIKit.disc(ci, p + Vector2(0, -2.5) * s, 6.0 * s * f, Color(col, 0.2 * f))
			UIKit.poly(ci, PackedVector2Array([p + Vector2(-1.8, 0) * s, p + Vector2(1.8, 0) * s, p + Vector2(sin(t * 9.0 + k), -6.0 * f) * s]), Color(col, f))
		_:
			UIKit.disc(ci, p, 7.0 * s, Color(col, 0.18 if on else 0.08))
			UIKit.disc(ci, p, 3.0 * s, Color(col, 0.85 if on else 0.4))


static var _cache := {}


## Shapes that never move are worked out once per size and kept.
static func _cached(key: String, rect: Rect2, make: Callable) -> Array:
	var k := "%s|%d|%d" % [key, int(rect.size.x), int(rect.size.y)]
	if not _cache.has(k):
		_cache[k] = make.call(rect)
	return _cache[k]


## The pattern in the cabinet: it shows round the reels and faintly behind them.
static func _pattern(ci: CanvasItem, rect: Rect2, id: String, t: float, th: Dictionary, metal: Color) -> void:
	var inner := rect.grow(-6.0)
	match _kind(id, "pattern"):
		"tufted":
			# quilted velvet: diamond seams with a gold stud round the rim
			for seg in _cached("tufted", rect, _make_diagonals.bind(36.0)):
				ci.draw_polyline(seg, Color(0, 0, 0, 0.32), 2.0)
			var per := 2.0 * (inner.size.x + inner.size.y)
			var n := int(per / 34.0)
			for k in n:
				var p := _perim(inner, per * k / n)
				UIKit.disc(ci, p, 2.8, metal.darkened(0.3))
				UIKit.disc(ci, p + Vector2(-0.6, -0.6), 1.6, metal.lightened(0.3))
		"vines":
			var vine: Array = _cached("vines", rect, _make_vine)
			ci.draw_polyline(vine[0], Color("2c6a36"), 3.0, true)
			for k in (vine[1] as Array).size():
				var lf: Array = vine[1][k]
				UIKit.poly(ci, BadgeArt._leaf(lf[0], lf[1], 13.0, 4.5), Color("3ecf7a") if k % 2 == 0 else Color("2fa860"))
		"grid":
			var hy := rect.position.y + rect.size.y * 0.3
			var cx := rect.get_center().x
			var pink := Color(th["edge"], 0.16)
			for i in 10:
				var f := fposmod(i / 10.0 + t * 0.12, 1.0)
				var y := hy + (rect.end.y - hy) * f * f
				ci.draw_line(Vector2(rect.position.x + 4, y), Vector2(rect.end.x - 4, y), Color(pink, pink.a * (0.3 + f)), 2.0)
			for i in range(-8, 9):
				ci.draw_line(Vector2(cx + i * 14.0, hy), Vector2(cx + i * rect.size.x * 0.12, rect.end.y - 3), pink, 2.0)
		"deco":
			var x := rect.position.x + 13.0
			while x < rect.end.x - 6.0:
				ci.draw_line(Vector2(x, rect.position.y + 4), Vector2(x, rect.end.y - 4), Color(metal, 0.07), 3.0)
				x += 26.0
			UIKit.draw_box(ci, rect.grow(-4.0), Color.TRANSPARENT, 26, Color(metal, 0.75), 2)
			UIKit.draw_box(ci, rect.grow(-8.0), Color.TRANSPARENT, 22, Color(metal, 0.4), 1)
		"blossom":
			var per := 2.0 * (inner.size.x + inner.size.y)
			var n := int(per / 64.0)
			for k in n:
				var p := _perim(inner, per * k / n + 20.0)
				for a in 5:
					UIKit.disc(ci, p + Vector2.from_angle(a * TAU / 5.0) * 2.6, 2.4, Color("ffd6e8"))
				UIKit.disc(ci, p, 1.5, Color("ffd36b"))
		"frost":
			for seg in _cached("frost", rect, _make_frost):
				ci.draw_polyline(seg, Color(1, 1, 1, 0.38), 1.5, true)
			UIKit.draw_box(ci, rect.grow(-4.0), Color.TRANSPARENT, 26, Color(1, 1, 1, 0.3), 2)
		"cracks":
			var glow := 0.55 + 0.3 * sin(t * 2.2)
			var lava: Color = th["edge"]
			for seg in _cached("cracks", rect, _make_cracks):
				ci.draw_polyline(seg, Color(lava, 0.5 * glow), 6.0, true)
				ci.draw_polyline(seg, Color(lava.lightened(0.5), glow), 2.0, true)
		"stars":
			for k in 70:
				var p := rect.position + Vector2(_h(k, 1.0) * rect.size.x, _h(k, 2.0) * rect.size.y)
				var tw := 0.5 + 0.5 * sin(t * (1.5 + _h(k, 3.0) * 3.0) + k)
				UIKit.disc(ci, p, 0.8 + 1.4 * _h(k, 4.0), Color(Color.from_hsv(fposmod(_h(k, 5.0) + t * 0.05, 1.0), 0.25, 1.0), 0.35 + 0.6 * tw))
		"filigree":
			var per := 2.0 * (inner.size.x + inner.size.y)
			var n := int(per / 48.0)
			for k in n:
				var p := _perim(inner, per * k / n)
				ci.draw_arc(p + Vector2(-3.5, 0), 3.5, PI, TAU * 0.95, 10, Color(metal, 0.85), 1.6, true)
				ci.draw_arc(p + Vector2(3.5, 0), 3.5, 0, PI * 0.95, 10, Color(metal, 0.85), 1.6, true)
			UIKit.draw_box(ci, rect.grow(-9.0), Color.TRANSPARENT, 24, Color(metal, 0.5), 1)
		"waves":
			for row in 3:
				var line := PackedVector2Array()
				var y0 := inner.end.y - 8.0 - row * 12.0
				var x := inner.position.x
				while x <= inner.end.x:
					line.append(Vector2(x, y0 + sin(x * 0.05 + t * 1.6 + row) * 3.0))
					x += 10.0
				ci.draw_polyline(line, Color(th["edge"], 0.22 - row * 0.05), 2.0, true)
			for k in 8:
				var p := Vector2(inner.position.x + _h(k, 91.0) * inner.size.x, inner.end.y - fposmod(t * 30.0 + _h(k, 92.0) * inner.size.y, inner.size.y))
				ci.draw_arc(p, 2.0 + 2.0 * _h(k, 93.0), 0, TAU, 10, Color(th["light"], 0.4), 1.2, true)
		"rain":
			for k in 26:
				var p := inner.position + Vector2(_h(k, 94.0) * inner.size.x, fposmod(_h(k, 95.0) * inner.size.y + t * 260.0, inner.size.y))
				ci.draw_line(p, p + Vector2(-5.0, 14.0), Color(th["edge"], 0.28), 1.5, true)
		"orbits":
			var c := rect.get_center()
			for k in 3:
				var rr := Vector2(rect.size.x * (0.3 + 0.12 * k), rect.size.y * (0.22 + 0.1 * k))
				var pts := PackedVector2Array()
				for j in 41:
					pts.append(c + Vector2(cos(j * TAU / 40.0) * rr.x, sin(j * TAU / 40.0) * rr.y))
				ci.draw_polyline(pts, Color(metal, 0.12), 1.5, true)
				var a := t * (0.4 - 0.1 * k) + k * 2.0
				UIKit.disc(ci, c + Vector2(cos(a) * rr.x, sin(a) * rr.y), 3.0, Color(metal, 0.8))
		"stripes":
			var x := rect.position.x + 6.0
			var k := 0
			while x < rect.end.x - 6.0:
				if k % 2 == 0:
					ci.draw_rect(Rect2(x, rect.position.y + 6.0, 18.0, rect.size.y - 12.0), Color(1, 1, 1, 0.05))
				x += 18.0
				k += 1
			var per := 2.0 * (inner.size.x + inner.size.y)
			var n := int(per / 30.0)
			for j in n:
				var on := fposmod(j - t * 5.0, 3.0) < 1.0
				UIKit.disc(ci, _perim(inner, per * j / n), 3.0, Color(th["light"], 0.95 if on else 0.35))
		"webs":
			for cn in [[rect.position, 0.0], [Vector2(rect.end.x, rect.position.y), PI / 2.0]]:
				var o: Vector2 = cn[0]
				var a0: float = cn[1]
				for s in 5:
					var ang := a0 + s * PI / 8.0
					ci.draw_line(o, o + Vector2.from_angle(ang) * 70.0, Color(1, 1, 1, 0.22), 1.0, true)
				for ring in 4:
					var pts := PackedVector2Array()
					for s in 5:
						pts.append(o + Vector2.from_angle(a0 + s * PI / 8.0) * (16.0 + ring * 15.0))
					ci.draw_polyline(pts, Color(1, 1, 1, 0.18), 1.0, true)
		"candy":
			var per := 2.0 * (inner.size.x + inner.size.y)
			var n := int(per / 16.0)
			for j in n:
				var p := _perim(inner, per * j / n + t * 20.0)
				UIKit.disc(ci, p, 4.0, Color("ff5aa8") if j % 2 == 0 else Color.WHITE)


static func _make_diagonals(rect: Rect2, step: float) -> Array:
	var out := []
	var poly := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var span := rect.size.x + rect.size.y
	var x := -rect.size.y
	while x < rect.size.x + rect.size.y:
		for dir: float in [1.0, -1.0]:
			var a := rect.position + Vector2(x, 0)
			var b := a + Vector2(span * dir, span)
			if dir < 0.0:
				a = rect.position + Vector2(rect.size.x - x, 0)
				b = a + Vector2(-span, span)
			for piece in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), poly):
				out.append(piece)
		x += step
	return out


static func _make_vine(rect: Rect2) -> Array:
	var inner := rect.grow(-6.0)
	var per := 2.0 * (inner.size.x + inner.size.y)
	var line := PackedVector2Array()
	var leaves := []
	var d := 0.0
	var k := 0
	while d <= per:
		var p := _perim(inner, d)
		var q := _perim(inner, d + 2.0)
		var nrm := (q - p).orthogonal().normalized()
		var off := sin(d * 0.07) * 3.0
		line.append(p + nrm * off)
		if k % 6 == 3:
			var side := 1.0 if int(k / 6.0) % 2 == 0 else -1.0
			leaves.append([p + nrm * off, ((q - p).normalized() + nrm * side * 1.3).normalized()])
		d += 8.0
		k += 1
	return [line, leaves]


static func _make_frost(rect: Rect2) -> Array:
	var out := []
	var corners := [[rect.position, Vector2(1, 1)], [Vector2(rect.end.x, rect.position.y), Vector2(-1, 1)], [Vector2(rect.position.x, rect.end.y), Vector2(1, -1)], [rect.end, Vector2(-1, -1)]]
	var u := clampf(rect.size.x / 676.0, 0.3, 1.2)
	var k := 0
	for cn in corners:
		var base: Vector2 = cn[0]
		var dir: Vector2 = cn[1]
		for arm in 3:
			var ang := dir.angle() + (arm - 1) * 0.45
			var length := (60.0 + 40.0 * _h(k, 7.0)) * u
			var a := base + Vector2.from_angle(ang) * 4.0
			var b := base + Vector2.from_angle(ang) * length
			out.append(PackedVector2Array([a, b]))
			for j in 3:
				var p := a.lerp(b, 0.3 + j * 0.22)
				var bl := length * (0.28 - j * 0.06)
				out.append(PackedVector2Array([p, p + Vector2.from_angle(ang + 0.7) * bl]))
				out.append(PackedVector2Array([p, p + Vector2.from_angle(ang - 0.7) * bl]))
			k += 1
	return out


static func _make_cracks(rect: Rect2) -> Array:
	var out := []
	var inner := rect.grow(-4.0)
	var per := 2.0 * (inner.size.x + inner.size.y)
	for k in 22:
		var p := _perim(inner, per * (k + _h(k, 9.0) * 0.5) / 22.0)
		var to_c := (rect.get_center() - p).normalized()
		var line := PackedVector2Array([p])
		var cur := p
		for j in 4:
			cur += to_c.rotated((_h(k * 7 + j, 11.0) - 0.5) * 1.6) * (9.0 + 8.0 * _h(k + j, 12.0))
			line.append(cur)
		out.append(line)
	return out


## Extras along the bezel's edges: snow on top and icicles below, or flames licking up.
static func _edges(ci: CanvasItem, rect: Rect2, id: String, t: float, metal: Color) -> void:
	match _kind(id, "edges"):
		"ice":
			var x := rect.position.x + 26.0
			var k := 0
			while x < rect.end.x - 26.0:
				UIKit.disc(ci, Vector2(x, rect.position.y - 10.0 + _h(k, 1.0) * 2.0), 5.0 + 4.0 * _h(k, 2.0), Color(0.95, 0.98, 1.0))
				x += 13.0
				k += 1
			x = rect.position.x + 34.0
			k = 0
			while x < rect.end.x - 34.0:
				var l := 7.0 + 13.0 * _h(k, 3.0)
				var y := rect.end.y + 10.0
				UIKit.poly(ci, PackedVector2Array([Vector2(x - 4, y), Vector2(x + 4, y), Vector2(x, y + l)]), Color(metal, 0.85))
				ci.draw_line(Vector2(x - 1, y + 1), Vector2(x - 0.5, y + l * 0.7), Color(1, 1, 1, 0.8), 1.2)
				x += 19.0 + 8.0 * _h(k, 4.0)
				k += 1
		"fire":
			var x := rect.position.x + 40.0
			var k := 0
			while x < rect.end.x - 40.0:
				var hf := 9.0 + 7.0 * (0.5 + 0.5 * sin(t * 7.0 + k * 1.9)) + 4.0 * _h(k, 5.0)
				var sway := sin(t * 4.0 + k) * 3.0
				var y := rect.position.y - 10.0
				UIKit.poly_colors(ci, PackedVector2Array([Vector2(x - 8, y + 2), Vector2(x + 8, y + 2), Vector2(x + sway, y - hf)]), PackedColorArray([Color("ff4a1a", 0.9), Color("ff4a1a", 0.9), Color("ffd36b", 0.0)]))
				UIKit.poly_colors(ci, PackedVector2Array([Vector2(x - 4, y + 2), Vector2(x + 4, y + 2), Vector2(x + sway * 0.6, y - hf * 0.6)]), PackedColorArray([Color("ffd36b", 0.95), Color("ffd36b", 0.95), Color("fff1b0", 0.0)]))
				x += 22.0
				k += 1


# ---------------------------------------------------------------- ornaments

## A theme's emblem: on the bezel's corners, as a crest on top and round the spin button.
static func draw_ornament(ci: CanvasItem, kind: String, c: Vector2, s: float, id: String, t: float) -> void:
	var metal := trim(id, t)
	match kind:
		"ruby":
			UIKit.disc(ci, c, s, Color(0.05, 0.03, 0.02))
			UIKit.disc(ci, c, s * 0.9, metal)
			UIKit.disc(ci, c, s * 0.72, metal.darkened(0.35))
			var gem := PackedVector2Array()
			for k in 8:
				gem.append(c + Vector2.from_angle(PI / 8.0 + k * PI / 4.0) * s * 0.62)
			UIKit.poly(ci, gem, Color("c80f36"))
			UIKit.poly(ci, PackedVector2Array([gem[4], gem[5], gem[6], c]), Color("ff4f72"))
			UIKit.poly(ci, PackedVector2Array([gem[0], gem[1], gem[2], c]), Color("8a0622"))
			UIKit.disc(ci, c + Vector2(-s * 0.22, -s * 0.24), s * 0.1, Color(1, 1, 1, 0.9))
		"leaf":
			UIKit.disc(ci, c, s * 0.7, Color("3d4a38"))
			UIKit.disc(ci, c, s * 0.55, metal.darkened(0.25))
			for k in 4:
				var dir := Vector2.from_angle(PI / 4.0 + k * PI / 2.0)
				UIKit.poly(ci, BadgeArt._leaf(c + dir * s * 0.3, dir, s * 0.95, s * 0.3), Color("3ecf7a") if k % 2 == 0 else Color("2fa860"))
				ci.draw_line(c + dir * s * 0.35, c + dir * s * 1.1, Color(0, 0.2, 0.05, 0.6), maxf(1.0, s * 0.06), true)
			UIKit.disc(ci, c, s * 0.24, Color("c4ff7a"))
		"chevron":
			var pink: Color = colors(id, t)["edge"]
			var cyan: Color = colors(id, t)["light"]
			UIKit.disc(ci, c, s * 1.1, Color(pink, 0.22))
			var tri := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.9, s * 0.6), c + Vector2(-s * 0.9, s * 0.6), c + Vector2(0, -s)])
			UIKit.poly(ci, PackedVector2Array([tri[0], tri[1], tri[2]]), Color(0.08, 0.02, 0.14))
			ci.draw_polyline(tri, pink, maxf(2.0, s * 0.16), true)
			var in_tri := PackedVector2Array([c + Vector2(0, -s * 0.45), c + Vector2(s * 0.42, s * 0.3), c + Vector2(-s * 0.42, s * 0.3), c + Vector2(0, -s * 0.45)])
			ci.draw_polyline(in_tri, cyan, maxf(1.5, s * 0.1), true)
		"fan":
			UIKit.disc(ci, c, s, Color(0.06, 0.04, 0.01))
			UIKit.disc(ci, c, s * 0.92, metal.darkened(0.45))
			for k in 12:
				var a0 := k * TAU / 12.0 + t * 0.15
				UIKit.poly(ci, PackedVector2Array([c, c + Vector2.from_angle(a0) * s * 0.88, c + Vector2.from_angle(a0 + TAU / 24.0) * s * 0.88]), metal if k % 2 == 0 else metal.darkened(0.15))
			UIKit.disc(ci, c, s * 0.34, metal.lightened(0.35))
			UIKit.disc(ci, c, s * 0.2, metal.darkened(0.2))
		"flower":
			for k in 5:
				var dir := Vector2.from_angle(-PI / 2.0 + k * TAU / 5.0 + sin(t * 0.8) * 0.08)
				UIKit.disc(ci, c + dir * s * 0.45, s * 0.42, Color("e86fa4"))
				UIKit.disc(ci, c + dir * s * 0.47, s * 0.34, Color("ffc2dc"))
			UIKit.disc(ci, c, s * 0.26, Color("ffd36b"))
			for k in 5:
				UIKit.disc(ci, c + Vector2.from_angle(k * TAU / 5.0) * s * 0.14, s * 0.05, Color("b8571a"))
		"flake":
			UIKit.disc(ci, c, s * 0.75, Color(metal, 0.22))
			var w := maxf(1.5, s * 0.13)
			for k in 6:
				var dir := Vector2.from_angle(-PI / 2.0 + k * PI / 3.0)
				ci.draw_line(c, c + dir * s, Color.WHITE, w, true)
				var mid := c + dir * s * 0.55
				ci.draw_line(mid, mid + dir.rotated(0.8) * s * 0.3, Color.WHITE, w * 0.8, true)
				ci.draw_line(mid, mid + dir.rotated(-0.8) * s * 0.3, Color.WHITE, w * 0.8, true)
			UIKit.disc(ci, c, s * 0.18, metal)
		"spike":
			var lava: Color = colors(id, t)["edge"]
			UIKit.disc(ci, c, s * 1.0, Color(lava, 0.18 + 0.1 * sin(t * 2.2)))
			for k in 3:
				var dir := Vector2.from_angle(-PI / 2.0 + (k - 1) * 0.7)
				var shard := PackedVector2Array([c + dir.orthogonal() * s * 0.28, c + dir * s * (1.15 if k == 1 else 0.85), c - dir.orthogonal() * s * 0.28, c - dir * s * 0.2])
				UIKit.poly(ci, shard, Color(0.1, 0.1, 0.12))
				ci.draw_line(shard[0], shard[1], Color(lava, 0.85), maxf(1.0, s * 0.07), true)
		"prism":
			var pts := [c + Vector2(0, -s), c + Vector2(s * 0.75, 0), c + Vector2(0, s), c + Vector2(-s * 0.75, 0)]
			for k in 4:
				UIKit.poly(ci, PackedVector2Array([c, pts[k], pts[(k + 1) % 4]]), Color.from_hsv(fposmod(t * 0.15 + k * 0.25, 1.0), 0.55, 1.0))
			ci.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color.WHITE, maxf(1.5, s * 0.1), true)
		"crest":
			var th := colors(id, t)
			UIKit.poly(ci, ClubEmblem._shield(c, s * 1.05), Color(0.03, 0.03, 0.05))
			UIKit.poly(ci, ClubEmblem._shield(c, s * 0.95), metal)
			UIKit.poly(ci, ClubEmblem._shield(c, s * 0.75), (th["edge"] as Color).darkened(0.35))
			BadgeArt.draw_icon(ci, "star", c + Vector2(0, -s * 0.08), s * 0.4, Color.WHITE)
		"crown":
			BadgeArt.draw_icon(ci, "crown", c + Vector2(0, s * 0.08), s * 1.05, Color(0.05, 0.03, 0.02))
			BadgeArt.draw_icon(ci, "crown", c, s * 0.9, metal)
			for k in 3:
				UIKit.disc(ci, c + Vector2((k - 1) * s * 0.42, s * 0.22), s * 0.12, Color("c83cff") if k != 1 else Color("ff3b5c"))
		"pearl":
			UIKit.disc(ci, c, s * 0.95, Color(0.02, 0.05, 0.08))
			for k in 2:
				var sh := PackedVector2Array()
				for j in 9:
					var a := PI + j * PI / 8.0
					sh.append(c + Vector2(cos(a) * s * 0.9, sin(a) * s * 0.6 * (1 if k == 0 else -1)))
				UIKit.poly(ci, sh, metal.darkened(0.2 * k))
			UIKit.disc(ci, c, s * 0.38, Color("eaf6ff"))
			UIKit.disc(ci, c + Vector2(-s * 0.12, -s * 0.12), s * 0.12, Color.WHITE)
		"bolt":
			UIKit.disc(ci, c, s, Color(0.05, 0.06, 0.1))
			UIKit.disc(ci, c, s * 0.85, Color(colors(id, t)["edge"], 0.2 + 0.15 * sin(t * 5.0)))
			BadgeArt.draw_icon(ci, "bolt", c, s * 0.8, colors(id, t)["light"])
		"moon":
			UIKit.disc(ci, c, s * 1.05, Color(metal, 0.18))
			BadgeArt.draw_icon(ci, "moon", c, s * 0.9, metal)
		"balloon":
			var bc: Color = [Color("ff4a5e"), Color("ffe066"), Color("4ac6ff")][int(absf(c.x + c.y)) % 3]
			ci.draw_line(c + Vector2(0, s * 0.5), c + Vector2(sin(t * 2.0) * s * 0.2, s * 1.1), Color(1, 1, 1, 0.6), maxf(1.0, s * 0.05), true)
			UIKit.disc(ci, c + Vector2(0, sin(t * 2.0) * s * 0.06), s * 0.6, bc)
			UIKit.disc(ci, c + Vector2(-s * 0.2, -s * 0.2), s * 0.14, Color(1, 1, 1, 0.7))
		"skull":
			UIKit.disc(ci, c, s, Color(0.04, 0.03, 0.06))
			UIKit.disc(ci, c, s * 0.85, Color(colors(id, t)["edge"], 0.15 + 0.1 * sin(t * 2.0)))
			BadgeArt.draw_icon(ci, "skull", c, s * 0.75, Color("ece4d4"))
		"lollipop":
			ci.draw_line(c, c + Vector2(0, s * 1.1), Color.WHITE, maxf(1.5, s * 0.12), true)
			UIKit.disc(ci, c, s * 0.7, Color("ff5aa8"))
			var sw := PackedVector2Array()
			for j in 24:
				var a := j * 0.55 + t * 1.5
				sw.append(c + Vector2.from_angle(a) * s * 0.66 * j / 23.0)
			ci.draw_polyline(sw, Color.WHITE, maxf(1.5, s * 0.14), true)


# ---------------------------------------------------------------- spin button

## A styled spin button (everything but its words): the orb in the style's colours inside a
## metal ring with the theme's ornaments and bulbs round it.
static func draw_spin(ci: CanvasItem, c: Vector2, r: float, id: String, t: float, pulse: float, disabled: bool) -> void:
	var th := colors(id, t)
	var outer: Color = th["edge"]
	var inner: Color = th["light"]
	var metal := trim(id, t)
	for k in 6:
		UIKit.disc(ci, c, r + 2.0 + k * r * 0.03, Color(outer, (0.07 + 0.06 * pulse) * (6 - k) / 6.0))
	UIKit.disc(ci, c, r + 1.0, Color(0.02, 0.02, 0.03))
	UIKit.disc(ci, c, r - 1.0, metal.darkened(0.4))
	var face := r * 0.86
	UIKit.disc(ci, c, face, Color(th["body"], 1.0))
	for k in 10:
		var f := k / 10.0
		# kept mid-dark so the white SPIN reads on every style, even the icy ones
		var col := outer.darkened(0.55).lerp(outer.lerp(inner, 0.35).darkened(0.12), f * 0.9)
		if disabled:
			col = col.lerp(Color("2a2f38"), 0.75)
		UIKit.disc(ci, c + Vector2(0, -face * 0.12 * f), (face - r * 0.06) * (1.0 - f * 0.45), col)
	_spin_face(ci, c, face, id, t)
	var ring := r * 0.93
	ci.draw_arc(c, ring, 0, TAU, 64, metal, r * 0.09, true)
	ci.draw_arc(c, ring + r * 0.03, PI * 1.05, PI * 1.55, 20, Color(1, 1, 1, 0.6), maxf(1.5, r * 0.02), true)
	ci.draw_arc(c, face, 0, TAU, 64, Color(0, 0, 0, 0.45), maxf(1.5, r * 0.02), true)
	var orn := _kind(id, "orn")
	var kind := _kind(id, "bulb")
	for k in 16:
		var ang := TAU * k / 16.0 - PI / 2.0
		var p := c + Vector2.from_angle(ang) * ring
		if k % 4 == 0:
			draw_ornament(ci, orn, p, r * 0.13, id, t)
		else:
			var on := fposmod(k - t * 6.0, 4.0) < 1.0
			draw_bulb(ci, kind, p, colors(id, t, k * 0.06)["light"], on, r / 110.0, t, k)


## A faint motif on the orb's face for the themes that have one.
static func _spin_face(ci: CanvasItem, c: Vector2, r: float, id: String, t: float) -> void:
	match _kind(id, "pattern"):
		"grid":
			var body: Color = colors(id, t)["body"]
			for k in 5:
				var y := c.y + r * (0.2 + k * 0.14)
				var hw := sqrt(maxf(0.0, r * r * 0.7 - (y - c.y) * (y - c.y)))
				ci.draw_line(Vector2(c.x - hw, y), Vector2(c.x + hw, y), Color(body, 1.0), r * 0.035 * (1 + k))
		"deco", "filigree":
			for k in 16:
				var a := k * TAU / 16.0
				ci.draw_line(c + Vector2.from_angle(a) * r * 0.35, c + Vector2.from_angle(a) * r * 0.8, Color(1, 1, 1, 0.08), r * 0.04, true)
		"stars", "frost":
			for k in 14:
				UIKit.disc(ci, c + Vector2(_h(k, 21.0) - 0.5, _h(k, 22.0) - 0.5) * r * 1.3, 1.0 + 1.5 * _h(k, 23.0), Color(1, 1, 1, 0.3 + 0.4 * (0.5 + 0.5 * sin(t * 3.0 + k))))
		"cracks":
			var lava: Color = colors(id, t)["edge"]
			for k in 5:
				var a := k * TAU / 5.0 + 0.4
				var p0 := c + Vector2.from_angle(a) * r * 0.85
				ci.draw_polyline(PackedVector2Array([p0, p0.lerp(c, 0.25) + Vector2.from_angle(a + 1.2) * r * 0.06, p0.lerp(c, 0.45)]), Color(lava.lightened(0.3), 0.55), maxf(1.0, r * 0.025), true)


# ---------------------------------------------------------------- the scene behind the machine

## The animated scene behind a styled machine, filling `rect`. `dens` thins the particles for
## small previews.
static func draw_scene(ci: CanvasItem, rect: Rect2, id: String, t: float, dens: float = 1.0) -> void:
	var d: Dictionary = THEMES.get(id, {})
	if not d.has("sky"):
		return
	var top: Color = d["sky"][0]
	var bot: Color = d["sky"][1]
	var o := rect.position
	var w := rect.size.x
	var h := rect.size.y
	var cx := o.x + w / 2.0
	UIKit.poly_colors(ci, PackedVector2Array([o, Vector2(o.x + w, o.y), rect.end, Vector2(o.x, o.y + h)]), PackedColorArray([top, top, bot, bot]))
	var metal := trim(id, t)
	var u := w / 720.0 # sizes scale with the scene
	match String(d.get("fx", "")):
		"lounge":
			# a spotlight on the machine, velvet curtains at the sides, gold glints
			UIKit.poly_colors(ci, PackedVector2Array([Vector2(cx - 40 * u, o.y), Vector2(cx + 40 * u, o.y), Vector2(cx + w * 0.48, o.y + h), Vector2(cx - w * 0.48, o.y + h)]), PackedColorArray([Color(1, 0.85, 0.8, 0.14), Color(1, 0.85, 0.8, 0.14), Color(1, 0.85, 0.8, 0.0), Color(1, 0.85, 0.8, 0.0)]))
			for side in 2:
				for k in 4:
					var x := o.x + k * 15.0 * u if side == 0 else o.x + w - (k + 1) * 15.0 * u
					var sway := sin(t * 0.7 + k) * 2.0 * u
					ci.draw_rect(Rect2(x + sway, o.y, 15.0 * u, h), Color(top.lightened(0.18) if k % 2 == 0 else top.darkened(0.3), 0.95))
				UIKit.disc(ci, Vector2(o.x + 30 * u if side == 0 else o.x + w - 30 * u, o.y + h * 0.42), 7 * u, metal)
			_twinkles(ci, rect, int(22 * dens), t, metal, 7.0 * u)
		"jungle":
			for k in 3:
				var x := o.x + w * (0.2 + k * 0.3)
				UIKit.poly_colors(ci, PackedVector2Array([Vector2(x - 30 * u, o.y), Vector2(x + 30 * u, o.y), Vector2(x + 140 * u, o.y + h), Vector2(x - 20 * u, o.y + h)]), PackedColorArray([Color(0.8, 1, 0.6, 0.08), Color(0.8, 1, 0.6, 0.08), Color(0.8, 1, 0.6, 0), Color(0.8, 1, 0.6, 0)]))
			for k in int(8 * dens) + 2:
				var x := o.x + _h(k, 1.0) * w
				var length := h * (0.12 + 0.22 * _h(k, 2.0))
				var sway := sin(t * 0.9 + k) * 10.0 * u
				var line := PackedVector2Array()
				for j in 11:
					var f := j / 10.0
					line.append(Vector2(x + sway * f * f + sin(j * 0.9 + k) * 4 * u, o.y + f * length))
				ci.draw_polyline(line, Color("1f5a2c"), 3.0 * u, true)
				for j in range(2, 11, 2):
					var dir := Vector2.from_angle(PI / 2.0 + (0.9 if j % 4 == 0 else -0.9))
					UIKit.poly(ci, BadgeArt._leaf(line[j], dir, 16 * u, 5 * u), Color("3ecf7a") if j % 4 == 0 else Color("2fa860"))
			for k in int(14 * dens):
				var p := _fall(rect, k, t, 30.0 * u, 60.0 * u, 30.0 * u)
				UIKit.poly(ci, BadgeArt._leaf(p, Vector2.from_angle(t * 1.4 + k), 14 * u, 5 * u), Color("4fdc85", 0.85))
		"synth":
			_twinkles(ci, Rect2(o, Vector2(w, h * 0.55)), int(40 * dens), t, Color.WHITE, 3.0 * u, true)
			var sc := Vector2(cx, o.y + h * 0.28)
			var rad := w * 0.32
			UIKit.disc(ci, sc, rad * 1.3, Color("ff2d95", 0.14))
			var step := maxf(3.0, 6.0 * u / dens)
			var y := -rad
			while y < rad:
				var band := int((y + rad * 2.0) / (rad * 0.13))
				if not (y > rad * 0.1 and band % 2 == 1):
					var hw := sqrt(maxf(0.0, rad * rad - y * y))
					ci.draw_line(Vector2(cx - hw, sc.y + y), Vector2(cx + hw, sc.y + y), Color("ffe14d").lerp(Color("ff2d95"), (y + rad) / (2.0 * rad)), step + 0.6)
				y += step
			var hy := o.y + h * 0.64
			UIKit.poly_colors(ci, PackedVector2Array([Vector2(o.x, hy), Vector2(o.x + w, hy), rect.end, Vector2(o.x, o.y + h)]), PackedColorArray([Color("1c0638"), Color("1c0638"), Color("07020f"), Color("07020f")]))
			var pink := Color("ff4fd8")
			for i in 12:
				var f := fposmod(i / 12.0 + t * 0.12, 1.0)
				var gy := hy + (o.y + h - hy) * f * f
				ci.draw_line(Vector2(o.x, gy), Vector2(o.x + w, gy), Color(pink, 0.15 + 0.55 * f), 2.0 * u)
			for i in range(-12, 13):
				ci.draw_line(Vector2(cx + i * w * 0.035, hy), Vector2(cx + i * w * 0.3, o.y + h), Color(pink, 0.45), 2.0 * u)
			ci.draw_line(Vector2(o.x, hy), Vector2(o.x + w, hy), Color("ff9bf0"), 3.0 * u)
		"palace":
			var c := Vector2(cx, o.y + h * 0.42)
			for k in 20:
				var a0 := k * TAU / 20.0 + t * 0.04
				UIKit.poly(ci, PackedVector2Array([c, c + Vector2.from_angle(a0) * h, c + Vector2.from_angle(a0 + TAU / 40.0) * h]), Color(metal, 0.07))
			for k in int(26 * dens):
				var p := _fall(rect, k, t, 12.0 * u, 26.0 * u, 12.0 * u)
				var tw := 0.5 + 0.5 * sin(t * 4.0 + k * 1.7)
				BadgeArt.draw_icon(ci, "spark", p, (3.0 + 4.0 * tw) * u, Color(metal.lightened(0.3), 0.4 + 0.5 * tw))
		"petals":
			for side in 2:
				var sx := -1.0 if side == 0 else 1.0
				var base := Vector2(cx + sx * w * 0.55, o.y + h * 0.1)
				var branch := PackedVector2Array()
				for j in 9:
					var f := j / 8.0
					branch.append(base + Vector2(-sx * w * 0.42 * f, -h * 0.07 * f + sin(f * 3.0) * h * 0.03))
				ci.draw_polyline(branch, Color("3a1f24"), 7.0 * u, true)
				for j in range(2, 9, 2):
					var tip := branch[j] + Vector2(-sx * 20 * u, 24 * u)
					ci.draw_line(branch[j], tip, Color("3a1f24"), 3.0 * u, true)
					draw_ornament(ci, "flower", tip, 11 * u, id, t)
					draw_ornament(ci, "flower", branch[j] + Vector2(0, -8 * u), 9 * u, id, t)
			for k in int(24 * dens):
				var p := _fall(rect, k, t, 25.0 * u, 55.0 * u, 40.0 * u)
				UIKit.poly(ci, BadgeArt._leaf(p, Vector2.from_angle(t * 2.0 + k), 9 * u, 4 * u), Color("ffc2dc", 0.9) if k % 3 != 0 else Color("ff9ecb", 0.9))
		"snow":
			for seg in _cached("frost_scene", rect, _make_frost):
				ci.draw_polyline(seg, Color(1, 1, 1, 0.16), 2.0 * u, true)
			for k in int(48 * dens):
				var p := _fall(rect, k, t, 30.0 * u, 75.0 * u, 18.0 * u)
				UIKit.disc(ci, p, (1.5 + 2.8 * _h(k, 6.0)) * u, Color(1, 1, 1, 0.45 + 0.45 * _h(k, 7.0)))
			for k in int(5 * dens):
				var p := _fall(rect, k + 100, t, 18.0 * u, 30.0 * u, 25.0 * u)
				draw_ornament(ci, "flake", p, 8 * u, id, t)
		"forge":
			UIKit.poly_colors(ci, PackedVector2Array([Vector2(o.x, o.y + h * 0.5), Vector2(o.x + w, o.y + h * 0.5), rect.end, Vector2(o.x, o.y + h)]), PackedColorArray([Color("ff4a1a", 0.0), Color("ff4a1a", 0.0), Color("ff4a1a", 0.5), Color("ff4a1a", 0.5)]))
			var rocks := PackedVector2Array([Vector2(o.x, o.y + h)])
			for j in 15:
				rocks.append(Vector2(o.x + w * j / 14.0, o.y + h * (0.9 - 0.08 * _h(j, 31.0))))
			rocks.append(rect.end)
			UIKit.poly(ci, rocks, Color(0.04, 0.025, 0.025))
			_embers(ci, rect, int(34 * dens), t, u)
		"cosmic":
			for k in 5:
				var p := o + Vector2(_h(k, 41.0) * w, _h(k, 42.0) * h)
				UIKit.disc(ci, p, w * (0.35 + 0.25 * _h(k, 43.0)), Color(Color.from_hsv(fposmod(_h(k, 44.0) + t * 0.02, 1.0), 0.7, 0.8), 0.1))
			_twinkles(ci, rect, int(60 * dens), t, Color.WHITE, 3.5 * u, true)
			var ph := fposmod(t / 5.0, 1.0)
			if ph < 0.22:
				var f := ph / 0.22
				var a := o + Vector2(w * (0.15 + 0.6 * f), h * (0.08 + 0.25 * f))
				UIKit.poly_colors(ci, PackedVector2Array([a - Vector2(120, 50) * u, a + Vector2(0, -1.5) * u, a + Vector2(0, 1.5) * u]), PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9 * (1.0 - f)), Color(1, 1, 1, 0.9 * (1.0 - f))]))
		"flames":
			UIKit.poly_colors(ci, PackedVector2Array([Vector2(o.x, o.y + h * 0.55), Vector2(o.x + w, o.y + h * 0.55), rect.end, Vector2(o.x, o.y + h)]), PackedColorArray([Color("ff5a1a", 0.0), Color("ff5a1a", 0.0), Color("ff5a1a", 0.45), Color("ff5a1a", 0.45)]))
			var n := int(12 * dens) + 4
			for layer in 2:
				for k in n:
					var x := o.x + (k + 0.5) / n * w
					var hf := h * (0.1 + 0.07 * sin(t * 3.0 + k * 1.7) + 0.06 * _h(k, 51.0)) * (1.0 if layer == 0 else 0.6)
					var hw := w / n * (0.75 if layer == 0 else 0.45)
					var sway := sin(t * 2.5 + k) * 10.0 * u
					var c0 := Color("ff3d1f", 0.85) if layer == 0 else Color("ffb03b", 0.9)
					UIKit.poly_colors(ci, PackedVector2Array([Vector2(x - hw, o.y + h), Vector2(x + hw, o.y + h), Vector2(x + sway, o.y + h - hf)]), PackedColorArray([c0, c0, Color(c0, 0.0)]))
			_embers(ci, rect, int(26 * dens), t, u)
		"aurora":
			_twinkles(ci, rect, int(36 * dens), t, Color.WHITE, 3.0 * u, true)
			var cols := [Color("3effa8"), Color("2ee6cf"), Color("b06bff")]
			var segs := maxi(8, int(24 * dens))
			for i in 3:
				var c0: Color = cols[i]
				for j in segs:
					var pts := PackedVector2Array()
					for e: int in [j, j + 1]:
						var x := o.x + float(e) / segs * w
						var yt := o.y + h * (0.06 + 0.06 * i) + sin(e * 0.5 + t * 0.6 + i * 2.0) * h * 0.04
						pts.append(Vector2(x, yt))
					var yb0 := pts[0].y + h * (0.14 + 0.04 * sin(j * 0.3 + t * 0.5))
					var yb1 := pts[1].y + h * (0.14 + 0.04 * sin((j + 1) * 0.3 + t * 0.5))
					UIKit.poly_colors(ci, PackedVector2Array([pts[0], pts[1], Vector2(pts[1].x, yb1), Vector2(pts[0].x, yb0)]), PackedColorArray([Color(c0, 0.0), Color(c0, 0.0), Color(c0, 0.32), Color(c0, 0.32)]))
			for k in int(16 * dens):
				var p := _fall(rect, k, t, 15.0 * u, 35.0 * u, 15.0 * u)
				UIKit.disc(ci, p, 2.0 * u, Color(1, 1, 1, 0.6))
		"royal":
			var c := Vector2(cx, o.y - h * 0.05)
			var swing := sin(t * 0.3) * 0.08
			for k in 14:
				var a0 := PI * 0.18 + k * PI * 0.64 / 14.0 + swing
				UIKit.poly(ci, PackedVector2Array([c, c + Vector2.from_angle(a0) * h * 1.2, c + Vector2.from_angle(a0 + PI * 0.64 / 28.0) * h * 1.2]), Color(metal, 0.06) if k % 2 == 0 else Color("b06bff", 0.06))
			BadgeArt.draw_icon(ci, "crown", Vector2(cx, o.y + h * 0.1), w * 0.12, Color(metal, 0.14))
			for k in int(28 * dens):
				var p := _fall(rect, k, t, 10.0 * u, 22.0 * u, 14.0 * u)
				var tw := 0.5 + 0.5 * sin(t * 3.0 + k * 1.3)
				BadgeArt.draw_icon(ci, "star" if k % 3 == 0 else "spark", p, (3.0 + 3.5 * tw) * u, Color(metal, 0.35 + 0.55 * tw))
		"deep":
			# light rays from the surface, rising bubbles and drifting jellyfish
			for k in 4:
				var x := o.x + w * (0.15 + k * 0.24) + sin(t * 0.3 + k) * 20.0 * u
				UIKit.poly_colors(ci, PackedVector2Array([Vector2(x - 20 * u, o.y), Vector2(x + 20 * u, o.y), Vector2(x + 90 * u, o.y + h * 0.8), Vector2(x - 10 * u, o.y + h * 0.8)]), PackedColorArray([Color(0.6, 1, 1, 0.1), Color(0.6, 1, 1, 0.1), Color(0.6, 1, 1, 0), Color(0.6, 1, 1, 0)]))
			for k in int(3 * dens) + 1:
				var p := _fall(rect, k + 200, t, 10.0 * u, 18.0 * u, 30.0 * u)
				p.y = rect.end.y - (p.y - o.y)
				var pulse := 0.85 + 0.15 * sin(t * 2.0 + k)
				ci.draw_arc(p, 26 * u * pulse, PI, TAU, 16, Color("ff8ff0", 0.5), 3.0 * u, true)
				UIKit.disc(ci, p, 22 * u * pulse, Color("ff8ff0", 0.12))
				for j in 4:
					var tx := p.x + (j - 1.5) * 10 * u
					ci.draw_polyline(PackedVector2Array([Vector2(tx, p.y), Vector2(tx + sin(t * 3.0 + j) * 5 * u, p.y + 24 * u), Vector2(tx, p.y + 44 * u)]), Color("ff8ff0", 0.35), 2.0 * u, true)
			for k in int(30 * dens):
				var p := _fall(rect, k, t, 30.0 * u, 70.0 * u, 8.0 * u)
				p.y = rect.end.y - (p.y - o.y)
				ci.draw_arc(p, (2.0 + 4.0 * _h(k, 101.0)) * u, 0, TAU, 10, Color(0.8, 1, 1, 0.45), 1.5 * u, true)
		"storm":
			# rolling clouds, slanting rain and a lightning flash every few seconds
			var ph := fposmod(t / 4.5, 1.0)
			if ph < 0.06:
				ci.draw_rect(rect, Color(0.85, 0.9, 1.0, 0.25 * (1.0 - ph / 0.06)))
				var bx := o.x + w * (0.2 + 0.6 * _h(int(t / 4.5), 111.0))
				var bolt := PackedVector2Array([Vector2(bx, o.y)])
				for j in 7:
					bolt.append(Vector2(bx + (_h(j + int(t / 4.5) * 9, 112.0) - 0.5) * 60 * u, o.y + h * 0.08 * (j + 1)))
				ci.draw_polyline(bolt, Color(1, 1, 0.8, 0.9), 4.0 * u, true)
			for k in 7:
				var cx2 := o.x + fposmod(_h(k, 113.0) * w + t * 12.0 * u, w + 200 * u) - 100 * u
				UIKit.disc(ci, Vector2(cx2, o.y + h * (0.04 + 0.06 * _h(k, 114.0))), (70 + 50 * _h(k, 115.0)) * u, Color(top.lightened(0.15), 0.5))
			for k in int(50 * dens):
				var p := _fall(rect, k, t, 700.0 * u, 900.0 * u, 0.0)
				ci.draw_line(p, p + Vector2(-8, 22) * u, Color(0.7, 0.8, 1.0, 0.35), 1.5 * u, true)
		"celestial":
			_twinkles(ci, rect, int(50 * dens), t, Color.WHITE, 3.0 * u, true)
			var mc := Vector2(o.x + w * 0.78, o.y + h * 0.12)
			UIKit.disc(ci, mc, 60 * u, Color(metal, 0.12))
			BadgeArt.draw_icon(ci, "moon", mc, 44 * u, Color(metal, 0.85))
			for g in 2:
				var pts := PackedVector2Array()
				for j in 5:
					pts.append(o + Vector2(w * (0.08 + 0.35 * g + 0.07 * j), h * (0.1 + 0.08 * _h(j + g * 5, 121.0) + 0.25 * g)))
				ci.draw_polyline(pts, Color(metal, 0.25), 1.5 * u, true)
				for p in pts:
					BadgeArt.draw_icon(ci, "spark", p, 6 * u * (0.8 + 0.2 * sin(t * 3.0 + p.x)), Color(metal, 0.8))
		"carnival":
			var c := Vector2(cx, o.y - h * 0.1)
			for k in 16:
				var a0 := PI * 0.15 + k * PI * 0.7 / 16.0
				UIKit.poly(ci, PackedVector2Array([c, c + Vector2.from_angle(a0) * h * 1.3, c + Vector2.from_angle(a0 + PI * 0.7 / 32.0) * h * 1.3]), Color("ff4a5e", 0.1) if k % 2 == 0 else Color(1, 1, 1, 0.04))
			var cols := [Color("ff4a5e"), Color("ffe066"), Color("4ac6ff"), Color("5dff9d"), Color("ff8ff0")]
			for k in int(36 * dens):
				var p := _fall(rect, k, t, 40.0 * u, 80.0 * u, 20.0 * u)
				var a := t * 3.0 + k
				ci.draw_rect(Rect2(p, Vector2(7, 3.5 + 3.0 * absf(sin(a))) * u), Color(cols[k % 5], 0.85))
		"haunted":
			var mc := Vector2(o.x + w * 0.25, o.y + h * 0.14)
			UIKit.disc(ci, mc, 90 * u, Color(1, 0.95, 0.8, 0.06))
			UIKit.disc(ci, mc, 52 * u, Color("f4ecd0", 0.85))
			for k in int(5 * dens) + 1:
				var p := o + Vector2(fposmod(_h(k, 131.0) * w + t * 40.0 * u * (0.6 + _h(k, 132.0)), w + 60 * u) - 30 * u, h * (0.08 + 0.3 * _h(k, 133.0)) + sin(t * 2.0 + k) * 12 * u)
				var flap := sin(t * 12.0 + k) * 6 * u
				UIKit.poly(ci, PackedVector2Array([p, p + Vector2(-16 * u, -flap), p + Vector2(-8 * u, 3 * u), p + Vector2(0, 6 * u), p + Vector2(8 * u, 3 * u), p + Vector2(16 * u, -flap)]), Color(0.03, 0.02, 0.05, 0.9))
			for k in 3:
				var fy := o.y + h * (0.8 + 0.06 * k)
				var fx := o.x + fposmod(t * (10 + 6 * k) * u, w) - w * 0.5
				UIKit.disc(ci, Vector2(fx + w * 0.5, fy), w * 0.4, Color(0.7, 0.65, 0.9, 0.06))
		"candy":
			var cols := [Color("ff5aa8"), Color("8ff0ff"), Color("ffe066"), Color("b98cff"), Color.WHITE]
			for k in int(44 * dens):
				var p := _fall(rect, k, t, 35.0 * u, 70.0 * u, 15.0 * u)
				var sd := Vector2.from_angle(t * 2.0 + k) * 5 * u
				ci.draw_line(p - sd, p + sd, Color(cols[k % 5], 0.9), 3.5 * u, true)
			for side in 2:
				var x := o.x + (40 * u if side == 0 else w - 40 * u)
				ci.draw_line(Vector2(x, o.y + h * 0.55), Vector2(x, o.y + h), Color(1, 1, 1, 0.5), 6 * u)
				draw_ornament(ci, "lollipop", Vector2(x, o.y + h * 0.55), 34 * u, id, t)


## Where falling particle k is: drifting down at its own speed with a gentle sway.
static func _fall(rect: Rect2, k: int, t: float, v0: float, v1: float, sway: float) -> Vector2:
	var span := rect.size.y + 40.0
	var y := fposmod(_h(k, 61.0) * span + t * lerpf(v0, v1, _h(k, 62.0)), span) - 20.0
	var x := _h(k, 63.0) * rect.size.x + sin(t * (0.6 + _h(k, 64.0)) + k) * sway
	return rect.position + Vector2(x, y)


## Stars or glints that twinkle in place.
static func _twinkles(ci: CanvasItem, rect: Rect2, n: int, t: float, col: Color, s: float, dots: bool = false) -> void:
	for k in n:
		var p := rect.position + Vector2(_h(k, 71.0) * rect.size.x, _h(k, 72.0) * rect.size.y)
		var tw := 0.5 + 0.5 * sin(t * (1.0 + 2.5 * _h(k, 73.0)) + k * 2.1)
		if dots and k % 6 != 0:
			UIKit.disc(ci, p, s * (0.25 + 0.3 * _h(k, 74.0)), Color(col, 0.25 + 0.65 * tw))
		elif tw > 0.55:
			BadgeArt.draw_icon(ci, "spark", p, s * (tw - 0.45) * 1.8, Color(col, tw))


## Embers rising and flickering.
static func _embers(ci: CanvasItem, rect: Rect2, n: int, t: float, u: float) -> void:
	for k in n:
		var p := _fall(rect, k, t, 40.0 * u, 95.0 * u, 18.0 * u)
		p.y = rect.end.y - (p.y - rect.position.y)
		var f := 0.5 + 0.5 * sin(t * 11.0 + k * 2.7)
		UIKit.disc(ci, p, 7.0 * u, Color("ff6a1a", 0.18 * f))
		UIKit.disc(ci, p, (1.6 + 1.6 * _h(k, 81.0)) * u, Color(Color("ffb03b").lerp(Color("ff4a1a"), _h(k, 82.0)), 0.5 + 0.5 * f))


## Fills the whole screen behind a styled machine. It reads the style from `source` (the board),
## so it follows every change of style without being told.
class Ambience:
	extends Control
	var source: Node
	var _t := 0.0
	var _acc := 0.0
	var _id := ""

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		top_level = true
		z_index = -1
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.45)

	func _process(delta: float) -> void:
		_t += delta
		_acc += delta
		var id := String(source.get("theme_id")) if is_instance_valid(source) else "teal"
		var vr := get_viewport_rect()
		if size != vr.size or position != Vector2.ZERO:
			position = Vector2.ZERO
			size = vr.size
		if id != _id or (_acc >= UIKit.IDLE_STEP and MachineThemes.themed(id) and is_visible_in_tree()):
			_id = id
			_acc = 0.0
			queue_redraw()

	func _draw() -> void:
		if MachineThemes.themed(_id):
			MachineThemes.draw_scene(self, Rect2(Vector2.ZERO, size), _id, _t)


static func swatch(id: String, px: float = 88.0) -> Control:
	var c := Swatch.new()
	c.id = id
	c.custom_minimum_size = Vector2(px, px)
	return c


## A small live preview of a style: its scene, a little machine in its frame and its spin button.
class Swatch:
	extends Control
	var id := "teal"
	var _t := 0.0
	var _idle_acc := 0.0
	const V := 300.0 ## drawn at this size, then scaled to fit
	const SYMS := ["bolt", "gem", "star", "crown", "flame", "clover"]

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		clip_contents = true
		_t = randf() * 5.0

	func _process(delta: float) -> void:
		_t += delta
		_idle_acc += delta
		# previews animate at 12 frames a second: plenty for drifting particles in a small
		# thumbnail, and a list of them costs little
		if _idle_acc >= 0.083 and UIKit.on_screen(self):
			_idle_acc = 0.0
			queue_redraw()

	func _draw() -> void:
		var k := minf(size.x, size.y) / V
		var origin := (size - Vector2(V, V) * k) / 2.0
		draw_set_transform(origin, 0.0, Vector2(k, k))
		var th := MachineThemes.colors(id, _t)
		if MachineThemes.themed(id):
			MachineThemes.draw_scene(self, Rect2(0, 0, V, V), id, _t, 0.35)
		else:
			draw_rect(Rect2(0, 0, V, V), Color(0.06, 0.07, 0.09))
		var board := Rect2(46, 58, 208, 140)
		draw_set_transform(origin + board.position * k, 0.0, Vector2(k, k))
		if MachineThemes.themed(id):
			MachineThemes.draw_board(self, board.size, id, _t, Color(th["edge"], 0.65), Color(th["edge"], 0.18))
		else:
			UIKit.draw_box(self, Rect2(Vector2.ZERO, board.size), th["body"], 22, th["edge"], 3, Color(th["edge"], 0.3), 10)
		var cw := (board.size.x - 24.0 - 8.0 * 2) / 3.0
		var chh := (board.size.y - 24.0 - 8.0) / 2.0
		var slot := MachineThemes.slot_box(id, _t)
		for i in 6:
			var r := Rect2(12 + (i % 3) * (cw + 8), 12 + int(i / 3.0) * (chh + 8), cw, chh)
			draw_style_box(slot, r)
			BadgeArt.draw_icon(self, SYMS[i], r.get_center(), 18.0, Color(th["light"], 0.95) if i % 2 == 0 else Color(th["edge"], 0.95))
		if MachineThemes.themed(id):
			MachineThemes.draw_marquee(self, board.size, id, _t, Color.TRANSPARENT)
		draw_set_transform(origin, 0.0, Vector2(k, k))
		var sc := Vector2(V / 2.0, 252)
		if MachineThemes.themed(id):
			MachineThemes.draw_spin(self, sc, 34.0, id, _t, 0.5 + 0.5 * sin(_t * 3.2), false)
		else:
			UIKit.disc(self, sc, 34.0, th["edge"])
			draw_arc(sc, 30.0, 0, TAU, 40, Color(1, 1, 1, 0.55), 2.5, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
