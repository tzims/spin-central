class_name Glyph
extends Control
## Small drawn icons: "coin", "lock", "bolt".

var kind := "coin"
var accent := UIKit.GOLD


func _init(p_kind: String = "coin", px: float = 44.0, p_accent: Color = UIKit.GOLD) -> void:
	kind = p_kind
	accent = p_accent
	custom_minimum_size = Vector2(px, px)
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	match kind:
		"coin":
			draw_circle(c, r, Color(accent, 0.25))
			draw_circle(c, r * 0.9, accent)
			draw_circle(c, r * 0.72, accent.darkened(0.25))
			draw_arc(c, r * 0.72, 0, TAU, 32, accent.lightened(0.3), 1.5, true)
			draw_colored_polygon(SymbolArt.bolt_points(r * 0.5, c), accent.lightened(0.45))
		"lock":
			var body := Rect2(c.x - r * 0.62, c.y - r * 0.1, r * 1.24, r * 0.95)
			draw_arc(c + Vector2(0, -r * 0.12), r * 0.4, PI, TAU, 20, accent, r * 0.16, true)
			draw_style_box(UIKit.box(accent, int(r * 0.2)), body)
			draw_circle(body.get_center(), r * 0.14, UIKit.BG_DEEP)
		"bolt":
			draw_colored_polygon(SymbolArt.bolt_points(r * 0.95, c), accent)
