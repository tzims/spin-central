class_name Modal
extends Control
## Centered card over a dimmed backdrop. Add your widgets to `content`.

signal closed

var content: VBoxContainer
var _title := ""
var _width := 620.0
var _panel: PanelContainer
var _closing := false
var _scroll: ScrollContainer
## A locked modal has no close button and ignores taps outside it (it closes itself when done).
var locked := false


static func open(host: Node, title: String, width: float = 620.0, p_locked: bool = false) -> Modal:
	var m := Modal.new()
	m._title = title
	m._width = width
	m.locked = p_locked
	host.add_child(m)
	return m


func _ready() -> void:
	add_to_group("modal_open") # the home screen doesn't swipe pages while a pop-up is open
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.035, 0.78)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and not locked:
			# a tap outside while typing just hides the keyboard, so a half-filled form isn't lost
			var f := get_viewport().gui_get_focus_owner()
			if f is LineEdit or f is TextEdit:
				f.release_focus()
				return
			close())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = UIKit.panel(Color(0.13, 0.14, 0.17, 0.8), 32, UIKit.GLASS_EDGE, 28.0)
	_panel.custom_minimum_size.x = _width
	center.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UIKit.label(_title, 38, UIKit.TEXT, 800))
	head.add_child(UIKit.spacer())
	if not locked:
		var x := IconButton.new("close", 56)
		x.pressed.connect(close)
		head.add_child(x)
	v.add_child(head)
	# Tall content scrolls inside the card instead of running off the screen.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	v.add_child(_scroll)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.minimum_size_changed.connect(_fit)
	_scroll.add_child(content)
	modulate.a = 0.0
	_panel.scale = Vector2(0.92, 0.92)
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size / 2.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fit() -> void:
	if not is_inside_tree():
		return
	var kb := float(DisplayServer.virtual_keyboard_get_height()) if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0.0
	var max_h := get_viewport_rect().size.y - 330.0 - kb / maxf(get_viewport().get_final_transform().get_scale().y, 0.01)
	_scroll.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, max_h)


## Scrolls the card so `c` (an error line, say) is in view.
func show_control(c: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(c) and is_instance_valid(_scroll):
		_scroll.ensure_control_visible(c)


func close() -> void:
	if _closing:
		return
	_closing = true
	remove_from_group("modal_open")
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)
	closed.emit()


## Text paragraph that wraps inside the modal.
func add_text(text: String, size: int = 26, color: Color = UIKit.TEXT_DIM) -> Label:
	var l := UIKit.label(text, size, color, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _width - 60.0
	content.add_child(l)
	return l
