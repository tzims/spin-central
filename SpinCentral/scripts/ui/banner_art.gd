class_name BannerArt
extends Control
## A player's banner, as friends and club mates see it: a background (Economy.BANNERS), their
## initial with a level ring, name, club tag and up to three pinned achievement badges.
## Small banners in lists are drawn once; the big one on the profile page gently animates.

var data := {} ## name, level, banner {bg, badges}, club {tag} or null
var animated := false
var compact := false
var _t := 0.0
var _idle := 0.0
var _badges: HBoxContainer
var _name: Label
var _sub: Label


## The player's own banner (or a preview of a different background / badges).
static func mine(bg: String = "", badges: Variant = null) -> Dictionary:
	var p := GameState.profile
	var b: Dictionary = p.get("banner", {"bg": "night", "badges": []}).duplicate(true)
	if bg != "":
		b["bg"] = bg
	if badges != null:
		b["badges"] = badges
	var cl := GameState.club()
	return {"name": p.get("name", "Player"), "level": GameState.level, "banner": b, "club": {"tag": cl["tag"], "name": cl["name"]} if cl["id"] != "" else null}


func _init(p_data: Dictionary = {}, p_compact: bool = false, p_animated: bool = false) -> void:
	data = p_data
	compact = p_compact
	animated = p_animated and not GameState.reduce_motion()
	custom_minimum_size = Vector2(0, 112 if compact else 200)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	var pad := 16 if compact else 26
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, pad)
	add_child(m)
	var h := HBoxContainer.new()
	h.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 14 if compact else 20)
	m.add_child(h)
	var swatch: bool = data.get("swatch", false) # background picker: just the background and its name
	var av := Control.new()
	av.visible = not swatch
	av.custom_minimum_size = Vector2.ONE * (76.0 if compact else 132.0)
	av.mouse_filter = MOUSE_FILTER_IGNORE
	av.draw.connect(_draw_avatar.bind(av))
	h.add_child(av)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(v)
	_name = UIKit.label("", 30 if compact else 42, UIKit.TEXT, 900)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.clip_text = true
	_name.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_name.add_theme_constant_override("shadow_offset_y", 2)
	v.add_child(_name)
	if swatch:
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub = UIKit.label("", 19 if compact else 24, Color(1, 1, 1, 0.85), 800)
	_sub.visible = not swatch
	_sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_sub.add_theme_constant_override("shadow_offset_y", 2)
	v.add_child(_sub)
	_badges = HBoxContainer.new()
	_badges.alignment = BoxContainer.ALIGNMENT_END
	_badges.add_theme_constant_override("separation", 6 if compact else 10)
	_badges.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(_badges)
	refresh(data)
	set_process(animated)


func refresh(p_data: Dictionary) -> void:
	data = p_data
	if not _name:
		return
	_name.text = String(data.get("name", "Player"))
	var club: Variant = data.get("club")
	var sub := "Level %d" % int(data.get("level", 1))
	if typeof(club) == TYPE_DICTIONARY and String(club.get("tag", "")) != "":
		sub += "  ·  [%s]" % club["tag"]
	_sub.text = sub
	for ch in _badges.get_children():
		ch.queue_free()
	var badges: Array = data.get("banner", {}).get("badges", [])
	for id in badges:
		if not Economy.achievement(String(id)).is_empty():
			_badges.add_child(BadgeArt.new(String(id), 58.0 if compact else 92.0))
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_idle += delta
	if _idle >= UIKit.IDLE_STEP and UIKit.on_screen(self):
		_idle = 0.0
		queue_redraw()


# ---------------------------------------------------------------- drawing

