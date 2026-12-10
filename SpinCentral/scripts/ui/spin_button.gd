class_name SpinButton
extends BaseButton
## The big round SPIN button: a glowing orb with a breathing glow. A machine style bought
## with coins recolours it to match the machine, with lights chasing round its rim.

var title := "SPIN"
var subtitle := ""
var accent := UIKit.PINK
## The colour the orb brightens to in the middle (each machine's own look).
var core := UIKit.CYAN
## The machine style (MachineThemes id); "teal" is each machine's own default look.
var theme_id := "teal":
	set(v):
		theme_id = v
		queue_redraw()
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


var _idle_acc := 0.0


## The breathing glow and rim lights are slow, so 30 redraws a second look the same as 60.
func _process(delta: float) -> void:
	_t += delta
	_idle_acc += delta
	if _idle_acc >= UIKit.IDLE_STEP and UIKit.on_screen(self):
		_idle_acc = 0.0
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0 - 10.0
	var pulse := 0.0 if disabled else 0.5 + 0.5 * sin(_t * 3.2)
	var styled := theme_id != "teal"
	var th := MachineThemes.colors(theme_id, _t)
	var outer: Color = th["edge"] if styled else accent
	var inner: Color = th["light"] if styled else core
	for k in 6:
		UIKit.disc(self, c, r + 2.0 + k * 3.0, Color(outer, (0.07 + 0.06 * pulse) * (6 - k) / 6.0))
	UIKit.disc(self, c, r, Color(th["body"], 1.0) if styled else Color("10141b"))
	var steps := 10
	for k in steps:
		var t := float(k) / steps
		var col := outer.darkened(0.25).lerp(inner, t * 0.8) if styled else accent.lerp(core, t * 0.75)
		if disabled:
			col = col.lerp(Color("2a2f38"), 0.75)
		UIKit.disc(self, c + Vector2(0, -r * 0.12 * t), (r - 10.0) * (1.0 - t * 0.45), col)
	if styled:
		# a metal bezel in the style's colour, with lights chasing round it
		draw_arc(c, r - 3.0, 0, TAU, 64, Color(outer, 0.95), 7.0, true)
		draw_arc(c, r - 3.0, PI * 1.05, PI * 1.55, 20, Color(1, 1, 1, 0.5), 3.0, true)
		var n := 16
		for k in n:
			var ang := TAU * k / n + _t * 0.9
			var on := fposmod(k - _t * 6.0, 4.0) < 1.0
			var lc: Color = MachineThemes.colors(theme_id, _t, k * 0.06)["light"]
			var p := c + Vector2(cos(ang), sin(ang)) * (r - 3.0)
			UIKit.disc(self, p, 5.0 if on else 3.0, Color(lc, 0.95 if on else 0.45))
			if on:
				UIKit.disc(self, p, 9.0, Color(lc, 0.25))
	else:
		draw_arc(c, r - 4.0, 0, TAU, 64, Color(1, 1, 1, 0.55), 3.0, true)
	draw_set_transform(c + Vector2(0, -r * 0.42), 0.0, Vector2(1.0, 0.42))
	UIKit.disc(self, Vector2.ZERO, r * 0.62, Color(1, 1, 1, 0.13))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var text_col := Color(1, 1, 1, 0.5 if disabled else 1.0)
	# a soft dark shadow under the words keeps them readable on light styles
	var sh := Color(0, 0, 0, 0.45 if styled else 0.25)
	if subtitle.is_empty():
		UIKit.draw_text_centered(self, title, c + Vector2(0, 3), int(r * 0.42), sh)
		UIKit.draw_text_centered(self, title, c, int(r * 0.42), text_col)
	else:
		UIKit.draw_text_centered(self, title, c + Vector2(0, -r * 0.1 + 3), int(r * 0.38), sh)
		UIKit.draw_text_centered(self, title, c + Vector2(0, -r * 0.1), int(r * 0.38), text_col)
		UIKit.draw_text_centered(self, subtitle, c + Vector2(0, r * 0.32 + 2), int(r * 0.17), sh, 700)
		UIKit.draw_text_centered(self, subtitle, c + Vector2(0, r * 0.32), int(r * 0.17), Color(text_col, 0.85), 700)
