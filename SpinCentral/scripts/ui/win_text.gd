class_name WinText
extends Control
## Slot-style win lettering in Bungee: heavy letters with a two-tone metallic fill (bright top, darker
## lower half with a reflected strip), a thick dark outline and a drop shadow. Letters bounce
## in one at a time, then ride a gentle wave while a shine sweeps across them.

const STYLES := {
	"gold": [Color("fffbe0"), Color("ffd84d"), Color("f08a12"), Color("ffd264"), Color("3a1800")],
	"electric": [Color("f2ffff"), Color("6ff3ff"), Color("1f6dff"), Color("8fdcff"), Color("051a3a")],
	"fire": [Color("fffbe6"), Color("ffcf3a"), Color("ff4a1c"), Color("ff9b3d"), Color("3a0600")],
	"platinum": [Color("ffffff"), Color("e4ecf7"), Color("8c9bb3"), Color("dfe7f5"), Color("141a26")],
	"white": [Color("ffffff"), Color("ffffff"), Color("c9d4e6"), Color("eef3fb"), Color("0b0f18")],
}

const SHADER := """
shader_type canvas_item;
// Metallic fill for the letter body only; the outline and shadow keep their own colour.
uniform vec4 c_top : source_color;
uniform vec4 c_mid : source_color;
uniform vec4 c_low : source_color;
uniform vec4 c_bot : source_color;
uniform float y0 = 0.0;
uniform float y1 = 100.0;
varying float ly;
void vertex() { ly = VERTEX.y; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec4 base = COLOR;
	if (base.r + base.g + base.b > 1.5) {
		float k = clamp((ly - y0) / max(1.0, y1 - y0), 0.0, 1.0);
		vec3 g;
		if (k < 0.5) g = mix(c_top.rgb, c_mid.rgb, k / 0.5);
		else g = mix(c_low.rgb, c_bot.rgb, (k - 0.5) / 0.5);
		COLOR = vec4(g * base.rgb, base.a * t.a);
	} else {
		COLOR = base * t;
	}
}
"""

static var _shader: Shader
static var _materials := {}

var text := ""
var font_size := 96
var style := "gold"
var wave := true
## Text wider than this shrinks to fit (the phone screen is 720 wide).
var max_width := 660.0
var _base_size := 96
var _letters: Array[Label] = []
var _holders: Array[Control] = []
var _box: HBoxContainer
var _t := 0.0


func _init(p_size: int = 96, p_style: String = "gold") -> void:
	font_size = p_size
	_base_size = p_size
	style = p_style
	mouse_filter = MOUSE_FILTER_IGNORE
	_box = HBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 0)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_box)


static func material_for(p_style: String, p_size: int) -> ShaderMaterial:
	var key := "%s_%d" % [p_style, p_size]
	if _materials.has(key):
		return _materials[key]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	var c: Array = STYLES.get(p_style, STYLES["gold"])
	m.set_shader_parameter("c_top", c[0])
	m.set_shader_parameter("c_mid", c[1])
	m.set_shader_parameter("c_low", c[2])
	m.set_shader_parameter("c_bot", c[3])
	# The gradient spans the capital letters: from cap height down to the baseline.
	var asc := UIKit.display_font().get_ascent(p_size)
	m.set_shader_parameter("y0", asc - p_size * 0.74)
	m.set_shader_parameter("y1", asc + p_size * 0.02)
	_materials[key] = m
	return m


## Changes the words. `pop` bounces the letters in one by one.
func set_text(t: String, pop: bool = true) -> void:
	var same_shape := t.length() == text.length() and not pop
	text = t
	if same_shape:
		for i in t.length():
			_letters[i].text = t[i]
		return
	for h in _holders:
		h.queue_free()
	_letters.clear()
	_holders.clear()
	var full := UIKit.display_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, _base_size).x
	font_size = _base_size if full <= max_width else int(_base_size * max_width / full)
	var c: Array = STYLES.get(style, STYLES["gold"])
	var mat := material_for(style, font_size)
	for i in t.length():
		var l := Label.new()
		l.text = t[i]
		l.add_theme_font_override("font", UIKit.display_font())
		l.add_theme_font_size_override("font_size", font_size)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", c[4])
		l.add_theme_constant_override("outline_size", maxi(6, int(font_size * 0.17)))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", maxi(3, int(font_size * 0.07)))
		l.add_theme_constant_override("shadow_outline_size", maxi(6, int(font_size * 0.17)))
		l.material = mat
		l.mouse_filter = MOUSE_FILTER_IGNORE
		var h := Control.new()
		h.mouse_filter = MOUSE_FILTER_IGNORE
		# Measure with the font itself (a label's own size isn't known until it's on screen).
		var fnt := UIKit.display_font()
		var ms := Vector2(fnt.get_string_size(t[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, fnt.get_height(font_size))
		# letters overlap a little, like stacked sign lettering
		h.custom_minimum_size = Vector2(maxf(ms.x - font_size * 0.03, font_size * 0.22), ms.y)
		h.add_child(l)
		l.position = Vector2(-font_size * 0.015, 0)
		l.size = ms
		l.pivot_offset = ms / 2.0
		_box.add_child(h)
		_letters.append(l)
		_holders.append(h)
		if pop:
			l.scale = Vector2.ZERO
			l.rotation = -0.35
			var tw := l.create_tween().set_parallel()
			tw.tween_property(l, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(i * 0.045)
			tw.tween_property(l, "rotation", 0.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(i * 0.045)
	var w := 0.0
	var hh := 0.0
	for h in _holders:
		w += h.custom_minimum_size.x
		hh = maxf(hh, h.custom_minimum_size.y)
	custom_minimum_size = Vector2(w, hh)


func set_style(p_style: String) -> void:
	if p_style == style:
		return
	style = p_style
	set_text(text, true)


## A quick swell, e.g. when the count finishes.
func punch(amount: float = 1.25) -> void:
	pivot_offset = size / 2.0
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(amount, amount), 0.1)
	tw.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _letters.is_empty() or not is_visible_in_tree():
		return
	_t += delta
	var n := _letters.size()
	var sweep := fmod(_t * 0.9, 1.6) * (n + 4) - 2.0 # shine position, in letters
	for i in n:
		var l := _letters[i]
		if wave:
			l.position.y = sin(_t * 5.0 - i * 0.55) * font_size * 0.045
		var glow := clampf(1.0 - absf(i - sweep) / 1.6, 0.0, 1.0)
		var b := 1.0 + glow * 0.45
		l.modulate = Color(b, b, b)
