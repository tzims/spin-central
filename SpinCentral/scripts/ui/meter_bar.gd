class_name MeterBar
extends Control
## Rounded progress bar with a gradient-ish fill and a glowing tip.

var max_value := 100.0
var value := 0.0:
	set(v):
		value = v
		queue_redraw()
var pulse_full := false
var color_a := UIKit.BLUE
var color_b := UIKit.PINK
var _t := 0.0
var _idle_acc := 0.0
var _tween: Tween


func _init(height: float = 24.0) -> void:
	custom_minimum_size = Vector2(0, height)
	mouse_filter = MOUSE_FILTER_IGNORE


func set_value(v: float, animate: bool = true, duration: float = 0.5) -> void:
	if _tween:
		_tween.kill()
	if animate:
		_tween = create_tween()
		_tween.tween_property(self, "value", v, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		value = v


func _process(delta: float) -> void:
	_t += delta
	_idle_acc += delta
	if (pulse_full or value > 0.0) and _idle_acc >= UIKit.IDLE_STEP and UIKit.on_screen(self):
		_idle_acc = 0.0
		queue_redraw()


func _draw() -> void:
	var h := size.y
	var rad := int(h / 2.0)
	draw_style_box(UIKit.box(UIKit.SLOT, rad, Color(UIKit.PURPLE, 0.4), 2), Rect2(Vector2.ZERO, size))
	var ratio := 1.0 if pulse_full else clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
	if ratio <= 0.0:
		return
	var inset := 3.0
	var w := maxf(h - inset * 2.0, (size.x - inset * 2.0) * ratio)
	var fill := Rect2(Vector2(inset, inset), Vector2(w, h - inset * 2.0))
	var col := color_a.lerp(color_b, ratio)
	if pulse_full:
		col = color_b.lerp(Color.WHITE, 0.25 + 0.25 * sin(_t * 6.0))
	draw_style_box(UIKit.box(col, rad, Color.TRANSPARENT, 0, Color(col, 0.6), 10), fill)
	draw_line(fill.position + Vector2(rad, 3), Vector2(fill.end.x - rad, fill.position.y + 3), Color(1, 1, 1, 0.35), 2.0, true)
	var tip := Vector2(fill.end.x - fill.size.y / 2.0, fill.get_center().y)
	UIKit.disc(self, tip, h * 0.55 + sin(_t * 8.0) * 1.5, Color(1, 1, 1, 0.18))
	UIKit.disc(self, tip, h * 0.22, Color(1, 1, 1, 0.9))
