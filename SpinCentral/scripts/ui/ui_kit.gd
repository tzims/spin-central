class_name UIKit
extends RefCounted
## Spin Central look and feel: palette, fonts and small widget factories.
## Style: dark charcoal, frosted-glass cards with soft white edges, electric blue and teal accents.
##
## Colour roles (names kept from the first design so every screen restyles at once):
##   PINK   = primary action (electric blue)     CYAN = secondary accent (teal)
##   PURPLE = soft cool white for edges/frames   BLUE = lighter electric blue
##   GOLD   = coins and big wins                 MINT = success / claimable

const BG_DEEP := Color("0d0f13")
const PANEL := Color(0.15, 0.16, 0.19, 0.62) ## frosted glass fill
const PANEL_HI := Color(0.22, 0.24, 0.28, 0.92)
const SLOT := Color(0.03, 0.035, 0.05, 0.55) ## recessed glass
const GLASS_EDGE := Color(1, 1, 1, 0.13)
const PURPLE := Color("c9d4f2")
const BLUE := Color("5b9bff")
const CYAN := Color("2ee6cf")
const PINK := Color("2f7bff")
const GOLD := Color("ffcc4d")
const MINT := Color("3ee59f")
const TEXT := Color("f1f4f9")
const TEXT_DIM := Color("b6c0cf") ## secondary text: bright enough to read at small sizes

const GLASS_SHADER := """
shader_type canvas_item;
// Frosted glass: blurs what is behind the card and tints it with the card's own colour.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur = 3.2;
void fragment() {
	vec3 behind = textureLod(screen_tex, SCREEN_UV, blur).rgb;
	vec3 col = mix(behind * 1.08, COLOR.rgb, COLOR.a);
	COLOR = vec4(col, clamp(COLOR.a * 10.0, 0.0, 1.0));
}
"""

static var _fonts := {}
static var _glass_material: ShaderMaterial
static var _outfit: FontFile


static func font(weight: int = 700) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["SF Pro Display", "Helvetica Neue", "Segoe UI", "Arial"])
	fallback.font_weight = weight
	if _outfit == null and ResourceLoader.exists("res://fonts/Outfit.ttf"):
		_outfit = load("res://fonts/Outfit.ttf")
	if _outfit == null:
		_fonts[weight] = fallback
		return fallback
	var f := FontVariation.new()
	f.base_font = _outfit
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): clampi(weight, 100, 900)}
	f.fallbacks = [fallback] # for ✓, × and other symbols Outfit doesn't have
	_fonts[weight] = f
	return f


static var _display: Font


## Bungee: chunky sign lettering for wins (SIL Open Font License, see fonts/Bungee-OFL.txt).
static func display_font() -> Font:
	if _display == null:
		if ResourceLoader.exists("res://fonts/Bungee-Regular.ttf"):
			var f := FontVariation.new()
			f.base_font = load("res://fonts/Bungee-Regular.ttf")
			f.fallbacks = [font(900)]
			_display = f
		else:
			_display = font(900)
	return _display


static func glass_material() -> ShaderMaterial:
	if _glass_material == null:
		_glass_material = ShaderMaterial.new()
		_glass_material.shader = Shader.new()
		_glass_material.shader.code = GLASS_SHADER
	return _glass_material


## Idle decoration (symbol shimmer, marquee lights, previews) redraws about 30 times a second;
## anything moving fast (spins, wins, flashes) still redraws every frame.
const IDLE_STEP := 1.0 / 30.0 - 0.002


## True while `ci` is on screen: animations that can't be seen skip their redraw.
static func on_screen(ci: Control) -> bool:
	return ci.is_visible_in_tree() and ci.get_global_rect().intersects(ci.get_viewport_rect())


## ---- Fast discs. A filled circle drawn as one tinted, smooth-edged image instead of a
## many-sided polygon: about a tenth of the cost, it batches with other discs, and its
## edge is anti-aliased. Every symbol, glow and spark uses this.
const DISC_SIZES := [8, 16, 32, 64, 128, 256]
static var _discs: Array[ImageTexture] = []


