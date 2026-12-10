class_name LobbyScreen
extends Control
## Home screen: brand, daily reward, the featured machine, daily missions, and machines
## still to unlock. Rewards sit in the page; nothing pops up.

signal machine_selected(id: String)

var _daily_box: VBoxContainer
var _missions_box: VBoxContainer
var _social_box: VBoxContainer
var _weekly_box: VBoxContainer
var _weekly_timer_label: Label
var _daily_timer_label: Label
var _missions_timer_label: Label
var _claiming := false


func _ready() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(scroll)
	scroll.get_v_scroll_bar().value_changed.connect(func(px: float) -> void:
		get_tree().call_group("ui_root", "set_parallax", px))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 26)
	scroll.add_child(v)

	v.add_child(UIKit.spacer(false, 4, true))
	var title := HBoxContainer.new()
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIKit.glow(UIKit.label("SPIN", 84, UIKit.TEXT, 800), UIKit.PINK, 18))
	title.add_child(UIKit.spacer(false, 18))
	title.add_child(UIKit.glow(UIKit.label("CENTRAL", 84, UIKit.CYAN, 300), UIKit.CYAN, 12))
	v.add_child(title)
	v.add_child(UIKit.label("Original machines. Quick spins. No clutter.", 26, UIKit.TEXT_DIM, 600, HORIZONTAL_ALIGNMENT_CENTER))
	_social_box = VBoxContainer.new()
	v.add_child(_social_box)

	_daily_box = VBoxContainer.new()
	v.add_child(_daily_box)
	v.add_child(MilestoneCard.new())
	v.add_child(_hero_card(Machines.LIST[0]))
	for k in range(1, Machines.LIST.size()):
		var mk: Dictionary = Machines.LIST[k]
		if mk["playable"] and GameState.level >= int(mk["unlock_level"]):
			v.add_child(_hero_card(mk))
	v.add_child(LeaderboardView.lobby_card(self))
	v.add_child(SocialView.lobby_card(self))
	_missions_box = VBoxContainer.new()
	v.add_child(_missions_box)
	_weekly_box = VBoxContainer.new()
	v.add_child(_weekly_box)

	var more := VBoxContainer.new()
	more.add_theme_constant_override("separation", 4)
	more.add_child(UIKit.label("MORE MACHINES", 30, UIKit.TEXT, 900))
	more.add_child(UIKit.label("Level up to unlock new originals", 22, UIKit.TEXT_DIM, 600))
	v.add_child(more)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	for k in range(1, Machines.LIST.size()):
		var ml: Dictionary = Machines.LIST[k]
		if not (ml["playable"] and GameState.level >= int(ml["unlock_level"])):
			grid.add_child(_locked_card(ml))
	v.add_child(grid)

	var foot := UIKit.label("Virtual coins only · No real-money prizes · Coins have no cash value", 19, Color(UIKit.TEXT_DIM, 0.7), 500, HORIZONTAL_ALIGNMENT_CENTER)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(foot)
	v.add_child(UIKit.spacer(false, 30, true))

	_rebuild_today()
	GameState.profile_changed.connect(_rebuild_today)
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_tick)
	add_child(t)


func _tick() -> void:
	var st := GameState.daily_status()
	if _daily_timer_label and is_instance_valid(_daily_timer_label):
		if st["available"]:
			_rebuild_today() # a new day started while the lobby was open
			return
		_daily_timer_label.text = "Next reward in " + UIKit.fmt_duration(int(st["seconds_left"]))
	if _missions_timer_label and is_instance_valid(_missions_timer_label):
		_missions_timer_label.text = "New in " + UIKit.fmt_duration(int(st["seconds_left"]))
	if _weekly_timer_label and is_instance_valid(_weekly_timer_label):
		_weekly_timer_label.text = "New in " + UIKit.fmt_duration(_week_left())


func _rebuild_today() -> void:
	for box in [_daily_box, _missions_box, _weekly_box, _social_box]:
		for ch in box.get_children():
			ch.queue_free()
	_daily_timer_label = null
	_missions_timer_label = null
	_weekly_timer_label = null
	_social_box.add_child(_social_strip())
	_daily_box.add_child(_daily_card())
	_missions_box.add_child(_missions_card())
	_weekly_box.add_child(_weekly_card())


func _week_left() -> int:
	return Economy.week_starts_at(Economy.week_of(GameState.now()) + 1) - GameState.now()


# ---------------------------------------------------------------- profile, friends, club

