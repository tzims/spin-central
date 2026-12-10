class_name LockedPreview
extends Control
## A glimpse of a machine the player hasn't unlocked: its reels shown dim behind frosted glass,
## with a padlock in front. Machines already built show their real lobby preview; machines still
## to come show a teaser of their symbols, so players can see what they are working towards.

var machine: Dictionary
var big := false ## the larger version in the preview sheet
var _t := 0.0
var _idle_acc := 0.0
var _real: Control


func _init(m: Dictionary, p_big: bool = false) -> void:
	machine = m
	big = p_big
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	_t = randf() * 10.0
	_idle_acc = randf() * UIKit.IDLE_STEP
	if machine.get("playable", false):
		_real = MagmaPreview.new() if machine["id"] == MagmaMath.MACHINE_ID else MiniPreview.new()
		_real.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_real.modulate = Color(0.55, 0.55, 0.62, 0.9)
		_real.mouse_filter = MOUSE_FILTER_IGNORE
		_real.show_behind_parent = true
		add_child(_real)


func _process(delta: float) -> void:
	_t += delta
	_idle_acc += delta
	if _idle_acc >= UIKit.IDLE_STEP and UIKit.on_screen(self):
		_idle_acc = 0.0
		queue_redraw()


func _draw() -> void:
	var col: Color = machine["color"]
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIKit.box(Color(0.02, 0.03, 0.05, 0.6), 22, Color(col, 0.35), 2), r)
	if _real == null:
		_draw_teaser(r, col)
	# frosted glass: a cool wash with two slanted reflections drifting across
	draw_style_box(UIKit.box(Color(0.55, 0.65, 0.8, 0.12), 22), r)
	for k in 2:
		var x := fmod(_t * 28.0 + k * size.x * 0.55, size.x * 1.6) - size.x * 0.3
		var w := 46.0 if k == 0 else 22.0
		UIKit.poly(self, PackedVector2Array([Vector2(x, 0), Vector2(x + w, 0), Vector2(x + w - size.y * 0.5, size.y), Vector2(x - size.y * 0.5, size.y)]), Color(1, 1, 1, 0.05))
	_draw_lock(size / 2.0, (46.0 if big else 30.0), col)


## Silhouettes of the machine's symbols, glowing faintly in its colour.
func _draw_teaser(r: Rect2, col: Color) -> void:
	var cols := 5
	var rows := 3
	var pad := 10.0
	var cw := (r.size.x - pad * 2.0) / cols
	var ch := (r.size.y - pad * 2.0) / rows
	var kind := String(machine["id"])
	for c in cols:
		for row in rows:
			var center := Vector2(pad + cw * (c + 0.5), pad + ch * (row + 0.5))
			var s := minf(cw, ch) * 0.36
			var pulse := 0.5 + 0.5 * sin(_t * 1.6 + c * 0.9 + row * 1.7)
			var tint := col.lerp(Color.WHITE, 0.15 * pulse)
			tint.a = 0.32 + 0.18 * pulse
			draw_style_box(UIKit.box(Color(col, 0.05), 10, Color(col, 0.12), 1), Rect2(center - Vector2(cw, ch) * 0.46, Vector2(cw, ch) * 0.92))
			match kind:
				"prism_split":
					var hue := fmod(0.08 * (c + row) + _t * 0.05, 1.0)
					tint = Color.from_hsv(hue, 0.55, 1.0, tint.a)
					UIKit.poly(self, PackedVector2Array([center + Vector2(0, -s), center + Vector2(s * 0.9, s * 0.7), center + Vector2(-s * 0.9, s * 0.7)]), tint)
				"machine_4":
					UIKit.disc(self, center, s * 0.85, tint)
					UIKit.disc(self, center - Vector2(s, s) * 0.25, s * 0.25, Color(1, 1, 1, 0.25 * tint.a))
				_:
					var pts := PackedVector2Array()
					for i in 10:
						var rr := s if i % 2 == 0 else s * 0.45
						pts.append(center + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * rr)
					UIKit.poly(self, pts, tint)


func _draw_lock(c: Vector2, s: float, col: Color) -> void:
	var bob := sin(_t * 2.0) * 2.0
	c.y += bob
	UIKit.disc(self, c, s * 1.55, Color(0.01, 0.015, 0.03, 0.55))
	UIKit.disc(self, c, s * 1.55, Color(col, 0.08 + 0.05 * sin(_t * 3.0)))
	# shackle
	draw_arc(c + Vector2(0, -s * 0.25), s * 0.42, PI, TAU, 24, Color(0.85, 0.88, 0.95), s * 0.16, true)
	# body
	var body := Rect2(c + Vector2(-s * 0.62, -s * 0.28), Vector2(s * 1.24, s * 0.95))
	draw_style_box(UIKit.box(col.lerp(Color.WHITE, 0.25), int(s * 0.2), col.lerp(Color.WHITE, 0.6), 2, Color(col, 0.5), int(s * 0.4)), body)
	UIKit.disc(self, body.get_center() + Vector2(0, -s * 0.06), s * 0.13, Color(0.05, 0.06, 0.1))
	UIKit.poly(self, PackedVector2Array([body.get_center() + Vector2(-s * 0.06, 0), body.get_center() + Vector2(s * 0.06, 0), body.get_center() + Vector2(s * 0.04, s * 0.24), body.get_center() + Vector2(-s * 0.04, s * 0.24)]), Color(0.05, 0.06, 0.1))
