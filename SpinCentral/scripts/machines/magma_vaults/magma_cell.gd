class_name MagmaCell
extends Control
## One symbol on the Magma Vaults board. symbol -1 is an empty space (during Vault Lock).

var symbol := 0
var tier := 1
var label := ""
var blurred := false
var highlight := 0.0:
	set(v):
		highlight = v
		queue_redraw()
var _pulse: Tween
var _flash := 0.0
var _t := 0.0
var _win := 0.0
var _dust := 0.0 ## a Vault slamming down kicks up grit
var _dust_seed := 0.0
var _idle_acc := 0.0
var _baked: Texture2D ## the ready-made motion-blurred picture while spinning


## Also used to recycle a spinning cell for a new symbol, so it resets everything.
func setup(sym: int, cell: Vector2, is_blurred: bool = false, p_tier: int = 1, p_label: String = "") -> MagmaCell:
	symbol = sym
	tier = p_tier
	label = p_label
	blurred = is_blurred
	size = cell
	pivot_offset = Vector2(size.x / 2.0, size.y * 0.85)
	mouse_filter = MOUSE_FILTER_IGNORE
	_t = randf() * 10.0
	_idle_acc = randf() * UIKit.IDLE_STEP # spreads the idle redraws of different cells across frames
	_flash = 0.0
	_win = 0.0
	_dust = 0.0
	highlight = 0.0
	scale = Vector2.ONE
	modulate.a = 1.0
	_baked = SymbolBake.magma(sym, p_tier) if is_blurred and sym >= 0 else null
	material = SymbolBake.material() if _baked else null
	set_process(not is_blurred)
	queue_redraw()
	return self


func set_vault(p_tier: int, p_label: String) -> void:
	symbol = MagmaMath.VAULT
	tier = p_tier
	label = p_label
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.2)
	if _dust > 0.0:
		_dust = maxf(0.0, _dust - delta * 1.6)
	# Flashes, dust and wins move every frame; the gentle idle shimmer redraws 30 times a second.
	if _flash > 0.0 or _dust > 0.0 or _win > 0.0 or highlight > 0.0:
		queue_redraw()
	else:
		_idle_acc += delta
		if _idle_acc >= UIKit.IDLE_STEP:
			_idle_acc = 0.0
			queue_redraw()


func radius() -> float:
	return minf(size.x * 0.44, size.y * 0.4)


func _draw() -> void:
	if symbol < 0:
		return
	var c := size / 2.0
	if _baked:
		var ext := SymbolBake.extent(radius())
		draw_texture_rect(_baked, Rect2(c - ext / 2.0, ext), false)
		return
	var col := MagmaArt.tier_color(tier) if symbol == MagmaMath.VAULT else MagmaArt.color(symbol)
	if _flash > 0.0:
		var k := 1.0 - _flash
		UIKit.disc(self, c, radius() * (0.8 + k * 0.9), Color(col, 0.25 * _flash))
		draw_arc(c, radius() * (0.9 + k * 1.1), 0, TAU, 40, Color(col.lightened(0.4), 0.9 * _flash), 3.0 + 5.0 * _flash, true)
	if _win > 0.0:
		var rr := radius() * 1.6
		for k in 10:
			var a0 := _t * 0.9 + TAU * k / 10.0
			UIKit.poly(self, PackedVector2Array([c, c + Vector2(cos(a0 - 0.12), sin(a0 - 0.12)) * rr, c + Vector2(cos(a0 + 0.12), sin(a0 + 0.12)) * rr]), Color(col.lightened(0.4), 0.16 * _win))
	MagmaArt.draw_symbol(self, symbol, c, radius(), highlight, blurred, _t, tier, label)
	if _dust > 0.0:
		var k := 1.0 - _dust
		var floor_y := size.y * 0.92
		# shockwave along the floor, then grit flying out both ways
		draw_arc(Vector2(c.x, floor_y), radius() * (0.6 + k * 1.2), PI, TAU, 24, Color(1, 0.85, 0.6, 0.5 * _dust), 3.0 * _dust + 1.0, true)
		for j in 10:
			var side := -1.0 if j % 2 == 0 else 1.0
			var spd := 0.5 + fposmod(_dust_seed * (j + 3) * 7.31, 1.0) * 0.8
			var p := Vector2(c.x + side * radius() * (0.4 + k * spd * 1.2), floor_y - radius() * spd * 0.9 * (k * 2.0 - k * k * 1.8))
			UIKit.disc(self, p, 2.0 + 3.0 * _dust * spd, Color(Color("a08a70"), 0.8 * _dust))


func land() -> void:
	scale = Vector2(1.1, 0.86)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if symbol >= MagmaMath.EMBER:
		flash()


## A Vault slamming into place: drops in from above, squashes, kicks up grit.
func thud() -> void:
	_dust = 1.0
	_dust_seed = randf()
	set_process(true)
	position.y -= 26.0
	scale = Vector2(0.94, 1.08)
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y + 26.0, 0.09).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "scale", Vector2(1.16, 0.8), 0.05)
	tw.tween_property(self, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	flash()


func flash() -> void:
	_flash = 1.0
	set_process(true)


## A Vault (or any symbol) arriving: drops in big and settles with a flash.
func pop_in() -> void:
	scale = Vector2(1.5, 1.5)
	modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.12)
	flash()


## A Vault dropping from above into an empty space and slamming down.
func drop_in(height: float) -> void:
	var y := position.y
	position.y = y - height
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.06)
	tw.parallel().tween_property(self, "position:y", y, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		_dust = 1.0
		_dust_seed = randf()
		set_process(true)
		flash())
	tw.tween_property(self, "scale", Vector2(1.18, 0.78), 0.05)
	tw.tween_property(self, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func celebrate() -> void:
	if _pulse:
		_pulse.kill()
	highlight = 1.0
	_win = 1.0
	flash()
	_pulse = create_tween().set_loops(3)
	_pulse.tween_property(self, "scale", Vector2(1.12, 1.12), 0.18).set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)


func set_dim(on: bool) -> void:
	create_tween().tween_property(self, "modulate:a", 0.28 if on else 1.0, 0.18)


func reset() -> void:
	if _pulse:
		_pulse.kill()
	highlight = 0.0
	_win = 0.0
	scale = Vector2.ONE
	modulate.a = 1.0