## Three big tiles near the top: Profile (banner, badges, mastery), Friends (gifts) and Club
## (Spinoff). A dot shows when something is waiting to be collected.
func _social_strip() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var claims := 0
	for mid in Economy.PLAYABLE:
		claims += GameState.mastery_claims(mid)
	var ls: Dictionary = GameState.profile.get("last_spinoff", {})
	var spinoff_ready := not bool(ls.get("claimed", true)) and int(ls.get("points", 0)) > 0
	var club := GameState.club()
	row.add_child(_tile("PROFILE", "%d badges" % GameState.profile.get("achievements", []).size(), "star", UIKit.PINK, claims, "profile"))
	row.add_child(_tile("FRIENDS", "Gifts & friends", "heart", UIKit.GOLD, 0, "friends"))
	row.add_child(_tile("CLUB", ("[%s]" % club["tag"]) if club["id"] != "" else "Join a club", "shield", UIKit.BLUE, 1 if spinoff_ready else 0, "club"))
	v.add_child(row)
	if club["id"] != "":
		v.add_child(_spinoff_strip(club))
	return v


func _tile(text: String, sub: String, icon: String, col: Color, dot: int, page: String) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UIKit.box(UIKit.PANEL, 24, Color(col, 0.55), 2, Color(col, 0.16), 10, 12.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(0, 54)
	ic.mouse_filter = MOUSE_FILTER_IGNORE
	ic.draw.connect(func() -> void:
		var c := ic.size / 2.0
		UIKit.disc(ic, c, 27, Color(col, 0.18))
		BadgeArt.draw_icon(ic, icon, c, 19, col.lerp(Color.WHITE, 0.2))
		if dot > 0:
			UIKit.disc(ic, c + Vector2(26, -18), 11, UIKit.PINK if col != UIKit.PINK else UIKit.GOLD)
			UIKit.draw_text_centered(ic, str(dot), c + Vector2(26, -18), 14, Color.WHITE))
	v.add_child(ic)
	v.add_child(UIKit.label(text, 22, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER))
	var s := UIKit.label(sub, 16, UIKit.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER)
	s.clip_text = true
	v.add_child(s)
	p.add_child(v)
	Page.tappable(p, func() -> void: get_tree().call_group("ui_root", "open_page", page))
	return p


func _spinoff_strip(club: Dictionary) -> Control:
	var so: Dictionary = GameState.profile.get("spinoff", {})
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.PINK, 0.08), 999, Color(UIKit.PINK, 0.4), 1, Color.TRANSPARENT, 0, 10.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(UIKit.label("  CLUB SPINOFF", 19, UIKit.PINK, 900))
	var mine := int(so.get("points", 0)) if so.get("club", "") == club["id"] else 0
	var today := int(so.get("day_points", 0)) if int(so.get("day", -1)) == Economy.day_of(GameState.now()) else 0
	var l := UIKit.label("You've scored %s this week · %d / %d today" % [UIKit.fmt(mine), today, Economy.SPINOFF_DAILY_CAP], 18, UIKit.TEXT, 700)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.clip_text = true
	h.add_child(l)
	p.add_child(h)
	Page.tappable(p, func() -> void: get_tree().call_group("ui_root", "open_page", "club"))
	return p


# ---------------------------------------------------------------- daily reward

