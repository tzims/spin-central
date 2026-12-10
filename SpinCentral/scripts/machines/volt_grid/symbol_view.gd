class_name SymbolView
extends Control
## One symbol on the Volt Grid board.

var symbol := 0
var blurred := false
var highlight := 0.0:
	set(v):
		highlight = v
		queue_redraw()
var _pulse: Tween
var _flash := 0.0
var _t := 0.0
var _shine := -1.0 ## 0..1 while a light sweep crosses the symbol
var _next_shine := 0.0
var _win := 0.0 ## 1 while celebrating a win: light rays and repeated shines
var _idle_acc := 0.0
var _baked: Texture2D ## the ready-made motion-blurred picture while spinning


## Also used to recycle a spinning symbol for a new one, so it resets everything.
func setup(sym: int, cell: Vector2, is_blurred: bool = false) -> SymbolView:
	symbol = sym
	blurred = is_blurred
	size = cell
	pivot_offset = size / 2.0
	mouse_filter = MOUSE_FILTER_IGNORE
	_t = randf() * 10.0
	_idle_acc = randf() * UIKit.IDLE_STEP
	_next_shine = randf_range(1.0, 6.0)
	_flash = 0.0
	_win = 0.0
	_shine = -1.0
	highlight = 0.0
	rotation = 0.0
	scale = Vector2.ONE
	modulate.a = 1.0
	_baked = SymbolBake.volt(sym) if is_blurred else null
	material = SymbolBake.material() if _baked else null
	set_process(not is_blurred) # idle shine and twinkle; spinning blurred symbols stay still
	queue_redraw()
	return self


func _process(delta: float) -> void:
	_t += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.4)
	if _shine >= 0.0:
		_shine += delta * (1.6 if _win > 0.0 else 1.1)
		if _shine > 1.0:
			_shine = -1.0
	else:
		_next_shine -= delta
		if _next_shine <= 0.0:
			_shine = 0.0
			_next_shine = randf_range(0.5, 1.0) if _win > 0.0 else randf_range(3.5, 8.0)
	# Wins and flashes move every frame; the idle twinkle and shine redraw 30 times a second.
	if _flash > 0.0 or _win > 0.0 or highlight > 0.0:
		queue_redraw()
	else:
		_idle_acc += delta
		if _idle_acc >= UIKit.IDLE_STEP:
			_idle_acc = 0.0
			queue_redraw()


func radius() -> float:
	return minf(size.x * 0.4, size.y * 0.3)


func _draw() -> void:
	var c := size / 2.0 + Vector2(0, -size.y * 0.02)
	if _baked:
		var ext := SymbolBake.extent(radius())
		draw_texture_rect(_baked, Rect2(c - ext / 2.0, ext), false)
		return
	if _flash > 0.0:
		var k := 1.0 - _flash
		var col := SymbolArt.color(symbol)
		UIKit.disc(self, c, radius() * (0.8 + k * 0.9), Color(col, 0.22 * _flash))
		draw_arc(c, radius() * (0.9 + k * 1.1), 0, TAU, 40, Color(col.lightened(0.4), 0.9 * _flash), 3.0 + 5.0 * _flash, true)
	if _win > 0.0:
		_draw_rays(c, SymbolArt.color(symbol))
	SymbolArt.draw_symbol(self, symbol, c, radius(), highlight, blurred, _t, _shine)


## Soft light rays turning slowly behind a winning symbol.
func _draw_rays(c: Vector2, col: Color) -> void:
	var r := radius() * 1.75
	var rays := 10
	for k in rays:
		var a0 := _t * 0.9 + TAU * k / rays
		var p := PackedVector2Array([c, c + Vector2(cos(a0 - 0.12), sin(a0 - 0.12)) * r, c + Vector2(cos(a0 + 0.12), sin(a0 + 0.12)) * r])
		UIKit.poly(self, p, Color(col.lightened(0.4), 0.16 * _win))
	UIKit.disc(self, c, radius() * 1.05, Color(col, 0.12 * _win))


## Landing: a squash and settle. High symbols and Volt Cores also flash.
func land() -> void:
	scale = Vector2(1.1, 0.84)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if symbol >= VoltMath.HEX:
		_flash = 1.0
		set_process(true)


## A quick flash and pulse (a Volt Core building anticipation).
func glint() -> void:
	_flash = 1.0
	_shine = 0.0
	set_process(true)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.12).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func celebrate() -> void:
	if _pulse:
		_pulse.kill()
	highlight = 1.0
	_flash = 1.0
	_win = 1.0
	_shine = 0.0
	set_process(true)
	_pulse = create_tween().set_loops(4)
	_pulse.tween_property(self, "scale", Vector2(1.14, 1.14), 0.18).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)


func set_dim(on: bool) -> void:
	create_tween().tween_property(self, "modulate:a", 0.25 if on else 1.0, 0.18)


func reset() -> void:
	if _pulse:
		_pulse.kill()
	highlight = 0.0
	_win = 0.0
	rotation = 0.0
	scale = Vector2.ONE
	modulate.a = 1.0
