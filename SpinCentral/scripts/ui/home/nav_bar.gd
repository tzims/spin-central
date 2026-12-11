class_name NavBar
extends Control
## The bar along the bottom of the home screen: one button per page. The current page's button
## is wider and raised, with its name; the others show just their icon. A red dot with a number
## shows when something is waiting there (a reward to collect, a new look unlocked).

signal selected(index: int)

const HEIGHT := 128.0
const STRETCH_ON := 1.7

var tabs: Array = [] ## [{"id", "name", "icon", "color"}]
var current := 0
var _buttons: Array[NavButton] = []
var _row: HBoxContainer


func _init(p_tabs: Array = []) -> void:
	tabs = p_tabs
	custom_minimum_size.y = HEIGHT
	mouse_filter = MOUSE_FILTER_STOP


func _ready() -> void:
	_row = HBoxContainer.new()
	_row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_row.offset_top = 10
	_row.add_theme_constant_override("separation", 4)
	add_child(_row)
	for i in tabs.size():
		var b := NavButton.new(tabs[i])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = STRETCH_ON if i == current else 1.0
		b.on = 1.0 if i == current else 0.0
		b.tapped.connect(func() -> void: selected.emit(i))
		b.set_meta("tour", "nav_" + String(tabs[i]["id"]))
		_row.add_child(b)
		_buttons.append(b)


func select(i: int, animate: bool = true) -> void:
	current = i
	for k in _buttons.size():
		var b := _buttons[k]
		var target := 1.0 if k == i else 0.0
		if not animate:
			b.on = target
			b.size_flags_stretch_ratio = lerpf(1.0, STRETCH_ON, target)
			b.queue_redraw()
			continue
		var tw := b.create_tween().set_parallel()
		tw.tween_property(b, "on", target, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "size_flags_stretch_ratio", lerpf(1.0, STRETCH_ON, target), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_dot(i: int, n: int) -> void:
	if i < _buttons.size() and _buttons[i].dot != n:
		_buttons[i].dot = n
		_buttons[i].queue_redraw()


func button_rect(i: int) -> Rect2:
	return _buttons[i].get_global_rect() if i < _buttons.size() else Rect2()


func _draw() -> void:
	# a frosted strip with a soft top edge
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.05, 0.055, 0.07, 0.96))
	draw_rect(Rect2(0, 0, size.x, 2), Color(1, 1, 1, 0.1))
	for k in 6:
		draw_rect(Rect2(0, -k * 3.0 - 3.0, size.x, 3.0), Color(0, 0, 0, 0.05 * (6 - k) / 6.0))