func _daily_card() -> Control:
	var st := GameState.daily_status()
	var available: bool = st["available"]
	var accent := UIKit.PINK if available else UIKit.PURPLE
	var card := UIKit.panel(UIKit.PANEL, 28, Color(accent, 0.7 if available else 0.35), 22.0, Color(accent, 0.3) if available else Color.TRANSPARENT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UIKit.label("DAILY REWARD", 28, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	head.add_child(UIKit.label("Day %d of 7" % (int(st["slot"]) + 1), 22, accent, 800))
	v.add_child(head)

	var days := HBoxContainer.new()
	days.add_theme_constant_override("separation", 8)
	var slot: int = st["slot"]
	for d in Economy.DAILY_REWARDS.size():
		var claimed := d < slot or (d == slot and not available)
		var today := d == slot
		var bg := Color(UIKit.PURPLE, 0.35) if claimed else UIKit.SLOT
		var border := UIKit.PINK if (today and available) else Color(UIKit.PURPLE, 0.3)
		var box := PanelContainer.new()
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", UIKit.box(bg, 16, border, 3 if (today and available) else 1, Color(UIKit.PINK, 0.4) if (today and available) else Color.TRANSPARENT, 10, 6.0))
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 0)
		bv.add_child(UIKit.label("DAY %d" % (d + 1), 15, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
		var amount := UIKit.label(UIKit.fmt_short(Economy.DAILY_REWARDS[d]), 24, UIKit.GOLD if d == 6 else UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER)
		if claimed:
			amount.text = "✓"
			amount.add_theme_color_override("font_color", UIKit.MINT)
		bv.add_child(amount)
		box.add_child(bv)
		days.add_child(box)
	v.add_child(days)

	if available:
		var b := UIKit.button("CLAIM %s COINS" % UIKit.fmt(st["reward"]), 30, true, UIKit.PINK)
		b.custom_minimum_size.y = 76
		b.pressed.connect(_claim_daily.bind(b))
		v.add_child(b)
	else:
		_daily_timer_label = UIKit.label("Next reward in " + UIKit.fmt_duration(int(st["seconds_left"])), 22, UIKit.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(_daily_timer_label)
	return card


func _claim_daily(b: Button) -> void:
	if _claiming:
		return
	_claiming = true
	b.disabled = true
	var center := b.get_global_rect().get_center()
	var res := await GameState.claim_daily()
	_claiming = false
	if res.get("ok", false):
		Sfx.play("levelup")
		GameState.haptic(40, 0.8)
		get_tree().call_group("ui_root", "burst_at", center)
	else:
		if is_instance_valid(b):
			b.disabled = false
		get_tree().call_group("ui_root", "show_toast", "Couldn't claim right now. Please try again.")


# ---------------------------------------------------------------- missions

func _missions_card() -> Control:
	var card := UIKit.panel(UIKit.PANEL, 28, Color(UIKit.CYAN, 0.4), 22.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UIKit.label("DAILY MISSIONS", 28, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	_missions_timer_label = UIKit.label("New in " + UIKit.fmt_duration(int(GameState.daily_status()["seconds_left"])), 20, UIKit.TEXT_DIM, 700)
	head.add_child(_missions_timer_label)
	v.add_child(head)
	for m in GameState.missions():
		v.add_child(_mission_row(m))
	return card


func _weekly_card() -> Control:
	var card := UIKit.panel(UIKit.PANEL, 28, Color(UIKit.GOLD, 0.45), 22.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UIKit.label("WEEKLY MISSIONS", 28, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	_weekly_timer_label = UIKit.label("New in " + UIKit.fmt_duration(_week_left()), 20, UIKit.TEXT_DIM, 700)
	head.add_child(_weekly_timer_label)
	v.add_child(head)
	var claimed := 0
	for m in GameState.weekly_missions():
		v.add_child(_mission_row(m, true))
		claimed += 1 if m["claimed"] else 0
	var a := Economy.achievement("weekly_all")
	var foot := UIKit.label("Finish all three for the %s badge" % a["name"] if claimed < 3 else "All done this week!", 19, UIKit.GOLD if claimed >= 3 else UIKit.TEXT_DIM, 700)
	v.add_child(foot)
	return card


func _mission_row(m: Dictionary, weekly: bool = false) -> Control:
	var t := Economy.mission_template(m["id"])
	var target: int = t["target"]
	var progress: int = m["progress"]
	var done := progress >= target
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	var text := UIKit.label(t["text"], 23, UIKit.TEXT_DIM if m["claimed"] else UIKit.TEXT, 700)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(text)
	top.add_child(UIKit.label("%d / %d" % [progress, target], 20, UIKit.TEXT_DIM, 800))
	col.add_child(top)
	var bar := MeterBar.new(12)
	bar.color_a = UIKit.CYAN
	bar.color_b = UIKit.MINT
	bar.max_value = target
	bar.set_value(progress, false)
	col.add_child(bar)
	row.add_child(col)
	if m["claimed"]:
		row.add_child(UIKit.label("  DONE  ", 20, UIKit.MINT, 900))
	elif done:
		var b := UIKit.button("+" + UIKit.fmt_short(t["reward"]), 22, true, UIKit.GOLD if weekly else UIKit.MINT)
		b.add_theme_color_override("font_color", UIKit.BG_DEEP)
		b.pressed.connect(func() -> void:
			b.disabled = true
			var center := b.get_global_rect().get_center()
			var res := {}
			if weekly:
				res = await GameState.claim_weekly(m["id"])
			else:
				res = await GameState.claim_mission(m["id"])
			if res.get("ok", false):
				Sfx.play("levelup")
				get_tree().call_group("ui_root", "burst_at", center)
			elif is_instance_valid(b):
				b.disabled = false)
		row.add_child(b)
	else:
		var reward := UIKit.label(UIKit.fmt_short(t["reward"]), 20, UIKit.GOLD, 900)
		reward.custom_minimum_size.x = 70
		reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(reward)
	return row


# ---------------------------------------------------------------- machines

func _hero_card(m: Dictionary) -> Control:
	var col: Color = m["color"]
	var card := UIKit.panel(UIKit.PANEL, 34, Color(col, 0.7), 26.0, Color(col, 0.3))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)
	var badge_row := HBoxContainer.new()
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UIKit.box(UIKit.PINK, 999, Color.TRANSPARENT, 0, Color.TRANSPARENT, 0, 6.0))
	badge.add_child(UIKit.label("  ORIGINAL  ", 20, Color.WHITE, 900))
	badge_row.add_child(badge)
	v.add_child(badge_row)
	var preview: Control = MagmaPreview.new() if m["id"] == MagmaMath.MACHINE_ID else MiniPreview.new()
	preview.custom_minimum_size = Vector2(0, 300)
	v.add_child(preview)
	v.add_child(UIKit.glow(UIKit.label(m["name"], 58, UIKit.TEXT, 900), col, 18))
	var tl := UIKit.label(m["tagline"], 26, UIKit.TEXT_DIM, 600)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tl)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 10)
	for c in m["chips"]:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UIKit.box(Color(c[1], 0.14), 999, Color(c[1], 0.6), 2, Color.TRANSPARENT, 0, 8.0))
		chip.add_child(UIKit.label(" %s " % c[0], 20, c[1], 800))
		chips.add_child(chip)
	v.add_child(chips)
	var play := UIKit.button("PLAY", 38, true, UIKit.PINK if m["id"] == VoltMath.MACHINE_ID else MagmaArt.LAVA)
	play.custom_minimum_size.y = 92
	play.pressed.connect(func() -> void: machine_selected.emit(m["id"]))
	v.add_child(play)
	UIKit.lift(card)
	return card


func _locked_card(m: Dictionary) -> Control:
	var col: Color = m["color"]
	var card := UIKit.panel(Color(UIKit.PANEL, 0.75), 28, Color(col, 0.35), 16.0)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	var peek := LockedPreview.new(m)
	peek.custom_minimum_size = Vector2(0, 150)
	v.add_child(peek)
	var top := HBoxContainer.new()
	top.add_child(UIKit.label(m["name"], 30, UIKit.TEXT, 900))
	top.add_child(UIKit.spacer())
	top.add_child(UIKit.label("LV %d" % int(m["unlock_level"]), 22, col, 900))
	v.add_child(top)
	# each requirement with the player's progress towards it
	for r in Machines.requirements(m):
		if r["done"]:
			var ok := UIKit.label("✓ " + String(r["text"]), 18, UIKit.CYAN, 800)
			ok.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(ok)
		else:
			v.add_child(MilestoneCard.mini_bar(int(r["have"]), int(r["need"]), r["text"], col))
	UIKit.lift(card)
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("click")
			show_teaser(get_tree().get_first_node_in_group("ui_root"), m))
	return card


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
			var chip := PanelContainer.new()
			chip.add_theme_stylebox_override("panel", UIKit.box(Color(col, 0.14), 999, Color(col, 0.6), 2, Color.TRANSPARENT, 0, 8.0))
			chip.add_child(UIKit.label(" %s " % h, 19, col.lerp(Color.WHITE, 0.3), 800))
			chips.add_child(chip)
		md.content.add_child(chips)
	md.content.add_child(UIKit.label("TO UNLOCK", 20, UIKit.TEXT_DIM, 900))
	var all_done := true
	for r in Machines.requirements(m):
		all_done = all_done and bool(r["done"])
		if r["done"]:
			md.content.add_child(UIKit.label("✓  " + String(r["text"]), 22, UIKit.CYAN, 800))
		else:
			md.content.add_child(MilestoneCard.mini_bar(int(r["have"]), int(r["need"]), "%s  ·  %s / %s" % [r["text"], UIKit.fmt(int(r["have"])), UIKit.fmt(int(r["need"]))], col))
	if not m["playable"]:
		md.add_text("Arriving in a future update. Meet the requirements now and it opens for you the day it lands." if all_done else "Arriving in a future update.", 21)
