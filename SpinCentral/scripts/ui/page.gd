class_name Page
extends Control
## A full screen: a header (with a back button unless it's one of the home screen's pages),
## an optional `top` area, optional tabs, and a scrolling body. Subclasses fill `body` in build().

signal back_requested

var title := ""
var embedded := false ## a home screen page: no back button
var title_control: Control ## shown instead of the title text when set
var body: VBoxContainer
var top: VBoxContainer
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
	if not embedded:
		var back := IconButton.new("back", 64)
		back.pressed.connect(func() -> void: back_requested.emit())
		head.add_child(back)
	if title_control:
		head.add_child(title_control)
	else:
		head.add_child(UIKit.glow(UIKit.label(title, 40, UIKit.TEXT, 900), UIKit.CYAN, 6) if embedded else UIKit.label(title, 40, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	header_right = HBoxContainer.new()
	header_right.add_theme_constant_override("separation", 10)
	head.add_child(header_right)
	head.custom_minimum_size.y = 64
	v.add_child(head)
	top = VBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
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
		var many := names.size() >= 5 # five or more tabs only fit with smaller text
		var b := UIKit.button(String(names[i]), (16 if names.size() >= 6 else 18) if many else 22, false, UIKit.CYAN)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 62
		b.clip_text = many
		if many:
			b.add_theme_constant_override("h_separation", 0)
			for s in ["normal", "hover", "pressed", "disabled", "focus"]:
				var sb := b.get_theme_stylebox(s).duplicate() as StyleBox
				sb.content_margin_left = 4
				sb.content_margin_right = 4
				b.add_theme_stylebox_override(s, sb)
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
			var sb := fresh.get_theme_stylebox(s).duplicate() as StyleBox
			if _tab_buttons[k].clip_text:
				sb.content_margin_left = 4
				sb.content_margin_right = 4
			_tab_buttons[k].add_theme_stylebox_override(s, sb)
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


## Makes any control tappable (with the lift effect). The tap counts when the finger lifts
## without having moved, so scrolling or swiping across it never opens it by accident.
static func tappable(c: Control, on_tap: Callable) -> void:
	UIKit.lift(c)
	var st := {"down": false, "at": Vector2.ZERO}
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				st["down"] = true
				st["at"] = e.global_position
			elif st["down"]:
				st["down"] = false
				if e.global_position.distance_to(st["at"]) < TAP_SLOP and c.get_global_rect().has_point(e.global_position):
					Sfx.play("click")
					on_tap.call()
		elif e is InputEventMouseMotion and st["down"]:
			if e.global_position.distance_to(st["at"]) > TAP_SLOP:
				st["down"] = false)


const TAP_SLOP := 24.0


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