static func _disc_texture(px: float) -> ImageTexture:
	if _discs.is_empty():
		var big := Image.create(256, 256, false, Image.FORMAT_LA8)
		for y in 256:
			for x in 256:
				var d := Vector2(x + 0.5 - 128.0, y + 0.5 - 128.0).length()
				big.set_pixel(x, y, Color(1, 1, 1, clampf(127.0 - d, 0.0, 1.0)))
		for s in DISC_SIZES:
			var img := big.duplicate() as Image
			if s < 256:
				img.resize(s, s, Image.INTERPOLATE_LANCZOS)
			_discs.append(ImageTexture.create_from_image(img))
	for k in DISC_SIZES.size():
		if DISC_SIZES[k] >= px:
			return _discs[k]
	return _discs[_discs.size() - 1]


## Draws a filled circle on `ci` (inside its _draw). Works with draw_set_transform.
static func disc(ci: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.05 or color.a <= 0.002:
		return
	# Picked at about twice the drawn size so it stays crisp on a phone's high-density screen.
	ci.draw_texture_rect(_disc_texture(radius * 4.0), Rect2(center.x - radius, center.y - radius, radius * 2.0, radius * 2.0), false, color)


## Draws a filled polygon. Triangles and four-sided shapes (gem facets, sparkles, bands) go
## straight to the GPU as one primitive, about 12x cheaper than draw_colored_polygon, which
## has to triangulate. Bigger shapes still use draw_colored_polygon.
static func poly(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	var n := pts.size()
	if n < 3 or color.a <= 0.002:
		return
	if n > 4:
		ci.draw_colored_polygon(pts, color)
		return
	var cols := PackedColorArray()
	cols.resize(n)
	cols.fill(color)
	ci.draw_primitive(_quad_order(pts), cols, PackedVector2Array())


## Same, with a colour per corner (shaded facets and flames).
static func poly_colors(ci: CanvasItem, pts: PackedVector2Array, colors: PackedColorArray) -> void:
	var n := pts.size()
	if n < 3:
		return
	if n > 4 or colors.size() != n:
		ci.draw_polygon(pts, colors)
		return
	if n == 4:
		var k := _reflex_corner(pts)
		if k == 1 or k == 3:
			pts = PackedVector2Array([pts[1], pts[2], pts[3], pts[0]])
			colors = PackedColorArray([colors[1], colors[2], colors[3], colors[0]])
	ci.draw_primitive(pts, colors, PackedVector2Array())


## A quad is drawn as triangles 0-1-2 and 0-2-3, which is only right when any inward-bent
## corner is 0 or 2, so shift the corners round if it's 1 or 3.
static func _quad_order(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() == 4:
		var k := _reflex_corner(pts)
		if k == 1 or k == 3:
			return PackedVector2Array([pts[1], pts[2], pts[3], pts[0]])
	return pts


static func _reflex_corner(pts: PackedVector2Array) -> int:
	var signs := []
	var pos := 0
	for k in 4:
		var a := pts[(k + 3) % 4]
		var b := pts[k]
		var c := pts[(k + 1) % 4]
		var z := (b - a).cross(c - b)
		signs.append(z)
		if z > 0.0:
			pos += 1
	if pos == 0 or pos == 4:
		return -1
	var want_pos := pos < 2 # the odd one out
	for k in 4:
		if (float(signs[k]) > 0.0) == want_pos:
			return k
	return -1


## Makes a control "lift" and glow a little when touched or hovered.
static func lift(c: Control, glow_color: Color = Color(1, 1, 1, 0.0)) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var up := func() -> void:
		c.pivot_offset = c.size / 2.0
		var tw := c.create_tween().set_parallel()
		tw.tween_property(c, "scale", Vector2(1.015, 1.015), 0.18).set_trans(Tween.TRANS_SINE)
		tw.tween_property(c, "modulate", Color(1.08, 1.08, 1.12), 0.18)
	var down := func() -> void:
		var tw := c.create_tween().set_parallel()
		tw.tween_property(c, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_SINE)
		tw.tween_property(c, "modulate", Color.WHITE, 0.25)
	c.mouse_entered.connect(up)
	c.mouse_exited.connect(down)
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventScreenTouch or e is InputEventMouseButton:
			if e.pressed:
				up.call()
			else:
				down.call())


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(600)
	t.default_font_size = 28
	# Drop-down pickers (date of birth) and their pop-up lists.
	var field := box(Color(0.2, 0.22, 0.26, 0.9), 16, Color(1, 1, 1, 0.16), 2, Color.TRANSPARENT, 0, 14.0)
	var field_hi := box(Color(0.24, 0.27, 0.32, 0.95), 16, Color(PINK, 0.8), 2, Color.TRANSPARENT, 0, 14.0)
	for st in ["normal", "disabled", "focus"]:
		t.set_stylebox(st, "OptionButton", field)
	for st in ["hover", "pressed", "hover_pressed"]:
		t.set_stylebox(st, "OptionButton", field_hi)
	t.set_color("font_color", "OptionButton", TEXT)
	t.set_color("font_hover_color", "OptionButton", TEXT)
	t.set_color("font_pressed_color", "OptionButton", TEXT)
	t.set_font("font", "OptionButton", font(700))
	t.set_font_size("font_size", "OptionButton", 30)
	t.set_stylebox("panel", "PopupMenu", box(Color("1b1e24"), 18, Color(1, 1, 1, 0.14), 2, Color.TRANSPARENT, 0, 10.0))
	t.set_stylebox("hover", "PopupMenu", box(Color(PINK, 0.35), 10))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_font("font", "PopupMenu", font(600))
	t.set_font_size("font_size", "PopupMenu", 32)
	t.set_constant("v_separation", "PopupMenu", 18)
	# Text boxes (phone number, codes).
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", field_hi)
	t.set_stylebox("read_only", "LineEdit", field)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(TEXT_DIM, 0.6))
	t.set_color("caret_color", "LineEdit", CYAN)
	t.set_font("font", "LineEdit", font(700))
	t.set_font_size("font_size", "LineEdit", 34)
	return t


static func label(text: String, size: int, color: Color = TEXT, weight: int = 700, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	# Small print needs weight to stay sharp on a phone: thin strokes turn grey and fuzzy.
	if size <= 19:
		weight = maxi(weight, 800)
	elif size <= 23:
		weight = maxi(weight, 700)
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Soft neon glow behind a label's text.
static func glow(l: Label, color: Color, strength: int = 14) -> Label:
	# kept tight so the letters stay sharp: a wide halo makes headings look out of focus
	l.add_theme_color_override("font_shadow_color", Color(color, 0.4))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", mini(strength, 8))
	return l


static func box(bg: Color, radius: int = 24, border: Color = Color.TRANSPARENT, border_w: int = 0, shadow: Color = Color.TRANSPARENT, shadow_size: int = 0, margin: float = -1.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	if border_w > 0:
		s.border_color = border
		s.set_border_width_all(border_w)
	if shadow_size > 0:
		s.shadow_color = shadow
		s.shadow_size = shadow_size
	if margin >= 0.0:
		s.set_content_margin_all(margin)
	return s


## Draws a rounded box straight away, like ci.draw_style_box(box(...), rect), but with one shared
## StyleBoxFlat instead of a new one each frame: a StyleBoxFlat turns into triangles the moment
## it's drawn, so it can be changed and reused for the next box. A see-through fill (a glow
## or an outline) skips drawing its middle.
static var _scratch: StyleBoxFlat


static func draw_box(ci: CanvasItem, rect: Rect2, bg: Color, radius: int = 24, border: Color = Color.TRANSPARENT, border_w: int = 0, shadow: Color = Color.TRANSPARENT, shadow_size: int = 0, _margin: float = -1.0) -> void:
	if _scratch == null:
		_scratch = StyleBoxFlat.new()
		_scratch.anti_aliasing = true
	var s := _scratch
	s.bg_color = bg
	s.draw_center = bg.a > 0.002
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_w if border_w > 0 and border.a > 0.002 else 0)
	s.shadow_color = shadow
	s.shadow_size = shadow_size if shadow.a > 0.002 else 0
	if not s.draw_center and s.border_width_left == 0 and s.shadow_size == 0:
		return
	ci.draw_style_box(s, rect)


## Frosted-glass card. `border` is softened towards white so every card shares the glass edge.
## `glow_color` marks a highlighted card with a brighter, slightly tinted edge.
static func panel(bg: Color = PANEL, radius: int = 28, border: Color = GLASS_EDGE, margin: float = 24.0, glow_color: Color = Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	var edge := Color(border.lerp(Color.WHITE, 0.45), clampf(border.a * 0.6, 0.1, 0.4))
	if glow_color.a > 0.0:
		edge = Color(glow_color.lerp(Color.WHITE, 0.25), 0.6)
	var fill := Color(bg.r, bg.g, bg.b, clampf(bg.a, 0.35, 0.85))
	p.add_theme_stylebox_override("panel", box(fill, radius, edge, 2, Color.TRANSPARENT, 0, margin))
	if glass:
		p.material = glass_material()
	return p


## Off while a machine screen builds: its panels sit over a board that redraws every frame, and
## the frosted glass would copy and blur the screen behind each of them every frame too.
static var glass := true


static func spacer(expand: bool = true, min_size: float = 0.0, vertical: bool = false) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if vertical:
		c.custom_minimum_size.y = min_size
		if expand:
			c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		c.custom_minimum_size.x = min_size
		if expand:
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## Rounded text button with neon border. `primary` gives the filled pink call-to-action style.
static func button(text: String, font_size: int = 28, primary: bool = false, accent: Color = PURPLE) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font(800))
	b.add_theme_font_size_override("font_size", font_size)
	var pad := Vector2(28, 14)
	# Crisp edges, no soft glows: a primary button is a solid pill with a darker lip along the
	# bottom so it reads as raised; a secondary one is a near-solid dark pill with a sharp outline.
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	var pressed: StyleBoxFlat
	if primary:
		normal = box(accent, 999, accent.darkened(0.42), 0)
		normal.border_width_bottom = 5
		hover = box(accent.lightened(0.08), 999, accent.darkened(0.42), 0)
		hover.border_width_bottom = 5
		pressed = box(accent.darkened(0.08), 999, accent.darkened(0.42), 0)
		pressed.border_width_bottom = 1
	else:
		var solid := Color(0.11, 0.125, 0.16, 0.94)
		normal = box(solid, 999, Color(accent, 0.95), 2)
		hover = box(solid.lightened(0.06), 999, accent, 2)
		pressed = box(solid.darkened(0.2), 999, accent, 2)
	var disabled := box(Color(0.12, 0.13, 0.16, 0.9), 999, Color(TEXT_DIM, 0.3), 2)
	for s in [normal, hover, pressed, disabled]:
		s.content_margin_left = pad.x
		s.content_margin_right = pad.x
		s.content_margin_top = pad.y
		s.content_margin_bottom = pad.y
	# the label sinks a little while held, so a press reads as a physical push
	pressed.content_margin_top = pad.y + 3
	pressed.content_margin_bottom = pad.y - 3
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# dark words on bright fills (gold, mint, ice), white on the rest, so labels always stand out
	var ink := BG_DEEP if primary and accent.get_luminance() > 0.5 else TEXT
	b.add_theme_color_override("font_color", ink)
	b.add_theme_color_override("font_hover_color", ink if ink == BG_DEEP else Color.WHITE)
	b.add_theme_color_override("font_pressed_color", ink if ink == BG_DEEP else Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(TEXT_DIM, 0.5))
	press_feedback(b)
	return b


## Squash on press + click sound. Works for any BaseButton.
static func press_feedback(b: BaseButton, sound: bool = true) -> void:
	b.resized.connect(func() -> void: b.pivot_offset = b.size / 2.0)
	b.button_down.connect(func() -> void:
		var tw := b.create_tween().set_parallel()
		tw.tween_property(b, "scale", Vector2(0.93, 0.93), 0.06)
		tw.tween_property(b, "self_modulate", Color(0.86, 0.86, 0.9), 0.06))
	b.button_up.connect(func() -> void:
		var tw := b.create_tween().set_parallel()
		tw.tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "self_modulate", Color.WHITE, 0.14))
	if sound:
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			GameState.haptic(8, 0.3))


static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## A win multiple stored as hundredths (1250 -> "12.5x").
static func fmt_x(x100: int) -> String:
	return ("%.2f" % (x100 / 100.0)).trim_suffix("0").trim_suffix("0").trim_suffix(".") + "x"


static func fmt_short(n: int) -> String:
	if n >= 1000000:
		return _trim("%.1f" % (n / 1000000.0)) + "M"
	if n >= 1000:
		return _trim("%.1f" % (n / 1000.0)) + "K"
	return str(n)


static func _trim(s: String) -> String:
	return s.trim_suffix(".0")


static func fmt_duration(sec: int) -> String:
	var h := sec / 3600
	var m := (sec % 3600) / 60
	if h >= 48:
		return "%dd %dh" % [h / 24, h % 24]
	if h > 0:
		return "%dh %02dm" % [h, m]
	return "%dm %02ds" % [m, sec % 60]


static func draw_text_centered(ci: CanvasItem, text: String, center: Vector2, size: int, color: Color, weight: int = 900) -> void:
	var f := font(weight)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var asc := f.get_ascent(size)
	var desc := f.get_descent(size)
	ci.draw_string(f, Vector2(center.x - w / 2.0, center.y + (asc - desc) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
