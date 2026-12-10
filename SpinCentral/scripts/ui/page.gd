class_name Page
extends Control
## A full screen opened from the lobby (Profile, Friends, Club): a header with a back button,
## optional tabs, and a scrolling body. Subclasses fill `body` in build().

signal back_requested

var title := ""
var body: VBoxContainer
var header_right: HBoxContainer
var _scroll: ScrollContainer
var _tabs: HBoxContainer
var _tab_buttons: Array[Button] = []
var tab := 0


func _ready() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var back := IconButton.new("back", 64)
	back.pressed.connect(func() -> void: back_requested.emit())
	head.add_child(back)
	head.add_child(UIKit.label(title, 40, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	header_right = HBoxContainer.new()
	header_right.add_theme_constant_override("separation", 10)
	head.add_child(header_right)
	v.add_child(head)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	_tabs.visible = false
	v.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.get_v_scroll_bar().value_changed.connect(func(px: float) -> void:
		get_tree().call_group("ui_root", "set_parallax", px))
	v.add_child(_scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 22)
	_scroll.add_child(body)
	build()


## Override: fill `body`.
func build() -> void:
	pass


## Shows a row of tabs; on_select(index) runs when one is tapped (and once now for `start`).
func set_tabs(names: Array, on_select: Callable, start: int = 0) -> void:
	for b in _tab_buttons:
		b.queue_free()
	_tab_buttons.clear()
	_tabs.visible = true
	for i in names.size():
		var b := UIKit.button(String(names[i]), 22, false, UIKit.CYAN)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 62
		b.pressed.connect(func() -> void:
			if tab != i:
				_select(i, on_select))
		_tabs.add_child(b)
		_tab_buttons.append(b)
	_select(start, on_select)


func _select(i: int, on_select: Callable) -> void:
	tab = i
	for k in _tab_buttons.size():
		var on := k == i
		var fresh := UIKit.button(_tab_buttons[k].text, 22, on, UIKit.CYAN)
		for s in ["normal", "hover", "pressed"]:
			_tab_buttons[k].add_theme_stylebox_override(s, fresh.get_theme_stylebox(s))
		_tab_buttons[k].add_theme_color_override("font_color", UIKit.BG_DEEP if on else UIKit.TEXT)
		_tab_buttons[k].add_theme_color_override("font_hover_color", UIKit.BG_DEEP if on else UIKit.TEXT)
		fresh.free()
	_scroll.scroll_vertical = 0
	on_select.call(i)


## Puts a small count bubble on a tab (0 hides it).
func tab_badge(i: int, n: int) -> void:
	if i >= _tab_buttons.size():
		return
	var b := _tab_buttons[i]
	var base := b.text.split("  ")[0]
	b.text = base + ("  %d" % n if n > 0 else "")


func clear_body() -> void:
	for ch in body.get_children():
		ch.queue_free()


func toast(text: String) -> void:
	get_tree().call_group("ui_root", "show_toast", text)


func burst(at: Control) -> void:
	if is_instance_valid(at):
		get_tree().call_group("ui_root", "burst_at", at.get_global_rect().get_center())


# ---------------------------------------------------------------- shared widgets

static func card(accent: Color = UIKit.PURPLE, glow: bool = false) -> Array:
	var p := UIKit.panel(UIKit.PANEL, 28, Color(accent, 0.5), 22.0, Color(accent, 0.22) if glow else Color.TRANSPARENT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	return [p, v]


static func heading(text: String, right: String = "", right_color: Color = UIKit.TEXT_DIM) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_child(UIKit.label(text, 27, UIKit.TEXT, 900))
	h.add_child(UIKit.spacer())
	if right != "":
		h.add_child(UIKit.label(right, 21, right_color, 800))
	return h


static func chip(text: String, col: Color, size: int = 19) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", UIKit.box(Color(col, 0.14), 999, Color(col, 0.6), 2, Color.TRANSPARENT, 0, 7.0))
	c.add_child(UIKit.label(" %s " % text, size, col.lerp(Color.WHITE, 0.25), 800))
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	return c


static func wrap(text: String, size: int = 22, col: Color = UIKit.TEXT_DIM, weight: int = 600) -> Label:
	var l := UIKit.label(text, size, col, weight)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l


static func small_button(text: String, col: Color, primary: bool = true, width: float = 130.0) -> Button:
	var b := UIKit.button(text, 21, primary, col)
	if primary:
		b.add_theme_color_override("font_color", UIKit.BG_DEEP)
	b.custom_minimum_size = Vector2(width, 60)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	return b


## Makes any control tappable (with the lift effect).
static func tappable(c: Control, on_tap: Callable) -> void:
	UIKit.lift(c)
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("click")
			on_tap.call())


static func time_ago(t: int) -> String:
	var d := int(Time.get_unix_time_from_system()) - t
	if t <= 0:
		return ""
	if d < 120:
		return "just now"
	if d < 3600:
		return "%dm ago" % (d / 60)
	if d < 86400:
		return "%dh ago" % (d / 3600)
	return "%dd ago" % (d / 86400)
