class_name TokenButton
extends Button
## Free-spin tokens (earned from machine mastery). Shown only when the player has some on this
## machine; while on, each spin uses a token instead of coins (bet tier at most
## Economy.TOKEN_MAX_BET_INDEX). Turns itself off when the tokens run out.

signal changed

var machine_id := ""
var on := false


func _init(p_machine: String = "") -> void:
	machine_id = p_machine
	focus_mode = FOCUS_NONE
	custom_minimum_size = Vector2(132, 58)
	add_theme_font_override("font", UIKit.font(900))
	add_theme_font_size_override("font_size", 19)


func _ready() -> void:
	UIKit.press_feedback(self)
	pressed.connect(func() -> void:
		on = not on
		Sfx.play("charge" if on else "click")
		sync()
		changed.emit())
	GameState.profile_changed.connect(_on_profile)
	if MachineScreen.tokens_on_for == machine_id and GameState.tokens(machine_id) > 0:
		# arriving from a free-spins reward: they're switched on, ready to use
		MachineScreen.tokens_on_for = ""
		on = true
		changed.emit.call_deferred()
	sync()


func _on_profile() -> void:
	var was := on
	sync()
	if was != on:
		changed.emit()


## Spins on tokens right now?
func active() -> bool:
	return on and GameState.tokens(machine_id) > 0


func sync() -> void:
	var n := GameState.tokens(machine_id)
	if n <= 0:
		on = false
	visible = n > 0
	text = "%s %d" % ["USING" if on else "FREE SPINS", n]
	var col := UIKit.MINT
	for s in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(s, UIKit.box(col if on else Color(col, 0.12), 999, col, 2, Color(col, 0.35) if on else Color.TRANSPARENT, 10 if on else 0, 8.0))
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		add_theme_color_override(s, UIKit.BG_DEEP if on else col)
