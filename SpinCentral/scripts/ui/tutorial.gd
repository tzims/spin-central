class_name Tutorial
extends Control
## The guided tour, in three short parts so a new player is spinning within a few taps:
##   "first":   the first launch. Welcome, the Starter Mission, PLAY, then their first SPIN.
##   "machine": after a few spins. Bet, autospin, How to Play, styles and the mission strip.
##   "lobby":   the first time they come back to the lobby. Level, menu and every home page.
## It dims the screen and lights up one part at a time with a short note. Parts of the screen are
## found by their tour tag (Tutorial.tag()), so screens don't need to know about the tour. Every
## part can be skipped, and the menu can replay it.

static var current: Tutorial

const PAD := 10.0
const DIM := Color(0.0, 0.01, 0.03, 0.72)
const PARTS := {"first": "tour_done", "machine": "tour_machine_done", "lobby": "tour_lobby_done"}

var part := "first"
## tag: the part to light up ("" for none). action: the player taps it to go on.
## page: the home page to show first.
var steps := []
var _i := -1
var _target: Control
var _hole := Rect2()
var _t := 0.0
var _wait := 0.0
var _bubble: PanelContainer
var _title: Label
var _text: Label
var _next: Button
var _hint: Label


static func is_active() -> bool:
	return is_instance_valid(current) and not current.is_queued_for_deletion()


## Marks a part of the screen the tour can point at.
static func tag(c: Control, id: String) -> void:
	c.set_meta("tour", id)
	c.add_to_group("tour")


## True once the player has seen (or skipped) that part of the tour.
static func seen(p: String) -> bool:
	return bool(GameState.settings.get(PARTS[p], false))


## Starts a part of the tour on top of `root` (the app's main node).
static func start(root: Control, p: String = "first") -> Tutorial:
	if is_active():
		current.queue_free()
	var t := Tutorial.new()
	t.part = p
	current = t
	root.add_child(t)
	return t


static func _steps_for(p: String) -> Array:
	match p:
		"first":
			var s := [{"tag": "", "title": "Welcome to Spin Central!", "text": "Here are %s free coins to start." % UIKit.fmt(Economy.STARTING_COINS), "next": "LET'S GO"}]
			if GameState.starter_mission_open():
				s.append({"tag": "starter", "title": "Your first goal", "text": "Reach level %d for %s coins and %d Magma Vaults free spins!" % [Economy.STARTER_MISSION_LEVEL, UIKit.fmt(Economy.STARTER_MISSION_COINS), Economy.STARTER_MISSION_TOKENS]})
			s.append({"tag": "play", "page": "play", "title": "Let's play!", "text": "Tap PLAY to start on Volt Grid.", "action": "volt"})
			s.append({"tag": "spin", "title": "Spin!", "text": "Link 4 or more touching gems to win. Volt Cores are wild. Tap SPIN!", "action": "press"})
			return s
		"machine":
			return [
				{"tag": "bet", "title": "Your bet", "text": "Bigger bets win bigger. Higher bets open as you level up."},
				{"tag": "auto", "title": "Autospin", "text": "Plays %d spins for you. Tap again to stop." % MachineScreen.AUTO_SPINS},
				{"tag": "rules", "title": "How to play", "text": "Rules, features and prizes for every machine."},
				{"tag": "style", "title": "Styles", "text": "Give any machine a whole new look."},
				{"tag": "missions", "title": "Missions", "text": "Today's missions and the weekly leaderboard show here."},
			]
		_:
			return [
				{"tag": "level", "page": "play", "title": "A quick look around", "text": "Every spin earns XP. Levels unlock bigger bets, machines and styles."},
				{"tag": "nav_library", "page": "library", "title": "Library", "text": "Every game in one place."},
				{"tag": "nav_customise", "page": "customise", "title": "Customise", "text": "Pictures, banners, frames, titles, badges and styles. Show off what you've earned."},
				{"tag": "nav_club", "page": "club", "title": "Clubs and friends", "text": "From level %d, team up for the weekly Club Spinoff. Send friends free gifts." % Economy.CLUB_LEVEL},
				{"tag": "nav_rewards", "page": "rewards", "title": "Rewards", "text": "Daily reward, missions and leaderboards. Come back every day!"},
				{"tag": "menu", "page": "play", "title": "Menu", "text": "Profile, achievements, sound and settings. Replay this tour here."},
			]


func _ready() -> void:
	steps = Tutorial._steps_for(part)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 90
	_build_bubble()
	_go(0)


