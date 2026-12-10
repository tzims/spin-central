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


func setup(sym: int, cell: Vector2, is_blurred: bool = false, p_tier: int = 1, p_label: String = "") -> MagmaCell:
	symbol = sym
	tier = p_tier
	label = p_label
	blurred = is_blurred
	size = cell
	pivot_offset = size / 2.0
	mouse_filter = MOUSE_FILTER_IGNORE
	_t = randf() * 10.0
	set_process(not is_blurred)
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
	queue_redraw()


func radius() -> float:
	return minf(size.x * 0.44, size.y * 0.4)


func _draw() -> void:
	if symbol < 0:
		return
	var c := size / 2.0
	var col := MagmaArt.tier_color(tier) if symbol == MagmaMath.VAULT else MagmaArt.color(symbol)
	if _flash > 0.0:
		var k := 1.0 - _flash
		draw_circle(c, radius() * (0.8 + k * 0.9), Color(col, 0.25 * _flash))
		draw_arc(c, radius() * (0.9 + k * 1.1), 0, TAU, 40, Color(col.lightened(0.4), 0.9 * _flash), 3.0 + 5.0 * _flash, true)
	if _win > 0.0:
		var rr := radius() * 1.6
		for k in 10:
			var a0 := _t * 0.9 + TAU * k / 10.0
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a0 - 0.12), sin(a0 - 0.12)) * rr, c + Vector2(cos(a0 + 0.12), sin(a0 + 0.12)) * rr]), Color(col.lightened(0.4), 0.16 * _win))
	MagmaArt.draw_symbol(self, symbol, c, radius(), highlight, blurred, _t, tier, label)


func land() -> void:
	scale = Vector2(1.1, 0.86)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if symbol >= MagmaMath.EMBER:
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
