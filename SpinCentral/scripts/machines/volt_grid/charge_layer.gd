class_name ChargeLayer
extends Control
## Draws charged cells: a glowing frame plus an x2 / x3 / x5 badge.

const LEVEL_COLORS := [Color.TRANSPARENT, UIKit.CYAN, UIKit.PURPLE, UIKit.PINK]

var board: VoltBoard
var charges: Array = []
var _pop: Array = []
var _t := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	charges.resize(VoltMath.CELLS)
	charges.fill(0)
	_pop.resize(VoltMath.CELLS)
	_pop.fill(0.0)


func set_charges(arr: Array, animate: bool) -> void:
	for i in VoltMath.CELLS:
		if animate and int(arr[i]) > int(charges[i]):
			_pop[i] = 1.0
	charges = arr.duplicate()
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	for i in VoltMath.CELLS:
		_pop[i] = maxf(0.0, _pop[i] - delta * 2.5)
	queue_redraw()


func _draw() -> void:
	var f := UIKit.font(900)
	for i in VoltMath.CELLS:
		var lvl := int(charges[i])
		if lvl <= 0:
			continue
		var col: Color = LEVEL_COLORS[lvl]
		var pop: float = _pop[i]
		var pulse := 0.55 + 0.45 * sin(_t * 4.0 + i * 0.7)
		var r := board.cell_rect(i).grow(3.0 + pop * 8.0)
		var frame := UIKit.box(Color.TRANSPARENT, 20, Color(col, 0.65 + 0.35 * pulse), 4, Color(col, 0.35 * pulse + pop * 0.5), 12)
		frame.draw_center = false
		draw_style_box(frame, r)
		var label := "x%d" % VoltMath.CHARGE_VALUES[lvl]
		var fs := 24
		var bw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 18.0
		var badge := Rect2(Vector2(r.end.x - bw - 6.0, r.end.y - 36.0), Vector2(bw, 30))
		if pop > 0.0:
			badge = badge.grow(pop * 6.0)
		draw_style_box(UIKit.box(col, 999, Color.WHITE, 2, Color(col, 0.6), 8), badge)
		UIKit.draw_text_centered(self, label, badge.get_center(), fs, UIKit.BG_DEEP)
