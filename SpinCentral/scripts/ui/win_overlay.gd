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
	dim.color = Color(0.02, 0.025, 0.035, 0.8)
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
	_title.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07))
	_title.add_theme_constant_override("outline_size", 14)
	v.add_child(_title)
	_amount = UIKit.label("", 76, Color.WHITE, 900, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_amount)
	_sub = UIKit.label("", 30, UIKit.TEXT, 600, HORIZONTAL_ALIGNMENT_CENTER)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.custom_minimum_size.x = 620
	v.add_child(_sub)
	var hint := UIKit.label("Tap to continue", 22, Color(UIKit.TEXT_DIM, 0.6), 600, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(UIKit.spacer(false, 30, true))
	v.add_child(hint)


## Shows the overlay and returns when the player taps or it times out.
## amount < 0 hides the counter (used for the Overload intro).
## tiers: pass a list of [threshold, title, colour]; the title steps up as the count passes
## each threshold (BIG WIN -> SUPER -> MEGA ...), with a flash and a hit each time.
func run(title: String, amount: int, sub: String, color: Color, count_time: float = 2.2, tiers: Array = []) -> void:
	_colors = [color, UIKit.GOLD, UIKit.CYAN, UIKit.PINK, Color.WHITE]
	_tiers = tiers
	_set_title(title, color)
	_sub.text = sub
	_target = amount
	_amount.visible = amount >= 0
	await get_tree().process_frame
	_pop_title()
	_burst.emit(size / 2.0, 110, _colors, 1200.0)
	_flash_screen(color)
	GameState.haptic(60, 1.0)
	if amount >= 0:
		_counting = true
		_count_tween = create_tween()
		_count_tween.tween_method(_show_amount, 0.0, float(amount), count_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_count_tween.finished.connect(func() -> void:
			_counting = false
			_amount.pivot_offset = _amount.size / 2.0
			var tw := create_tween()
			tw.tween_property(_amount, "scale", Vector2(1.25, 1.25), 0.12)
			tw.tween_property(_amount, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	get_tree().create_timer(count_time + 1.8).timeout.connect(_finish)
	await finished


var _tiers: Array = []
var _tier_shown := 0


func _set_title(t: String, color: Color) -> void:
	_title.text = t
	_title.add_theme_font_size_override("font_size", 92 if t.length() <= 10 else 62)
	_title.add_theme_color_override("font_color", color)
	UIKit.glow(_title, color, 28)


func _pop_title() -> void:
	_title.pivot_offset = _title.size / 2.0
	_title.scale = Vector2(0.2, 0.2)
	create_tween().tween_property(_title, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _flash_screen(color: Color) -> void:
	var f := ColorRect.new()
	f.color = Color(color.lerp(Color.WHITE, 0.6), 0.55)
	f.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	f.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(f)
	var tw := create_tween()
	tw.tween_property(f, "color:a", 0.0, 0.35)
	tw.tween_callback(f.queue_free)


func _show_amount(v: float) -> void:
	_amount.text = UIKit.fmt(int(v))
	# Step the title up through the win tiers as the count climbs.
	while _tier_shown < _tiers.size() and v >= float(_tiers[_tier_shown][0]):
		var t: Array = _tiers[_tier_shown]
		_tier_shown += 1
		_set_title(t[1], t[2])
		_pop_title()
		_flash_screen(t[2])
		_burst.emit(size / 2.0, 70, [t[2], UIKit.GOLD, Color.WHITE], 1100.0)
		Sfx.play("megawin" if _tier_shown >= 2 else "bigwin")
		GameState.haptic(80, 1.0)


func _process(delta: float) -> void:
	_emit_acc += delta
	if not _done and _emit_acc > 0.07:
		_emit_acc = 0.0
		# coin shower from the top, plus sparks from the middle
		_burst.emit(Vector2(randf_range(0.05, 0.95) * size.x, -20.0), 3, [UIKit.GOLD, UIKit.GOLD, Color.WHITE], 380.0, -0.6)
		_burst.emit(Vector2(randf_range(0.2, 0.8) * size.x, size.y * 0.45), 3, _colors, 650.0)
		if _counting:
			Sfx.play("coin", randf_range(0.95, 1.15) + _amount_progress() * 0.5, -6.0)


func _amount_progress() -> float:
	if _target <= 0:
		return 0.0
	return clampf(float(_amount.text.replace(",", "")) / float(_target), 0.0, 1.0)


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
