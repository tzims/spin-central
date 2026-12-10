class_name SpinButton
extends BaseButton
## The big round SPIN button: a glowing orb with a breathing glow. A machine style bought
## with coins gives it the style's metal ring, ornaments and bulbs (MachineThemes.draw_spin).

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
	var styled := MachineThemes.themed(theme_id)
	if styled:
		# a bought style: its own metal ring, ornaments and bulbs
		MachineThemes.draw_spin(self, c, r, theme_id, _t, pulse, disabled)
		_draw_words(c, r, true)
		return
	for k in 6:
		UIKit.disc(self, c, r + 2.0 + k * 3.0, Color(accent, (0.07 + 0.06 * pulse) * (6 - k) / 6.0))
	UIKit.disc(self, c, r, Color("10141b"))
	for k in 10:
		var f := k / 10.0
		var col := accent.lerp(core, f * 0.75)
		if disabled:
			col = col.lerp(Color("2a2f38"), 0.75)
		UIKit.disc(self, c + Vector2(0, -r * 0.12 * f), (r - 10.0) * (1.0 - f * 0.45), col)
	draw_arc(c, r - 4.0, 0, TAU, 64, Color(1, 1, 1, 0.55), 3.0, true)
	_draw_words(c, r, false)


func _draw_words(c: Vector2, r: float, styled: bool) -> void:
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
