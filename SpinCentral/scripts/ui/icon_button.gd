class_name IconButton
extends BaseButton
## Round button with a drawn icon: "menu", "plus", "minus", "back", "close", "info".

var kind := "menu"
var accent := UIKit.PURPLE


func _init(p_kind: String = "menu", px: float = 64.0, p_accent: Color = UIKit.PURPLE) -> void:
	kind = p_kind
	accent = p_accent
	custom_minimum_size = Vector2(px, px)
	focus_mode = FOCUS_NONE


func _ready() -> void:
	UIKit.press_feedback(self)
	for s in ["mouse_entered", "mouse_exited", "button_down", "button_up"]:
		connect(s, queue_redraw)


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	var a := 0.35 if disabled else 1.0
	UIKit.disc(self, c, r, Color(UIKit.PANEL_HI if is_hovered() else UIKit.PANEL, a))
	draw_arc(c, r - 1.5, 0, TAU, 40, Color(accent, 0.8 * a), 2.5, true)
	var col := Color(UIKit.TEXT, a)
	var s := r * 0.42
	var w := maxf(3.0, r * 0.11)
	match kind:
		"menu":
			for k in [-1, 0, 1]:
				draw_line(c + Vector2(-s, k * s * 0.6), c + Vector2(s, k * s * 0.6), col, w, true)
		"plus":
			draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), col, w, true)
			draw_line(c + Vector2(0, -s), c + Vector2(0, s), col, w, true)
		"minus":
			draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), col, w, true)
		"back":
			draw_polyline(PackedVector2Array([c + Vector2(s * 0.35, -s), c + Vector2(-s * 0.55, 0), c + Vector2(s * 0.35, s)]), col, w, true)
		"close":
			draw_line(c + Vector2(-s, -s) * 0.8, c + Vector2(s, s) * 0.8, col, w, true)
			draw_line(c + Vector2(-s, s) * 0.8, c + Vector2(s, -s) * 0.8, col, w, true)
		"palette":
			# four paint dots in a ring: machine styles
			var dots := [UIKit.CYAN, Color("ff5470"), UIKit.GOLD, Color("b18cff")]
			for k in 4:
				var ang := -PI * 0.75 + k * PI * 0.5
				UIKit.disc(self, c + Vector2(cos(ang), sin(ang)) * s * 0.62, s * 0.34, Color(dots[k], a))
		"play":
			UIKit.poly(self, PackedVector2Array([c + Vector2(-s * 0.45, -s * 0.75), c + Vector2(s * 0.8, 0), c + Vector2(-s * 0.45, s * 0.75)]), col)
		"info":
			UIKit.disc(self, c + Vector2(0, -s * 0.75), w * 0.75, col)
			draw_line(c + Vector2(0, -s * 0.15), c + Vector2(0, s), col, w, true)
