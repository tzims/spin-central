class_name PlayTab
extends Control
## The middle page of the home screen, and the first thing players see: their club at the top
## (or what it takes to join one), the machine slider, one big PLAY button, and the next goal.

static var last_machine := 0

var _carousel: MachineCarousel
var _play: Button
var _club_box: VBoxContainer
var _emblem: ClubEmblem


func _ready() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 18)
	scroll.add_child(v)
	if GameState.starter_mission_open():
		var smc := StarterMissionCard.new()
		Tutorial.tag(smc, "starter")
		v.add_child(smc)
	_club_box = VBoxContainer.new()
	v.add_child(_club_box)
	_club_strip()

	var head := HBoxContainer.new()
	head.add_child(UIKit.label("CHOOSE A MACHINE", 24, UIKit.TEXT_DIM, 900))
	head.add_child(UIKit.spacer())
	var all := UIKit.label("SEE ALL  ›", 21, UIKit.BLUE, 900)
	head.add_child(all)
	Page.tappable(all, func() -> void: get_tree().call_group("home_screen", "go_tab", "library"))
	v.add_child(head)

	_carousel = MachineCarousel.new(Machines.shown(), clampi(PlayTab.last_machine, 0, Machines.shown().size() - 1))
	_carousel.custom_minimum_size.y = 640
	_carousel.size_flags_vertical = SIZE_EXPAND_FILL
	_carousel.changed.connect(_on_machine)
	Tutorial.tag(_carousel, "machines")
	v.add_child(_carousel)
	v.add_child(_dots())

	_play = UIKit.button("PLAY", 44, true, UIKit.GOLD)
	_play.custom_minimum_size.y = 112
	Tutorial.tag(_play, "play")
	_play.add_theme_color_override("font_color", UIKit.BG_DEEP)
	_play.add_theme_color_override("font_disabled_color", Color(UIKit.TEXT, 0.6))
	_play.pressed.connect(func() -> void: _carousel.activate(_carousel.index))
	v.add_child(_play)
	_breathe()
	if not GameState.starter_mission_open(): # the Starter Mission card is the goal until then
		v.add_child(MilestoneCard.new())
	v.add_child(UIKit.spacer(false, 10, true))
	_on_machine(_carousel.index)
	GameState.profile_changed.connect(_refresh_club)


## The PLAY button gently swells so the main thing to do is always obvious.
func _breathe() -> void:
	if GameState.reduce_motion():
		return
	_play.resized.connect(func() -> void: _play.pivot_offset = _play.size / 2.0)
	var tw := _play.create_tween().set_loops()
	tw.tween_property(_play, "scale", Vector2(1.025, 1.025), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_play, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE)


var _dot_row: HBoxContainer


func _dots() -> Control:
	_dot_row = HBoxContainer.new()
	_dot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_dot_row.add_theme_constant_override("separation", 10)
	for i in Machines.shown().size():
		var d := Control.new()
		d.custom_minimum_size = Vector2(16, 16)
		d.draw.connect(func() -> void:
			var on := i == _carousel.index
			var col: Color = Machines.shown()[i]["color"]
			UIKit.disc(d, d.size / 2.0, 8.0 if on else 5.0, col if on else Color(1, 1, 1, 0.25)))
		_dot_row.add_child(d)
	return _dot_row


func _on_machine(i: int) -> void:
	PlayTab.last_machine = i
	for d in _dot_row.get_children():
		(d as Control).queue_redraw()
	var m: Dictionary = Machines.shown()[i]
	var open := Machines.is_open(m)
	if open:
		_play.text = "PLAY"
		_play.disabled = false
	elif m["playable"]:
		_play.text = "OPENS AT LEVEL %d" % int(m["unlock_level"])
		_play.disabled = false # tapping shows what it takes
	else:
		_play.text = "COMING SOON · LV %d" % int(m["unlock_level"])
		_play.disabled = false
	var fresh := UIKit.button("", 44, open, UIKit.GOLD if open else UIKit.PURPLE)
	for s in ["normal", "hover", "pressed"]:
		_play.add_theme_stylebox_override(s, fresh.get_theme_stylebox(s))
	_play.add_theme_color_override("font_color", UIKit.BG_DEEP if open else UIKit.TEXT)
	_play.add_theme_font_size_override("font_size", 44 if open else 30)
	fresh.free()


# ---------------------------------------------------------------- club strip

func _refresh_club() -> void:
	if is_inside_tree():
		_club_strip()


