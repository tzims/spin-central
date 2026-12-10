class_name NavButton
extends Control
## One button on the NavBar. `on` runs 0 → 1 as it becomes the current page.

signal tapped

var tab := {}
var on := 0.0:
	set(v):
		on = v
		queue_redraw()
var dot := 0
var _down := false
var _at := Vector2.ZERO
var _squash := 1.0


func _init(p_tab: Dictionary = {}) -> void:
	tab = p_tab
	mouse_filter = MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(90, 0)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_at = e.global_position
			_press_anim(0.9)
		elif _down:
			_down = false
			_press_anim(1.0)
			if e.global_position.distance_to(_at) < 40.0:
				Sfx.play("tab")
				GameState.haptic(8, 0.3)
				tapped.emit()


func _press_anim(to: float) -> void:
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		_squash = v
		queue_redraw(), _squash, to, 0.08 if to < 1.0 else 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var col: Color = tab.get("color", UIKit.CYAN)
	var c := size / 2.0
	# the raised tile behind the current page's button
	if on > 0.01:
		var w := size.x - 10.0
		var h := size.y - 6.0
		var rect := Rect2(Vector2(5.0, size.y - h * on), Vector2(w, h * on + 12.0))
		var sb := UIKit.box(Color(col.darkened(0.55), 0.9 * on), 26, Color(col, 0.75 * on), 2, Color(col, 0.3 * on), 14)
		draw_style_box(sb, rect)
		draw_rect(Rect2(rect.position + Vector2(18, 4), Vector2(rect.size.x - 36, 3)), Color(1, 1, 1, 0.18 * on))
	var icon_c := c + Vector2(0, lerpf(-4.0, -16.0, on))
	var r := lerpf(26.0, 34.0, on) * _squash
	var icol := Color(UIKit.TEXT_DIM, 0.85).lerp(col.lerp(Color.WHITE, 0.25), on)
	NavButton.draw_icon(self, String(tab.get("icon", "")), icon_c, r, icol)
	if on > 0.3:
		UIKit.draw_text_centered(self, String(tab.get("name", "")), c + Vector2(0, 36), 19, Color(UIKit.TEXT, clampf((on - 0.3) / 0.7, 0.0, 1.0)), 900)
	if dot > 0:
		var dp := icon_c + Vector2(r * 0.85, -r * 0.75)
		UIKit.disc(self, dp, 15, Color("ff3b5c"))
		draw_arc(dp, 15, 0, TAU, 24, Color(0.05, 0.05, 0.07), 3.0, true)
		UIKit.draw_text_centered(self, str(mini(dot, 99)) if dot < 100 else "!", dp, 17, Color.WHITE, 900)


## Icons for the five pages: library (grid of games), customise, play (a slot machine),
## club (shield) and rewards (gift).
static func draw_icon(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color) -> void:
	match kind:
		"library":
			var s := r * 0.78
			var g := r * 0.12
			for k in 4:
				var x0 := -s if k % 2 == 0 else g * 0.5
				var y0 := -s if k < 2 else g * 0.5
				var cell := Rect2(c + Vector2(x0, y0), Vector2(s - g * 0.5, s - g * 0.5))
				ci.draw_style_box(UIKit.box(col if k != 3 else Color(col, 0.55), int(r * 0.18)), cell)
		"play":
			var body := Rect2(c - Vector2(r * 0.95, r * 0.8), Vector2(r * 1.9, r * 1.6))
			ci.draw_style_box(UIKit.box(col, int(r * 0.28)), body)
			for k in 3:
				var wx := body.position.x + r * 0.2 + k * r * 0.52
				var win := Rect2(Vector2(wx, c.y - r * 0.42), Vector2(r * 0.44, r * 0.84))
				ci.draw_style_box(UIKit.box(Color(0.05, 0.06, 0.09, 0.9), int(r * 0.1)), win)
				UIKit.draw_text_centered(ci, "7", win.get_center(), int(r * 0.62), col, 900)
			ci.draw_line(Vector2(body.end.x + r * 0.12, c.y - r * 0.4), Vector2(body.end.x + r * 0.12, c.y + r * 0.1), col, r * 0.12, true)
			UIKit.disc(ci, Vector2(body.end.x + r * 0.12, c.y - r * 0.5), r * 0.16, col)
		_:
			BadgeArt.draw_icon(ci, kind, c, r * 0.95, col)
