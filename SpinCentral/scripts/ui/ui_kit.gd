class_name UIKit
extends RefCounted
## Spin Central look and feel: palette, fonts and small widget factories.

const BG_DEEP := Color("0a0614")
const PANEL := Color("170e2e")
const PANEL_HI := Color("241747")
const SLOT := Color("0e0820")
const PURPLE := Color("a04dff")
const BLUE := Color("3d8bff")
const CYAN := Color("35e8ff")
const PINK := Color("ff3fa4")
const GOLD := Color("ffd23f")
const MINT := Color("4dffb4")
const TEXT := Color("f4efff")
const TEXT_DIM := Color("a99cc9")

static var _fonts := {}


static func font(weight: int = 700) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["SF Pro Rounded", "SF Pro Display", "Helvetica Neue", "Segoe UI", "Arial"])
	f.font_weight = weight
	_fonts[weight] = f
	return f


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(600)
	t.default_font_size = 28
	return t


static func label(text: String, size: int, color: Color = TEXT, weight: int = 700, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Soft neon glow behind a label's text.
static func glow(l: Label, color: Color, strength: int = 14) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(color, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", strength)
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


static func panel(bg: Color = PANEL, radius: int = 28, border: Color = Color(PURPLE, 0.45), margin: float = 24.0, glow_color: Color = Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	var gs := 18 if glow_color.a > 0.0 else 0
	p.add_theme_stylebox_override("panel", box(bg, radius, border, 2, glow_color, gs, margin))
	return p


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
	var bg := accent if primary else PANEL
	var normal := box(bg, 999, Color(accent, 0.9), 0 if primary else 2, Color(accent, 0.45 if primary else 0.0), 16 if primary else 0)
	var hover := box(bg.lightened(0.08), 999, accent, 0 if primary else 2, Color(accent, 0.6), 20)
	var pressed := box(bg.darkened(0.15), 999, accent, 0 if primary else 2, Color(accent, 0.3), 10)
	var disabled := box(Color(PANEL, 0.6), 999, Color(TEXT_DIM, 0.25), 2)
	for s in [normal, hover, pressed, disabled]:
		s.content_margin_left = pad.x
		s.content_margin_right = pad.x
		s.content_margin_top = pad.y
		s.content_margin_bottom = pad.y
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(TEXT_DIM, 0.5))
	press_feedback(b)
	return b


## Squash on press + click sound. Works for any BaseButton.
static func press_feedback(b: BaseButton, sound: bool = true) -> void:
	b.resized.connect(func() -> void: b.pivot_offset = b.size / 2.0)
	b.button_down.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2(0.93, 0.93), 0.06))
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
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
	if h > 0:
		return "%dh %02dm" % [h, m]
	return "%dm %02ds" % [m, sec % 60]


static func draw_text_centered(ci: CanvasItem, text: String, center: Vector2, size: int, color: Color, weight: int = 900) -> void:
	var f := font(weight)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var asc := f.get_ascent(size)
	var desc := f.get_descent(size)
	ci.draw_string(f, Vector2(center.x - w / 2.0, center.y + (asc - desc) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
