class_name AgeGate
extends Control
## First-launch 18+ check. Asks for a date of birth (a neutral question, rather than "Are you
## 18?") before any account is created. Players under 18 are kept out on this device.

signal passed

const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

var _day: OptionButton
var _month: OptionButton
var _year: OptionButton
var _go: Button
var _error: Label
var _years: Array[int] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if GameState.settings.get("age_blocked", false):
		_show_blocked()
		return
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 34)
	col.custom_minimum_size.x = 640
	center.add_child(col)
	var title := HBoxContainer.new()
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIKit.glow(UIKit.label("SPIN", 76, UIKit.TEXT, 800), UIKit.PINK, 18))
	title.add_child(UIKit.spacer(false, 16))
	title.add_child(UIKit.glow(UIKit.label("CENTRAL", 76, UIKit.CYAN, 300), UIKit.CYAN, 12))
	col.add_child(title)

	var card := UIKit.panel(UIKit.PANEL, 30, UIKit.GLASS_EDGE, 30.0)
	col.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	card.add_child(v)
	v.add_child(UIKit.label("Welcome", 40, UIKit.TEXT, 800))
	var intro := UIKit.label("Spin Central is for adults aged 18 and over. Please enter your date of birth to continue.", 25, UIKit.TEXT_DIM, 500)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(intro)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_day = _picker("Day", range(1, 32).map(func(d: int) -> String: return str(d)))
	_month = _picker("Month", MONTHS)
	var this_year: int = Time.get_date_dict_from_system()["year"]
	for y in range(this_year, this_year - 101, -1):
		_years.append(y)
	_year = _picker("Year", _years.map(func(y: int) -> String: return str(y)))
	_day.size_flags_stretch_ratio = 0.8
	_month.size_flags_stretch_ratio = 1.5
	_year.size_flags_stretch_ratio = 1.0
	for p in [_day, _month, _year]:
		row.add_child(p)
	v.add_child(row)

	_error = UIKit.label("", 23, Color("ff8a8a"), 600)
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_error)
	_go = UIKit.button("CONTINUE", 32, true, UIKit.PINK)
	_go.custom_minimum_size.y = 84
	_go.disabled = true
	_go.pressed.connect(_submit)
	v.add_child(_go)
	var note := UIKit.label("Virtual coins only. Coins have no cash value and there are no real-money prizes.", 20, Color(UIKit.TEXT_DIM, 0.75), 500, HORIZONTAL_ALIGNMENT_CENTER)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(note)
	_debug_fill.call_deferred()


func _picker(placeholder: String, items: Array) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = FOCUS_NONE
	o.size_flags_horizontal = SIZE_EXPAND_FILL
	o.custom_minimum_size.y = 76
	o.fit_to_longest_item = false
	o.add_item(placeholder)
	o.set_item_disabled(0, true)
	for it in items:
		o.add_item(String(it))
	o.select(0)
	o.item_selected.connect(func(_i: int) -> void: _update())
	return o


func _update() -> void:
	_error.text = ""
	_go.disabled = _day.selected <= 0 or _month.selected <= 0 or _year.selected <= 0


func _submit() -> void:
	if _go.disabled:
		return
	var result := GameState.confirm_age(_years[_year.selected - 1], _month.selected, _day.selected)
	match result:
		"ok":
			Sfx.play("levelup")
			passed.emit()
		"bad_date":
			Sfx.play("deny")
			_error.text = "That date doesn't look right. Please check it."
		"under_age":
			for ch in get_children():
				ch.queue_free()
			_show_blocked()


func _show_blocked() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var card := UIKit.panel(UIKit.PANEL, 30, UIKit.GLASS_EDGE, 34.0)
	card.custom_minimum_size.x = 620
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	card.add_child(v)
	v.add_child(UIKit.label("Sorry", 42, UIKit.TEXT, 800))
	var t := UIKit.label("Spin Central is only for players aged 18 and over, so you can't play on this device.", 26, UIKit.TEXT_DIM, 500)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)


## Test builds: --age_dob=YYYY-MM-DD fills the form and presses Continue after a moment.
func _debug_fill() -> void:
	if not OS.is_debug_build():
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--age_dob="):
			var p := a.substr(10).split("-")
			if p.size() != 3:
				return
			_year.select(_years.find(int(p[0])) + 1)
			_month.select(int(p[1]))
			_day.select(int(p[2]))
			_update()
			await get_tree().create_timer(1.6).timeout
			_submit()
