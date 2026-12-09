class_name WinOverlay
extends Control
## Full-screen celebration for big wins and the Overload bonus. Tap to skip.

signal finished

var _title: Label
var _amount: Label
var _sub: Label
var _burst: Burst
var _counting := false
var _done := false
var _target := 0
var _count_tween: Tween
var _emit_acc := 0.0
var _colors: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.0, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)
	_burst = Burst.new()
	_burst.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_burst)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)
	_title = UIKit.label("", 88, UIKit.GOLD, 900, HORIZONTAL_ALIGNMENT_CENTER)
	_title.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.2))
	_title.add_theme_constant_override("outline_size", 14)
	v.add_child(_title)
	_amount = UIKit.label("", 76, Color.WHITE, 900, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_amount)
	_sub = UIKit.label("", 28, UIKit.TEXT_DIM, 600, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_sub)
	var hint := UIKit.label("Tap to continue", 22, Color(UIKit.TEXT_DIM, 0.6), 600, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(UIKit.spacer(false, 30, true))
	v.add_child(hint)


## Shows the overlay and returns when the player taps or it times out.
## amount < 0 hides the counter (used for the Overload intro).
func run(title: String, amount: int, sub: String, color: Color, count_time: float = 2.2) -> void:
	_colors = [color, UIKit.PINK, UIKit.CYAN, UIKit.PURPLE, UIKit.GOLD]
	_title.text = title
	_title.add_theme_font_size_override("font_size", 88 if title.length() <= 10 else 60)
	_title.add_theme_color_override("font_color", color)
	UIKit.glow(_title, color, 26)
	_sub.text = sub
	_target = amount
	_amount.visible = amount >= 0
	await get_tree().process_frame
	_title.pivot_offset = _title.size / 2.0
	_title.scale = Vector2(0.2, 0.2)
	create_tween().tween_property(_title, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_burst.emit(size / 2.0, 90, _colors, 1100.0)
	GameState.haptic(60, 1.0)
	if amount >= 0:
		_counting = true
		_count_tween = create_tween()
		_count_tween.tween_method(_show_amount, 0.0, float(amount), count_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_count_tween.finished.connect(func() -> void: _counting = false)
	get_tree().create_timer(count_time + 1.6).timeout.connect(_finish)
	await finished


func _show_amount(v: float) -> void:
	_amount.text = UIKit.fmt(int(v))


func _process(delta: float) -> void:
	_emit_acc += delta
	if not _done and _emit_acc > 0.09:
		_emit_acc = 0.0
		_burst.emit(Vector2(randf_range(0.15, 0.85) * size.x, size.y * 0.45), 4, _colors, 650.0)
		if _counting:
			Sfx.play("coin", randf_range(0.95, 1.1), -10.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if _counting:
			_count_tween.kill()
			_counting = false
			_show_amount(_target)
		else:
			_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
	finished.emit()