func _club_strip() -> void:
	for ch in _club_box.get_children():
		ch.queue_free()
	var club := GameState.club()
	var strip := PanelContainer.new()
	var col := UIKit.CYAN
	strip.add_theme_stylebox_override("panel", UIKit.box(UIKit.PANEL, 26, Color(col, 0.55), 2, Color(col, 0.15), 10, 14.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	strip.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	if club["id"] != "":
		_emblem = ClubEmblem.new(0, 0, int(club["rank"]), 76.0)
		h.add_child(_emblem)
		var n := UIKit.label("%s  [%s]" % [club["name"], club["tag"]], 25, UIKit.TEXT, 900)
		n.clip_text = true
		v.add_child(n)
		var so: Dictionary = GameState.profile.get("spinoff", {})
		var mine := int(so.get("points", 0)) if so.get("club", "") == club["id"] else 0
		var line := UIKit.label("CLUB SPINOFF · you've scored %s this week" % UIKit.fmt(mine), 18, UIKit.TEXT_DIM, 800)
		line.clip_text = true
		v.add_child(line)
		var bar := MeterBar.new(12)
		bar.color_a = UIKit.CYAN
		bar.color_b = UIKit.MINT
		bar.max_value = 1.0
		bar.set_value(0.5, false)
		v.add_child(bar)
		h.add_child(v)
		h.add_child(UIKit.label("›", 44, UIKit.TEXT_DIM, 900))
		_load_spinoff(line, bar)
	elif GameState.level >= Economy.CLUB_LEVEL:
		var icon := _icon("shield", col)
		h.add_child(icon)
		v.add_child(UIKit.label("JOIN A CLUB", 26, UIKit.TEXT, 900))
		v.add_child(UIKit.label("Team up and win the weekly Club Spinoff", 19, UIKit.TEXT_DIM, 700))
		h.add_child(v)
		h.add_child(UIKit.label("›", 44, UIKit.TEXT_DIM, 900))
	elif GameState.starter_mission_open():
		return # the Starter Mission card already says clubs open at level 5
	else:
		var icon := _icon("shield", UIKit.TEXT_DIM, true)
		h.add_child(icon)
		v.add_child(UIKit.label("CLUBS OPEN AT LEVEL %d" % Economy.CLUB_LEVEL, 23, UIKit.TEXT, 900))
		var p := MilestoneCard.xp_towards(GameState.level, GameState.xp, Economy.CLUB_LEVEL)
		v.add_child(MilestoneCard.mini_bar(p[0], p[1], "%s XP to go" % UIKit.fmt(int(p[1]) - int(p[0])), UIKit.CYAN))
		h.add_child(v)
	Page.tappable(strip, func() -> void: get_tree().call_group("home_screen", "go_tab", "club"))
	_club_box.add_child(strip)


func _icon(kind: String, col: Color, lock: bool = false) -> Control:
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(76, 76)
	ic.mouse_filter = MOUSE_FILTER_IGNORE
	ic.draw.connect(func() -> void:
		var c := ic.size / 2.0
		UIKit.disc(ic, c, 36, Color(col, 0.16))
		BadgeArt.draw_icon(ic, kind, c, 24, col)
		if lock:
			UIKit.disc(ic, c + Vector2(22, 22), 15, UIKit.BG_DEEP)
			Glyph.draw_lock(ic, c + Vector2(22, 22), 10, UIKit.TEXT))
	return ic


func _load_spinoff(line: Label, bar: MeterBar) -> void:
	var res := await GameState.social_call("club_info")
	if not is_instance_valid(line) or not res.get("ok", false) or not res.has("spinoff"):
		return
	var so: Dictionary = res["spinoff"]
	if so.get("searching", false) or typeof(so.get("opp")) != TYPE_DICTIONARY:
		line.text = "SPINOFF · finding this week's opponent…"
		return
	var us := int(so.get("us", 0))
	var them := int(so["opp"].get("points", 0))
	line.text = "SPINOFF  %s  vs  %s  [%s]" % [UIKit.fmt(us), UIKit.fmt(them), String(so["opp"].get("tag", ""))]
	bar.set_value(float(us) / maxf(1.0, float(us + them)) if us + them > 0 else 0.5, true, 0.5)
	if _emblem and is_instance_valid(_emblem) and res.has("club"):
		_emblem.set_look(int(res["club"].get("emblem", 0)), int(res["club"].get("color", 0)))


# ---------------------------------------------------------------- locked machines

## A closer look at a locked machine: a bigger preview, what's coming and what it takes to open.
static func show_teaser(host: Node, m: Dictionary) -> void:
	var col: Color = m["color"]
	var md := Modal.open(host, m["name"] if m["name"] != "???" else "Mystery machine", 640)
	var peek := LockedPreview.new(m, true)
	peek.custom_minimum_size = Vector2(0, 300)
	md.content.add_child(peek)
	md.add_text(m["tagline"], 26, UIKit.TEXT)
	if m.has("hints"):
		var chips := HBoxContainer.new()
		chips.add_theme_constant_override("separation", 10)
		for h in m["hints"]:
			chips.add_child(Page.chip(h, col, 19))
		md.content.add_child(chips)
	md.content.add_child(UIKit.label("TO UNLOCK", 20, UIKit.TEXT_DIM, 900))
	for r in Machines.requirements(m):
		if r["done"]:
			md.content.add_child(UIKit.label("✓  " + String(r["text"]), 22, UIKit.CYAN, 800))
		else:
			md.content.add_child(MilestoneCard.mini_bar(int(r["have"]), int(r["need"]), "%s  ·  %s / %s" % [r["text"], UIKit.fmt(int(r["have"])), UIKit.fmt(int(r["need"]))], col))
	if not m["playable"]:
		md.add_text("Coming in a future update.", 21)
