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
	if pulse_full and _idle_acc >= UIKit.IDLE_STEP and UIKit.on_screen(self):
		_idle_acc = 0.0
		queue_redraw()


## Sharp-edged: a solid dark track with a crisp outline and a solid fill with a light top band.
## No soft glows, which read as blur at phone sizes.
func _draw() -> void:
	var h := size.y
	var rad := int(h / 2.0)
	draw_style_box(UIKit.box(Color(0.03, 0.035, 0.05, 0.92), rad, Color(1, 1, 1, 0.16), 1), Rect2(Vector2.ZERO, size))
	var ratio := 1.0 if pulse_full else clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
	if ratio <= 0.0:
		return
	var inset := 2.0 if h < 16.0 else 3.0
	var fh := h - inset * 2.0
	var w := maxf(fh, (size.x - inset * 2.0) * ratio)
	var fill := Rect2(Vector2(inset, inset), Vector2(w, fh))
	var col := Color(color_a.lerp(color_b, ratio), 1.0)
	if pulse_full:
		col = Color(color_b, 1.0).lerp(Color.WHITE, 0.2 + 0.2 * sin(_t * 6.0))
	var frad := int(fh / 2.0)
	draw_style_box(UIKit.box(col, frad), fill)
	if fh >= 8.0 and fill.size.x > fh:
		var y0 := fill.position.y
		draw_line(Vector2(fill.position.x + frad, y0 + fh * 0.8), Vector2(fill.end.x - frad, y0 + fh * 0.8), Color(0, 0, 0, 0.22), fh * 0.3)
		draw_line(Vector2(fill.position.x + frad, y0 + fh * 0.24), Vector2(fill.end.x - frad, y0 + fh * 0.24), Color(1, 1, 1, 0.42), maxf(1.5, fh * 0.16))
