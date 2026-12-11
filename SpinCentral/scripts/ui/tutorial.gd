class_name Tutorial
extends Control
## The first-launch tour: dims the screen, lights up one part at a time with a short note, and
## walks a new player round the lobby (coins, level, the Starter Mission, machines, every page)
## and then Volt Grid (board, bet, autospin, rules, styles, missions) until their first spin.
## Parts of the screen are found by their "tour" tag (set_meta("tour", ...)), so the screens
## don't need to know about the tour. It can be skipped, and replayed from the menu.

static var active := false

const PAD := 10.0
const DIM := Color(0.0, 0.01, 0.03, 0.72)

## tag: the part to light up ("" for none). action: true when the player taps it to go on.
## page: the home page to show first.
var steps := [
	{"tag": "", "title": "Welcome to Spin Central!", "text": "Here are %s free coins to start. Let's take a quick look around." % UIKit.fmt(Economy.STARTING_COINS), "next": "LET'S GO"},
	{"tag": "coins", "title": "Your coins", "text": "Tap + for the shop, and for free coins when you run low."},
	{"tag": "level", "title": "Your level", "text": "Every spin earns XP. Levels unlock bigger bets, new machines and styles."},
	{"tag": "starter", "title": "Your first goal", "text": "Reach level %d for %s coins and %d free spins on Magma Vaults. Clubs open too!" % [Economy.STARTER_MISSION_LEVEL, UIKit.fmt(Economy.STARTER_MISSION_COINS), Economy.STARTER_MISSION_TOKENS]},
	{"tag": "machines", "title": "Machines", "text": "Swipe to browse. New machines open as you level up."},
	{"tag": "nav_library", "page": "library", "title": "Library", "text": "Every game in one place: search, filter and favourite."},
	{"tag": "nav_customise", "page": "customise", "title": "Customise", "text": "Banners, frames, titles, badges and machine styles. Show off what you've earned."},
	{"tag": "nav_club", "page": "club", "title": "Clubs and friends", "text": "From level %d, team up and win the weekly Club Spinoff. Add friends and send free gifts." % Economy.CLUB_LEVEL},
	{"tag": "nav_rewards", "page": "rewards", "title": "Rewards", "text": "Daily reward, missions, leaderboards and mastery. Come back every day!"},
	{"tag": "menu", "page": "play", "title": "Menu", "text": "Your profile, achievements, sound and settings. You can replay this tour here."},
	{"tag": "play", "page": "play", "title": "Let's play!", "text": "Tap PLAY to start on Volt Grid.", "action": true},
	{"tag": "board", "title": "Volt Grid", "text": "Link 4 or more touching symbols to win. Land 4 Volt Cores for Overload free spins."},
	{"tag": "bet", "title": "Your bet", "text": "Bigger bets win bigger. Higher bets open as you level up."},
	{"tag": "auto", "title": "Autospin", "text": "Plays %d spins for you. Tap again to stop." % MachineScreen.AUTO_SPINS},
	{"tag": "rules", "title": "How to play", "text": "Every machine's rules, features and prizes."},
	{"tag": "style", "title": "Styles", "text": "Give any machine a whole new look."},
	{"tag": "missions", "title": "Missions", "text": "Today's missions and the weekly leaderboard show here."},
	{"tag": "spin", "title": "Spin!", "text": "Tap SPIN to play. Good luck!", "action": true},
]

var _i := -1
var _target: Control
var _hole := Rect2()
var _t := 0.0
var _wait := 0.0
var _bubble: PanelContainer
var _title: Label
var _text: Label
var _count: Label
var _next: Button
var _hint: Label
var _from := 0


## Starts the tour on top of `root` (the app's main node).
static func start(root: Control, from: int = 0) -> Tutorial:
	var t := Tutorial.new()
	t._from = from
	root.add_child(t)
	return t


func _ready() -> void:
	active = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 90
	_build_bubble()
	_go(_from)


func _exit_tree() -> void:
	active = false


func _build_bubble() -> void:
	_bubble = PanelContainer.new()
	_bubble.add_theme_stylebox_override("panel", UIKit.box(Color(0.07, 0.08, 0.11, 0.97), 26, Color(UIKit.GOLD, 0.85), 3, Color(UIKit.GOLD, 0.25), 16, 22.0))
	_bubble.custom_minimum_size.x = 620
	_bubble.mouse_filter = MOUSE_FILTER_STOP
	add_child(_bubble)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_bubble.add_child(v)
	var head := HBoxContainer.new()
	_title = UIKit.label("", 30, UIKit.GOLD, 900)
	head.add_child(_title)
	head.add_child(UIKit.spacer())
	_count = UIKit.label("", 18, UIKit.TEXT_DIM, 800)
	head.add_child(_count)
	v.add_child(head)
	_text = UIKit.label("", 24, UIKit.TEXT, 700)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 570
	v.add_child(_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var skip := UIKit.button("SKIP TOUR", 20, false, UIKit.TEXT_DIM)
	skip.custom_minimum_size = Vector2(170, 60)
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
	_title.text = String(s["title"])
	_text.text = String(s["text"])
	_count.text = "%d / %d" % [i + 1, steps.size()]
	var action: bool = s.get("action", false)
	_next.visible = not action
	_next.text = String(s.get("next", "NEXT"))
	_hint.visible = action
	_hint.text = "TAP IT ›" if action else ""
	_bubble.modulate.a = 0.0
	Sfx.play("click", 1.2, -6.0)


## The visible part of the screen carrying `tag`, if it's there yet.
func _find(tag: String) -> Control:
	for n in get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if c.has_meta("tour") and String(c.get_meta("tour")) == tag and c.is_visible_in_tree():
			var r := c.get_global_rect()
			if r.size.x > 4.0 and r.intersects(get_viewport_rect()):
				return c
	return null


func _process(delta: float) -> void:
	_t += delta
	var s: Dictionary = steps[_i]
	var tag := String(s["tag"])
	if tag == "":
		_hole = Rect2()
	else:
		if _target == null or not is_instance_valid(_target) or not _target.is_visible_in_tree():
			_target = _find(tag)
			if _target == null:
				# the screen is still changing (a page sliding in, a machine opening): wait a
				# little, and move on if the part never turns up
				_wait += delta
				_bubble.modulate.a = 0.0
				if _wait > 4.0:
					_go(_i + 1)
				queue_redraw()
				return
		var r := _target.get_global_rect()
		r = Rect2(r.position - global_position, r.size).grow(PAD)
		_hole = Rect2(_hole.position.lerp(r.position, 0.35), _hole.size.lerp(r.size, 0.35)) if _hole.has_area() else r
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
	if s.get("action", false) and _target != null and _hole.has_point(at):
		_tap_target()


## Presses the lit-up button for the player and goes on.
func _tap_target() -> void:
	var target := _target
	var last := _i == steps.size() - 1
	if last:
		_finish()
	else:
		_go(_i + 1)
	if is_instance_valid(target) and target.has_signal("pressed"):
		target.emit_signal("pressed")


func _finish() -> void:
	GameState.set_setting("tour_done", true)
	active = false
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)