## Per-background colours: top-left, bottom-right, edge, accent.
const LOOKS := {
	"night": [Color("1a2140"), Color("070912"), Color("8fa6ff"), Color("ffffff")],
	"volt": [Color("0f3a8a"), Color("05122e"), Color("2ee6cf"), Color("2ee6cf")],
	"magma": [Color("7a1d0b"), Color("1c0603"), Color("ff7a1a"), Color("ffb347")],
	"aurora": [Color("0c3b3a"), Color("1a0b33"), Color("6bffb8"), Color("b77bff")],
	"galaxy": [Color("2a0f4f"), Color("06030f"), Color("c08bff"), Color("ffffff")],
	"royal": [Color("3b1466"), Color("12051f"), Color("ffcc4d"), Color("ffcc4d")],
	"inferno": [Color("a3260c"), Color("240402"), Color("ffcc4d"), Color("ff6a1a")],
	"grandmaster": [Color("1d1a12"), Color("050403"), Color("ffd75e"), Color("ffd75e")],
	"crest": [Color("123b5c"), Color("061320"), Color("7fd2ff"), Color("ffffff")],
	"champion": [Color("4a4f5c"), Color("12141a"), Color("ffe27a"), Color("e6edf7")],
	"legend": [Color("2b0f3d"), Color("0a0515"), Color("ffffff"), Color("ffffff")],
}


func _draw() -> void:
	var bg := String(data.get("banner", {}).get("bg", "night"))
	var look: Array = LOOKS.get(bg, LOOKS["night"])
	var r := Rect2(Vector2.ZERO, size)
	var rad := 22.0 if compact else 30.0
	var pts := _rounded(r, rad)
	var cols := PackedColorArray()
	var ca: Color = look[0]
	var cb: Color = look[1]
	for p in pts:
		var k := clampf((p.x / maxf(size.x, 1.0)) * 0.45 + (p.y / maxf(size.y, 1.0)) * 0.55, 0.0, 1.0)
		cols.append(ca.lerp(cb, k))
	draw_polygon(pts, cols)
	_decor(bg, r.grow(-rad * 0.4), look)
	var edge: Color = look[2]
	if bg == "legend":
		edge = Color.from_hsv(fposmod(_t * 0.1, 1.0), 0.55, 1.0)
	pts.append(pts[0])
	draw_polyline(pts, Color(edge, 0.85), 3.0 if compact else 4.0, true)


func _rounded(r: Rect2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]
	for k in 4:
		for s in 7:
			var ang := PI + k * PI / 2.0 + s * (PI / 2.0) / 6.0
			pts.append(corners[k] + Vector2(cos(ang), sin(ang)) * rad)
	return pts


