class_name MachineThemes
extends RefCounted
## Colours for the machine styles players buy with coins (Economy.COSMETICS has prices and levels).
## A style colours the machine's frame, its glow, the running marquee lights and the reel slots.

const THEMES := {
	"teal": {"edge": Color("2ee6cf"), "light": Color("2ee6cf"), "body": Color(0.10, 0.11, 0.14, 0.78), "slot": Color(0.03, 0.035, 0.05, 0.55)},
	"crimson": {"edge": Color("ff4d6a"), "light": Color("ff8a5c"), "body": Color(0.16, 0.06, 0.08, 0.82), "slot": Color(0.07, 0.02, 0.03, 0.6)},
	"emerald": {"edge": Color("3ee59f"), "light": Color("b6ff6a"), "body": Color(0.05, 0.13, 0.10, 0.82), "slot": Color(0.02, 0.06, 0.04, 0.6)},
	"violet": {"edge": Color("b18cff"), "light": Color("e08cff"), "body": Color(0.10, 0.07, 0.17, 0.82), "slot": Color(0.04, 0.03, 0.08, 0.6)},
	"gold": {"edge": Color("ffcc4d"), "light": Color("fff1b0"), "body": Color(0.15, 0.12, 0.05, 0.84), "slot": Color(0.06, 0.05, 0.02, 0.6)},
	"rose": {"edge": Color("ff9ecb"), "light": Color("ffd0e6"), "body": Color(0.17, 0.09, 0.13, 0.82), "slot": Color(0.07, 0.03, 0.05, 0.6)},
	"arctic": {"edge": Color("bfefff"), "light": Color("ffffff"), "body": Color(0.10, 0.14, 0.18, 0.82), "slot": Color(0.04, 0.06, 0.09, 0.6)},
	"obsidian": {"edge": Color("6b7385"), "light": Color("ff6b3d"), "body": Color(0.03, 0.03, 0.04, 0.92), "slot": Color(0.0, 0.0, 0.0, 0.7)},
	"prismatic": {"edge": Color.WHITE, "light": Color.WHITE, "body": Color(0.09, 0.09, 0.13, 0.82), "slot": Color(0.03, 0.03, 0.05, 0.55), "rainbow": true},
	# club-only styles (Economy.COSMETICS club_rank): earned by a club's rank, never bought
	"club_ember": {"edge": Color("ff7a1a"), "light": Color("ffd36b"), "body": Color(0.17, 0.08, 0.03, 0.86), "slot": Color(0.07, 0.03, 0.01, 0.62), "pulse": Color("ff3d1f")},
	"club_frost": {"edge": Color("7fe7ff"), "light": Color("e6fbff"), "body": Color(0.06, 0.12, 0.19, 0.86), "slot": Color(0.02, 0.05, 0.09, 0.62), "pulse": Color("3d8bff")},
	"club_legend": {"edge": Color("ffd75e"), "light": Color("ffffff"), "body": Color(0.08, 0.05, 0.14, 0.88), "slot": Color(0.03, 0.02, 0.06, 0.64), "pulse": Color("b06bff")},
}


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


static func swatch(id: String, px: float = 88.0) -> Control:
	var c := Swatch.new()
	c.id = id
	c.custom_minimum_size = Vector2(px, px)
	return c


## Small preview of a style: a frame with three reel slots and lights.
class Swatch:
	extends Control
	var id := "teal"
	var _t := 0.0
	var _idle_acc := 0.0

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		_idle_acc += delta
		if _idle_acc >= UIKit.IDLE_STEP and UIKit.on_screen(self):
			_idle_acc = 0.0
			queue_redraw()

	func _draw() -> void:
		var d := MachineThemes.colors(id, _t)
		var r := Rect2(Vector2.ZERO, size).grow(-4)
		draw_style_box(UIKit.box(d["body"], 16, d["edge"], 3, Color(d["edge"], 0.3), 10), r)
		var w := (r.size.x - 24.0) / 3.0
		for k in 3:
			draw_style_box(UIKit.box(d["slot"], 6), Rect2(r.position + Vector2(8 + k * (w + 4), 12), Vector2(w, r.size.y - 24)))
		for k in 6:
			var x := r.position.x + 8 + fposmod(_t * 30.0 + k * r.size.x / 6.0, r.size.x - 16)
			UIKit.disc(self, Vector2(x, r.position.y + 5), 2.5, MachineThemes.colors(id, _t, k * 0.08)["light"])