func _build_bubble() -> void:
	_bubble = PanelContainer.new()
	_bubble.add_theme_stylebox_override("panel", UIKit.box(Color(0.07, 0.08, 0.11, 0.97), 26, Color(UIKit.GOLD, 0.85), 3, Color(UIKit.GOLD, 0.25), 16, 22.0))
	_bubble.custom_minimum_size.x = 620
	_bubble.mouse_filter = MOUSE_FILTER_STOP
	add_child(_bubble)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_bubble.add_child(v)
	_title = UIKit.label("", 30, UIKit.GOLD, 900)
	v.add_child(_title)
	_text = UIKit.label("", 24, UIKit.TEXT, 700)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 570
	v.add_child(_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var skip := UIKit.button("SKIP", 20, false, UIKit.TEXT_DIM)
	skip.custom_minimum_size = Vector2(130, 60)
	skip.pressed.connect(_finish)
	row.add_child(skip)
	row.add_child(UIKit.spacer())
	_hint = UIKit.label("", 21, UIKit.GOLD, 900)
	_hint.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(_hint)
	_next = UIKit.button("NEXT", 26, true, UIKit.GOLD)
	_next.add_theme_color_override("font_color", UIKit.BG_DEEP)
	_next.custom_minimum_size = Vector2(190, 64)
	_next.pressed.connect(func() -> void: _go(_i + 1))
	row.add_child(_next)
	v.add_child(row)


func _go(i: int) -> void:
	if i >= steps.size():
		_finish()
		return
	_i = i
	var s: Dictionary = steps[i]
	if s.has("page"):
		get_tree().call_group("home_screen", "go_tab", String(s["page"]))
	_target = null
	_wait = 0.0
	_hole = Rect2()
	_title.text = String(s["title"])
	_text.text = String(s["text"])
	var action := s.has("action")
	_next.visible = not action
	_next.text = String(s.get("next", "DONE" if i == steps.size() - 1 else "NEXT"))
	_hint.visible = action
	_hint.text = "TAP IT ›"
	_bubble.modulate.a = 0.0
	Sfx.play("click", 1.2, -6.0)


## The visible part of the screen carrying `id`, if it's there yet.
func _find(id: String) -> Control:
	for n in get_tree().get_nodes_in_group("tour"):
		var c := n as Control
		if c and String(c.get_meta("tour", "")) == id and c.is_visible_in_tree():
			var r := c.get_global_rect()
			if r.size.x > 4.0 and r.intersects(get_viewport_rect()):
				return c
	return null


func _process(delta: float) -> void:
	_t += delta
	var s: Dictionary = steps[_i]
	var id := String(s["tag"])
	if id != "" and (_target == null or not is_instance_valid(_target) or not _target.is_visible_in_tree()):
		_target = _find(id)
	if _target == null:
		_hole = Rect2()
		_wait += delta
		# the screen may still be changing (a page sliding in, a machine opening); after half a
		# second the note shows in the middle anyway, and a tap step that never appears ends the part
		if id != "" and _wait < 0.5:
			_bubble.modulate.a = 0.0
			queue_redraw()
			return
		if s.has("action") and _wait > 6.0:
			_finish()
			return
	else:
		var r := _target.get_global_rect()
		r = Rect2(r.position - global_position, r.size).grow(PAD)
		var k := 1.0 - exp(-delta * 20.0)
		_hole = Rect2(_hole.position.lerp(r.position, k), _hole.size.lerp(r.size, k)) if _hole.has_area() else r
	_place_bubble()
	_bubble.modulate.a = minf(1.0, _bubble.modulate.a + delta * 5.0)
	queue_redraw()


## Where the lit-up part is on screen (for test runs).
func hole_center() -> Vector2:
	return get_global_transform_with_canvas() * _hole.get_center()


func _place_bubble() -> void:
	var vs := size
	var bs := _bubble.get_combined_minimum_size()
	_bubble.size = bs
	var x := (vs.x - bs.x) / 2.0
	var y := (vs.y - bs.y) / 2.0
	if _hole.has_area():
		if _hole.get_center().y < vs.y * 0.5:
			y = _hole.end.y + 26.0
		else:
			y = _hole.position.y - bs.y - 26.0
	_bubble.position = Vector2(x, clampf(y, 20.0, vs.y - bs.y - 20.0))


func _draw() -> void:
	var vr := Rect2(Vector2.ZERO, size)
	if not _hole.has_area():
		draw_rect(vr, DIM)
		return
	var h := _hole.intersection(vr)
	draw_rect(Rect2(0, 0, vr.size.x, h.position.y), DIM)
	draw_rect(Rect2(0, h.end.y, vr.size.x, vr.size.y - h.end.y), DIM)
	draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), DIM)
	draw_rect(Rect2(h.end.x, h.position.y, vr.size.x - h.end.x, h.size.y), DIM)
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	UIKit.draw_box(self, _hole.grow(2.0 + 4.0 * pulse), Color.TRANSPARENT, 24, Color(UIKit.GOLD, 0.55 + 0.45 * pulse), 4, Color(UIKit.GOLD, 0.35), 14)


func _gui_input(e: InputEvent) -> void:
	var press: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed)
	if not press:
		return
	accept_event()
	var s: Dictionary = steps[_i]
	var at: Vector2 = (e as InputEventMouseButton).position if e is InputEventMouseButton else (e as InputEventScreenTouch).position
	if s.has("action") and _target != null and _hole.has_point(at):
		_tap_target(String(s["action"]))


## Does what the lit-up button does, for the player, and goes on.
func _tap_target(action: String) -> void:
	var target := _target
	if _i == steps.size() - 1:
		_finish()
	else:
		_go(_i + 1)
	if action == "volt":
		# always Volt Grid, whatever machine the lobby slider was left on
		get_tree().call_group("ui_root", "open_machine", VoltMath.MACHINE_ID)
	elif is_instance_valid(target) and target.has_signal("pressed") and not (target is BaseButton and (target as BaseButton).disabled):
		target.emit_signal("pressed")


func _finish() -> void:
	GameState.set_setting(PARTS[part], true)
	set_process(false)
	mouse_filter = MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)