func _decor(bg: String, r: Rect2, look: Array) -> void:
	var acc: Color = look[3]
	var t := _t
	match bg:
		"night", "galaxy":
			for k in 34:
				var h := (k * 7919) % 1000 / 1000.0
				var h2 := (k * 104729) % 1000 / 1000.0
				var tw := 0.5 + 0.5 * sin(t * 1.5 + k)
				UIKit.disc(self, r.position + Vector2(h * r.size.x, h2 * r.size.y), 1.2 + 1.6 * h2, Color(acc, 0.25 + 0.4 * tw))
			if bg == "galaxy":
				for k in 60:
					var ang := k * 0.35 + t * 0.15
					var rr := 6.0 + k * 1.7
					UIKit.disc(self, Vector2(r.end.x - r.size.y * 0.55, r.get_center().y) + Vector2(cos(ang), sin(ang) * 0.5) * rr, 2.2, Color(Color("d9b8ff"), 0.55 - k * 0.008))
		"volt", "crest":
			for k in 7:
				var x := r.position.x + fposmod(k * r.size.x / 6.0 + t * 30.0, r.size.x + 80.0) - 40.0
				var col := Color(acc, 0.1 + 0.05 * (k % 3))
				UIKit.poly(self, PackedVector2Array([Vector2(x, r.position.y), Vector2(x + 26, r.position.y), Vector2(x - 34, r.end.y), Vector2(x - 60, r.end.y)]), col)
			if bg == "volt":
				UIKit.poly(self, SymbolArt.bolt_points(r.size.y * 0.42, Vector2(r.end.x - r.size.y * 0.5, r.get_center().y)), Color(acc, 0.16))
		"magma", "inferno":
			for k in 12:
				var h := (k * 7919) % 1000 / 1000.0
				var y := r.end.y - fposmod(t * (14.0 + 10.0 * h) + h * 200.0, r.size.y + 30.0)
				UIKit.disc(self, Vector2(r.position.x + h * r.size.x, y), 6.0 + 14.0 * h, Color(acc, 0.12 + 0.1 * h))
			if bg == "inferno":
				for k in 9:
					var x := r.position.x + r.size.x * (k + 0.5) / 9.0
					var hgt := r.size.y * (0.35 + 0.15 * sin(t * 3.0 + k * 1.7))
					UIKit.poly(self, PackedVector2Array([Vector2(x - 26, r.end.y), Vector2(x, r.end.y - hgt), Vector2(x + 26, r.end.y)]), Color(acc, 0.22))
		"aurora":
			for band in 3:
				var pts := PackedVector2Array()
				var col: Color = acc if band % 2 == 0 else Color(look[2])
				for s in 25:
					var x := r.position.x + r.size.x * s / 24.0
					pts.append(Vector2(x, r.position.y + r.size.y * (0.3 + band * 0.18) + sin(s * 0.5 + t * 0.8 + band) * 14.0))
				for s in 25:
					var x := r.end.x - r.size.x * s / 24.0
					pts.append(Vector2(x, r.position.y + r.size.y * (0.42 + band * 0.18) + sin((24 - s) * 0.5 + t * 0.8 + band) * 14.0))
				draw_colored_polygon(pts, Color(col, 0.13))
		"royal", "champion":
			var step := 44.0
			for gx in int(r.size.x / step) + 1:
				for gy in int(r.size.y / step) + 1:
					var c := r.position + Vector2(gx * step + (step * 0.5 if gy % 2 else 0.0), gy * step)
					if r.has_point(c):
						UIKit.poly(self, PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0)]), Color(acc, 0.1))
		"grandmaster":
			var c := Vector2(r.end.x - r.size.y * 0.6, r.get_center().y)
			for k in 14:
				var ang := k * TAU / 14.0 + t * 0.1
				UIKit.poly(self, PackedVector2Array([c, c + Vector2(cos(ang - 0.08), sin(ang - 0.08)) * r.size.x, c + Vector2(cos(ang + 0.08), sin(ang + 0.08)) * r.size.x]), Color(acc, 0.06))
			BadgeArt.draw_icon(self, "crown", c, r.size.y * 0.28, Color(acc, 0.22))
		"legend":
			for k in 8:
				var col := Color.from_hsv(fposmod(t * 0.1 + k / 8.0, 1.0), 0.6, 1.0, 0.14)
				var x := r.position.x + r.size.x * k / 8.0
				UIKit.poly(self, PackedVector2Array([Vector2(x, r.position.y), Vector2(x + r.size.x / 8.0, r.position.y), Vector2(x + r.size.x / 8.0 - 40, r.end.y), Vector2(x - 40, r.end.y)]), col)
	if bg == "crest":
		BadgeArt.draw_icon(self, "shield", Vector2(r.end.x - r.size.y * 0.5, r.get_center().y), r.size.y * 0.36, Color(acc, 0.14))
	if bg == "champion":
		BadgeArt.draw_icon(self, "trophy", Vector2(r.end.x - r.size.y * 0.5, r.get_center().y), r.size.y * 0.36, Color(look[2], 0.16))


func _draw_avatar(av: Control) -> void:
	var c := av.size / 2.0
	var rr := minf(av.size.x, av.size.y) / 2.0
	var bg := String(data.get("banner", {}).get("bg", "night"))
	var look: Array = LOOKS.get(bg, LOOKS["night"])
	UIKit.disc(av, c, rr, Color(0, 0, 0, 0.45))
	UIKit.disc(av, c, rr * 0.84, Color(look[0]).lightened(0.15))
	# level ring: how far through the current level (only for the player's own banner)
	av.draw_arc(c, rr * 0.92, 0, TAU, 48, Color(1, 1, 1, 0.18), rr * 0.1, true)
	av.draw_arc(c, rr * 0.92, -PI / 2.0, -PI / 2.0 + TAU * clampf(float(data.get("ring", 1.0)), 0.0, 1.0), 48, Color(look[2]), rr * 0.1, true)
	var n := String(data.get("name", "?"))
	UIKit.draw_text_centered(av, n.left(1).to_upper(), c, int(rr * 0.95), Color.WHITE)
	# level chip
	var chip := Rect2(c + Vector2(-rr * 0.62, rr * 0.58), Vector2(rr * 1.24, rr * 0.48))
	av.draw_style_box(UIKit.box(UIKit.BG_DEEP, 999, Color(look[2]), 2), chip)
	UIKit.draw_text_centered(av, str(int(data.get("level", 1))), chip.get_center(), int(rr * 0.32), Color.WHITE)
