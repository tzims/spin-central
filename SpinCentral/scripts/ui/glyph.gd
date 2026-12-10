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
			UIKit.disc(self, c, r, Color(accent, 0.25))
			UIKit.disc(self, c, r * 0.9, accent)
			UIKit.disc(self, c, r * 0.72, accent.darkened(0.25))
			draw_arc(c, r * 0.72, 0, TAU, 32, accent.lightened(0.3), 1.5, true)
			UIKit.poly(self, SymbolArt.bolt_points(r * 0.5, c), accent.lightened(0.45))
		"lock":
			Glyph.draw_lock(self, c, r, accent)
		"bolt":
			UIKit.poly(self, SymbolArt.bolt_points(r * 0.95, c), accent)
		"trophy":
			# cup, handles, stem and base
			var cup := PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.8), c + Vector2(r * 0.62, -r * 0.8), c + Vector2(r * 0.5, -r * 0.2), c + Vector2(r * 0.18, r * 0.12), c + Vector2(-r * 0.18, r * 0.12), c + Vector2(-r * 0.5, -r * 0.2)])
			draw_arc(c + Vector2(-r * 0.62, -r * 0.45), r * 0.3, PI * 0.5, PI * 1.5, 12, accent, r * 0.12, true)
			draw_arc(c + Vector2(r * 0.62, -r * 0.45), r * 0.3, -PI * 0.5, PI * 0.5, 12, accent, r * 0.12, true)
			UIKit.poly(self, cup, accent)
			draw_rect(Rect2(c.x - r * 0.1, c.y + r * 0.1, r * 0.2, r * 0.42), accent)
			draw_style_box(UIKit.box(accent, int(r * 0.1)), Rect2(c.x - r * 0.5, c.y + r * 0.5, r, r * 0.28))
			UIKit.poly(self, PackedVector2Array([c + Vector2(-r * 0.4, -r * 0.72), c + Vector2(-r * 0.2, -r * 0.72), c + Vector2(-r * 0.3, -r * 0.2)]), accent.lightened(0.5))


## A padlock centred on c (r = half its height), for any canvas item.
static func draw_lock(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var body := Rect2(c.x - r * 0.62, c.y - r * 0.1, r * 1.24, r * 0.95)
	ci.draw_arc(c + Vector2(0, -r * 0.12), r * 0.4, PI, TAU, 20, col, r * 0.16, true)
	ci.draw_style_box(UIKit.box(col, int(r * 0.2)), body)
	UIKit.disc(ci, body.get_center(), r * 0.14, UIKit.BG_DEEP)
