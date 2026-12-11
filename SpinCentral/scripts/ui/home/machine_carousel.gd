class_name MachineCarousel
extends Control
## The machine slider on the Play page: one big card per machine, swiped left and right, with
## the neighbours peeking in at the sides. Machines still locked show a frosted preview and what
## it takes to open them.

signal changed(index: int)

const GAP := 26.0
const CARD_W := 0.8 ## of the slider's width

var machines: Array = []
var index := 0
var _cards: Array[Control] = []
var _pos := 0.0 ## the card in the middle (fractional while moving)
var _press := false
var _drag := false
var _start := Vector2.ZERO
var _start_pos := 0.0
var _vel := 0.0
var _last_x := 0.0
var _last_t := 0
var _tw: Tween


func _init(p_machines: Array = [], start: int = 0) -> void:
	machines = p_machines
	index = start
	_pos = start
	clip_contents = false
	mouse_filter = MOUSE_FILTER_STOP


func _ready() -> void:
	add_to_group("swipe_block") # the home screen leaves swipes here to the slider
	for m in machines:
		var card := _card(m)
		add_child(card)
		_cards.append(card)
	resized.connect(_layout)
	_layout()


func _card_w() -> float:
	return size.x * CARD_W


func _layout() -> void:
	var w := _card_w()
	for i in _cards.size():
		var d := i - _pos
		var card := _cards[i]
		card.size = Vector2(w, size.y)
		card.position = Vector2(size.x / 2.0 - w / 2.0 + d * (w + GAP), 0)
		card.pivot_offset = card.size / 2.0
		var k := minf(absf(d), 1.0)
		card.scale = Vector2.ONE * lerpf(1.0, 0.88, k)
		card.modulate = Color(1, 1, 1, 1).lerp(Color(0.6, 0.6, 0.68, 0.85), k)
		card.visible = absf(d) < 2.0
		# only the card in the middle animates; the dimmed neighbours hold still
		var pv: Control = card.get_meta("preview")
		pv.set_process(absf(d) < 0.5)


func go(i: int, animate: bool = true) -> void:
	i = clampi(i, 0, machines.size() - 1)
	var moved := i != index
	index = i
	if _tw:
		_tw.kill()
	if animate:
		_tw = create_tween()
		_tw.tween_method(func(v: float) -> void:
			_pos = v
			_layout(), _pos, float(i), 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_pos = i
		_layout()
	if moved:
		Sfx.play("swipe")
		changed.emit(i)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = true
			_drag = false
			_start = e.global_position
			_start_pos = _pos
			_last_x = e.global_position.x
			_last_t = Time.get_ticks_usec()
			_vel = 0.0
			if _tw:
				_tw.kill()
		elif _press:
			_press = false
			if _drag:
				_settle()
			else:
				_tap(e.global_position)
	elif e is InputEventMouseMotion and _press:
		var dx: float = e.global_position.x - _start.x
		if not _drag and absf(dx) > 16.0:
			_drag = true
		if _drag:
			var now := Time.get_ticks_usec()
			_vel = lerpf(_vel, (e.global_position.x - _last_x) / maxf(0.001, (now - _last_t) / 1000000.0), 0.4)
			_last_x = e.global_position.x
			_last_t = now
			var p := _start_pos - dx / (_card_w() + GAP)
			if p < 0.0:
				p *= 0.3
			elif p > machines.size() - 1:
				p = machines.size() - 1 + (p - (machines.size() - 1)) * 0.3
			_pos = p
			_layout()


func _settle() -> void:
	var target := int(roundf(_pos))
	if _vel < -700.0 and _pos > index - 0.5:
		target = index + 1
	elif _vel > 700.0 and _pos < index + 0.5:
		target = index - 1
	target = clampi(target, 0, machines.size() - 1)
	if target == index:
		go(index) # spring back
	else:
		go(target)


func _tap(at: Vector2) -> void:
	for i in _cards.size():
		if _cards[i].visible and _cards[i].get_global_rect().has_point(at):
			if i != index:
				go(i)
			else:
				Sfx.play("click")
				activate(i)
			return


## Tapping the middle card: play it, or look closer at a locked one.
func activate(i: int) -> void:
	var m: Dictionary = machines[i]
	var root := get_tree().get_first_node_in_group("ui_root")
	if Machines.is_open(m):
		root.open_machine(m["id"])
	else:
		PlayTab.show_teaser(root, m)


func _card(m: Dictionary) -> Control:
	var col: Color = m["color"]
	var open := Machines.is_open(m)
	var card := PanelContainer.new()
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UIKit.box(UIKit.PANEL, 34, Color(col, 0.75 if open else 0.35), 3 if open else 2, Color(col, 0.3 if open else 0.0), 18, 22.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(v)
	var preview: Control
	if open:
		preview = MagmaPreview.new() if m["id"] == MagmaMath.MACHINE_ID else MiniPreview.new()
	else:
		preview = LockedPreview.new(m, true)
	preview.size_flags_vertical = SIZE_EXPAND_FILL
	preview.custom_minimum_size.y = 220
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(preview)
	card.set_meta("preview", preview)
	var name := String(m["name"]) if m["name"] != "???" else "MYSTERY MACHINE"
	var nl := UIKit.glow(UIKit.label(name, 48, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER), col, 16)
	nl.clip_text = true
	v.add_child(nl)
	var tl := UIKit.label(String(m["tagline"]), 21, UIKit.TEXT_DIM, 600, HORIZONTAL_ALIGNMENT_CENTER)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tl)
	var spins := GameState.machine_spins(String(m["id"])) if open else 0
	if spins > 0:
		# once played, the card shows mastery progress (it used to sit under the bet on the machine)
		var lv := GameState.mastery(String(m["id"]))
		var steps: Array = Economy.MASTERY_SPINS
		if lv >= steps.size():
			v.add_child(UIKit.label("MASTERY %d · MAX" % lv, 20, UIKit.GOLD, 900, HORIZONTAL_ALIGNMENT_CENTER))
		else:
			var from := int(steps[lv - 1])
			var to := int(steps[lv])
			v.add_child(MilestoneCard.mini_bar(spins - from, to - from, "Mastery %d · %s spins to level %d" % [lv, UIKit.fmt(to - spins), lv + 1], col))
	elif open:
		var chips := HBoxContainer.new()
		chips.alignment = BoxContainer.ALIGNMENT_CENTER
		chips.add_theme_constant_override("separation", 8)
		for c in m.get("chips", []):
			chips.add_child(Page.chip(c[0], c[1], 17))
		v.add_child(chips)
	else:
		for r in Machines.requirements(m):
			if r["done"]:
				v.add_child(UIKit.label("✓ " + String(r["text"]), 18, UIKit.CYAN, 800, HORIZONTAL_ALIGNMENT_CENTER))
			else:
				v.add_child(MilestoneCard.mini_bar(int(r["have"]), int(r["need"]), r["text"], col))
	for ch in v.get_children():
		if ch is Control:
			(ch as Control).mouse_filter = MOUSE_FILTER_IGNORE
	return card
