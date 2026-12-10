class_name BadgeArt
extends Control
## An achievement badge: a medal in its tier's metal (bronze, silver, gold, diamond) with the
## achievement's icon. Locked badges are dark glass with a faint outline and an optional
## progress ring. draw_icon() is shared with club emblems and banners.

const TIERS := [
	{"name": "Bronze", "a": Color("e39a5b"), "b": Color("8a4b22")},
	{"name": "Silver", "a": Color("eef3fb"), "b": Color("8793a8")},
	{"name": "Gold", "a": Color("ffe27a"), "b": Color("c8871b")},
	{"name": "Diamond", "a": Color("b8f6ff"), "b": Color("6b7bff")},
]

var id := ""
var owned := true
var progress := -1.0 ## 0..1 for locked badges that count towards a total; -1 hides the ring
var _t := 0.0
var _idle := 0.0
var _shine := false


func _init(p_id: String = "", px: float = 96.0, p_owned: bool = true, p_progress: float = -1.0) -> void:
	id = p_id
	owned = p_owned
	progress = p_progress
	custom_minimum_size = Vector2(px, px)
	mouse_filter = MOUSE_FILTER_IGNORE


## Owned gold and diamond badges catch the light now and then.
func _ready() -> void:
	var a := Economy.achievement(id)
	_shine = owned and int(a.get("tier", 0)) >= 2 and not GameState.reduce_motion()
	set_process(_shine)
	_t = randf() * 6.0


func _process(delta: float) -> void:
	_t += delta
	_idle += delta
	if _idle >= UIKit.IDLE_STEP and UIKit.on_screen(self):
		_idle = 0.0
		queue_redraw()


func _draw() -> void:
	var a := Economy.achievement(id)
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	var tier: Dictionary = TIERS[clampi(int(a.get("tier", 0)), 0, 3)]
	if not owned:
		_medal(c, r, Color(0.2, 0.22, 0.27, 0.7), Color(0.08, 0.09, 0.11, 0.8), Color(1, 1, 1, 0.12))
		draw_icon(self, String(a.get("icon", "star")), c, r * 0.48, Color(1, 1, 1, 0.22))
		if progress >= 0.0:
			draw_arc(c, r - 2.0, -PI / 2.0, -PI / 2.0 + TAU, 48, Color(0, 0, 0, 0.35), 4.0, true)
			if progress > 0.0:
				draw_arc(c, r - 2.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(progress, 0.0, 1.0), 48, Color(tier["a"], 0.9), 4.0, true)
		return
	var ca: Color = tier["a"]
	var cb: Color = tier["b"]
	UIKit.disc(self, c, r, Color(ca, 0.16))
	_medal(c, r * 0.94, ca, cb, ca.lightened(0.4))
	draw_icon(self, String(a.get("icon", "star")), c + Vector2(0, r * 0.02), r * 0.46, Color(0.08, 0.06, 0.1, 0.9))
	draw_icon(self, String(a.get("icon", "star")), c - Vector2(0, r * 0.02), r * 0.46, Color.WHITE.lerp(ca, 0.15))
	if _shine:
		# a band of light sweeps across every few seconds
		var k := fposmod(_t * 0.35, 1.6) - 0.3
		if k > 0.0 and k < 1.0:
			var x := c.x - r + 2.0 * r * k
			var band := PackedVector2Array([Vector2(x - r * 0.18, c.y - r * 0.8), Vector2(x + r * 0.02, c.y - r * 0.8), Vector2(x - r * 0.16, c.y + r * 0.8), Vector2(x - r * 0.36, c.y + r * 0.8)])
			UIKit.poly(self, band, Color(1, 1, 1, 0.22 * sin(k * PI)))


## A scalloped medal: eight lobes, a rim and a face with a soft top highlight.
func _medal(c: Vector2, r: float, ca: Color, cb: Color, rim: Color) -> void:
	var pts := PackedVector2Array()
	for k in 48:
		var ang := TAU * k / 48.0
		var rr := r * (0.92 + 0.08 * cos(ang * 8.0))
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	UIKit.poly(self, pts, cb)
	UIKit.disc(self, c, r * 0.8, rim)
	UIKit.disc(self, c, r * 0.74, cb.lerp(ca, 0.55))
	UIKit.disc(self, c - Vector2(0, r * 0.08), r * 0.64, ca.lerp(cb, 0.15))
	draw_arc(c, r * 0.74, PI * 1.1, PI * 1.9, 24, Color(1, 1, 1, 0.35 * ca.a), r * 0.05, true)


