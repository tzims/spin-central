class_name SpinButton
extends BaseButton
## The big round SPIN button: an electric-blue to teal orb with a breathing glow.

var title := "SPIN"
var subtitle := ""
var accent := UIKit.PINK
var _t := 0.0


func _init(px: float = 210.0) -> void:
	custom_minimum_size = Vector2(px, px)
	focus_mode = FOCUS_NONE


func _ready() -> void:
	UIKit.press_feedback(self, false)


func set_texts(t: String, sub: String, col: Color = UIKit.PINK) -> void:
	title = t
	subtitle = sub
	accent = col
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0 - 10.0
	var pulse := 0.0 if disabled else 0.5 + 0.5 * sin(_t * 3.2)
	for k in 6:
		draw_circle(c, r + 2.0 + k * 3.0, Color(accent, (0.07 + 0.06 * pulse) * (6 - k) / 6.0))
	draw_circle(c, r, Color("10141b"))
	var steps := 10
	for k in steps:
		var t := float(k) / steps
		var col := accent.lerp(UIKit.CYAN, t * 0.75)
		if disabled:
			col = col.lerp(Color("2a2f38"), 0.75)
		draw_circle(c + Vector2(0, -r * 0.12 * t), (r - 10.0) * (1.0 - t * 0.45), col)
	draw_arc(c, r - 4.0, 0, TAU, 64, Color(1, 1, 1, 0.55), 3.0, true)
	draw_set_transform(c + Vector2(0, -r * 0.42), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, r * 0.62, Color(1, 1, 1, 0.13))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var text_col := Color(1, 1, 1, 0.5 if disabled else 1.0)
	if subtitle.is_empty():
		UIKit.draw_text_centered(self, title, c, int(r * 0.42), text_col)
	else:
		UIKit.draw_text_centered(self, title, c + Vector2(0, -r * 0.1), int(r * 0.38), text_col)
		UIKit.draw_text_centered(self, subtitle, c + Vector2(0, r * 0.32), int(r * 0.17), Color(text_col, 0.85), 700)