## Draws a small icon centred on c with radius r. Used by badges, club emblems and banners.
static func draw_icon(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(2.0, r * 0.18)
	match kind:
		"rocket":
			UIKit.poly(ci, PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.36, -r * 0.3), c + Vector2(r * 0.36, r * 0.45), c + Vector2(-r * 0.36, r * 0.45), c + Vector2(-r * 0.36, -r * 0.3)]), col)
			UIKit.poly(ci, PackedVector2Array([c + Vector2(-r * 0.36, r * 0.05), c + Vector2(-r * 0.75, r * 0.6), c + Vector2(-r * 0.36, r * 0.45)]), col)
			UIKit.poly(ci, PackedVector2Array([c + Vector2(r * 0.36, r * 0.05), c + Vector2(r * 0.75, r * 0.6), c + Vector2(r * 0.36, r * 0.45)]), col)
			UIKit.poly(ci, PackedVector2Array([c + Vector2(-r * 0.2, r * 0.55), c + Vector2(r * 0.2, r * 0.55), c + Vector2(0, r)]), Color(col, col.a * 0.7))
		"spark", "star":
			var n := 4 if kind == "spark" else 5
			var pts := PackedVector2Array()
			for k in n * 2:
				var ang := -PI / 2.0 + PI * k / n
				pts.append(c + Vector2(cos(ang), sin(ang)) * (r if k % 2 == 0 else r * (0.3 if kind == "spark" else 0.45)))
			UIKit.poly(ci, pts, col)
		"flame":
			# teardrop: pointed tip on top, round base, with a darker inner tongue
			for layer in 2:
				var s := 1.0 if layer == 0 else 0.5
				var pts := PackedVector2Array()
				for k in 28:
					var a := TAU * k / 28.0
					pts.append(c + Vector2(r * 0.72 * s * sin(a) * sin(a * 0.5), r * 0.1 + (-r * cos(a) * 0.95 if layer == 0 else -r * 0.55 * cos(a) + r * 0.32)))
				UIKit.poly(ci, pts, col if layer == 0 else Color(0, 0, 0, 0.28 * col.a))
		"coin":
			ci.draw_arc(c, r * 0.85, 0, TAU, 32, col, w, true)
			UIKit.poly(ci, SymbolArt.bolt_points(r * 0.5, c), col)
		"link":
			ci.draw_arc(c + Vector2(-r * 0.32, 0), r * 0.48, 0, TAU, 24, col, w, true)
			ci.draw_arc(c + Vector2(r * 0.32, 0), r * 0.48, 0, TAU, 24, col, w, true)
		"bolt":
			UIKit.poly(ci, SymbolArt.bolt_points(r * 0.95, c), col)
		"vault":
			ci.draw_arc(c, r * 0.85, 0, TAU, 32, col, w, true)
			ci.draw_arc(c, r * 0.35, 0, TAU, 20, col, w, true)
			for k in 4:
				var ang := PI / 4.0 + k * PI / 2.0
				ci.draw_line(c + Vector2(cos(ang), sin(ang)) * r * 0.35, c + Vector2(cos(ang), sin(ang)) * r * 0.7, col, w, true)
		"gem":
			UIKit.poly(ci, PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.25), c + Vector2(-r * 0.45, -r * 0.7), c + Vector2(r * 0.45, -r * 0.7), c + Vector2(r * 0.85, -r * 0.25), c + Vector2(0, r * 0.85)]), col)
			ci.draw_line(c + Vector2(-r * 0.85, -r * 0.25), c + Vector2(r * 0.85, -r * 0.25), Color(0, 0, 0, 0.25 * col.a), maxf(1.5, w * 0.5), true)
		"shield":
			UIKit.poly(ci, PackedVector2Array([c + Vector2(0, -r * 0.9), c + Vector2(r * 0.78, -r * 0.6), c + Vector2(r * 0.66, r * 0.25), c + Vector2(0, r * 0.95), c + Vector2(-r * 0.66, r * 0.25), c + Vector2(-r * 0.78, -r * 0.6)]), col)
		"crown":
			UIKit.poly(ci, PackedVector2Array([c + Vector2(-r * 0.85, r * 0.55), c + Vector2(-r * 0.85, -r * 0.45), c + Vector2(-r * 0.42, 0), c + Vector2(0, -r * 0.75), c + Vector2(r * 0.42, 0), c + Vector2(r * 0.85, -r * 0.45), c + Vector2(r * 0.85, r * 0.55)]), col)
		"calendar":
			ci.draw_style_box(UIKit.box(col, int(r * 0.2)), Rect2(c - Vector2(r * 0.8, r * 0.65), Vector2(r * 1.6, r * 1.45)))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.62, -r * 0.2), Vector2(r * 1.24, r * 0.82)), Color(0, 0, 0, 0.3 * col.a))
			for k in [-1, 1]:
				ci.draw_line(c + Vector2(k * r * 0.4, -r * 0.9), c + Vector2(k * r * 0.4, -r * 0.5), col, w, true)
		"palette":
			for k in 4:
				var ang := -PI * 0.75 + k * PI * 0.5
				UIKit.disc(ci, c + Vector2(cos(ang), sin(ang)) * r * 0.5, r * 0.3, col)
		"heart":
			UIKit.disc(ci, c + Vector2(-r * 0.38, -r * 0.22), r * 0.44, col)
			UIKit.disc(ci, c + Vector2(r * 0.38, -r * 0.22), r * 0.44, col)
			UIKit.poly(ci, PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.08), c + Vector2(r * 0.8, -r * 0.08), c + Vector2(0, r * 0.85)]), col)
		"gift":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.75, -r * 0.2), Vector2(r * 1.5, r * 1.0)), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.45), Vector2(r * 1.7, r * 0.3)), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.1, -r * 0.45), Vector2(r * 0.2, r * 1.25)), Color(0, 0, 0, 0.3 * col.a))
			ci.draw_arc(c + Vector2(-r * 0.25, -r * 0.6), r * 0.22, 0, TAU, 16, col, w * 0.8, true)
			ci.draw_arc(c + Vector2(r * 0.25, -r * 0.6), r * 0.22, 0, TAU, 16, col, w * 0.8, true)
		"trophy":
			UIKit.poly(ci, PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.8), c + Vector2(r * 0.62, -r * 0.8), c + Vector2(r * 0.5, -r * 0.2), c + Vector2(r * 0.18, r * 0.12), c + Vector2(-r * 0.18, r * 0.12), c + Vector2(-r * 0.5, -r * 0.2)]), col)
			ci.draw_rect(Rect2(c.x - r * 0.1, c.y + r * 0.1, r * 0.2, r * 0.42), col)
			ci.draw_rect(Rect2(c.x - r * 0.5, c.y + r * 0.5, r, r * 0.28), col)
			ci.draw_arc(c + Vector2(-r * 0.62, -r * 0.45), r * 0.3, PI * 0.5, PI * 1.5, 12, col, w * 0.7, true)
			ci.draw_arc(c + Vector2(r * 0.62, -r * 0.45), r * 0.3, -PI * 0.5, PI * 0.5, 12, col, w * 0.7, true)
		"skull":
			UIKit.disc(ci, c + Vector2(0, -r * 0.15), r * 0.72, col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.4, r * 0.3), Vector2(r * 0.8, r * 0.5)), col)
			UIKit.disc(ci, c + Vector2(-r * 0.28, -r * 0.1), r * 0.2, Color(0, 0, 0, 0.55 * col.a))
			UIKit.disc(ci, c + Vector2(r * 0.28, -r * 0.1), r * 0.2, Color(0, 0, 0, 0.55 * col.a))
		"wings":
			for sx in [-1.0, 1.0]:
				for k in 3:
					var y := -r * 0.5 + k * r * 0.35
					UIKit.poly(ci, PackedVector2Array([c + Vector2(sx * r * 0.12, y), c + Vector2(sx * r * (0.95 - k * 0.18), y - r * 0.2), c + Vector2(sx * r * (0.8 - k * 0.18), y + r * 0.22), c + Vector2(sx * r * 0.12, y + r * 0.3)]), col)
		"moon":
			var pts := PackedVector2Array()
			for k in 20:
				var ang := PI * 0.35 + (TAU - PI * 0.7) * k / 19.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * r * 0.85)
			for k in 20:
				var ang := (TAU - PI * 0.42) - (TAU - PI * 0.84) * k / 19.0
				pts.append(c + Vector2(r * 0.38, 0) + Vector2(cos(ang), sin(ang)) * r * 0.62)
			UIKit.poly(ci, pts, col)
		"clover":
			for k in 4:
				var ang := PI / 4.0 + k * PI / 2.0
				UIKit.disc(ci, c + Vector2(cos(ang), sin(ang)) * r * 0.38, r * 0.36, col)
			ci.draw_line(c, c + Vector2(r * 0.3, r * 0.95), col, w, true)
		_:
			UIKit.disc(ci, c, r * 0.6, col)
