class_name LeaderboardView
extends RefCounted
## Weekly leaderboards, one per machine: the lobby card, the full board, entering a board and
## collecting last week's rewards.
##
## Points come only from playing (every spin on an entered machine earns points; bigger bet tiers
## earn more), so anyone can climb by playing more. A player can enter Economy.MAX_BOARDS boards a week.

const MEDALS := [Color("ffcc4d"), Color("d9e2f0"), Color("e0955a")]
const HOW_POINTS := "Every spin earns points: 10 at a 100 bet, 20 at 250, 30 at 500, and 10 more for each bigger bet. Resets every Monday at 00:00 UK time."
const RIVAL_NOTE := "RIVAL players are computer-controlled. They keep the boards lively until Spin Central has 1,000 players a day, and they score at a pace a regular player can beat."


static func machine_name(id: String) -> String:
	for m in Machines.LIST:
		if m["id"] == id:
			return String(m["name"])
	return id.to_upper()


static func tier_text(tier: int) -> String:
	if tier < 0 or tier >= Economy.BOARD_REWARDS.size():
		return ""
	var r: Dictionary = Economy.BOARD_REWARDS[tier]
	return "%s coins + %s XP" % [UIKit.fmt(int(r["coins"])), UIKit.fmt(int(r["xp"]))]


# ---------------------------------------------------------------- lobby card

static func lobby_card(host: Control) -> Control:
	var card := UIKit.panel(UIKit.PANEL, 28, UIKit.GLASS_EDGE, 22.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(Glyph.new("trophy", 34, UIKit.GOLD))
	head.add_child(UIKit.label("  WEEKLY LEADERBOARDS", 28, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	var ends := UIKit.label("", 20, UIKit.TEXT_DIM, 700)
	head.add_child(ends)
	v.add_child(head)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 8)
	v.add_child(lines)
	lines.add_child(UIKit.label("Loading…", 24, UIKit.TEXT_DIM, 600))
	if GameState.week_to_claim():
		var claim := UIKit.button("COLLECT LAST WEEK'S REWARDS", 26, true, UIKit.GOLD)
		claim.custom_minimum_size.y = 72
		claim.pressed.connect(func() -> void: open_claim(host.get_tree().get_first_node_in_group("ui_root")))
		v.add_child(claim)
	var view := UIKit.button("VIEW LEADERBOARDS", 26, false, UIKit.CYAN)
	view.custom_minimum_size.y = 68
	view.pressed.connect(func() -> void: open(host.get_tree().get_first_node_in_group("ui_root")))
	v.add_child(view)
	UIKit.lift(card)
	_fill_card.call_deferred(lines, ends)
	return card


static func _fill_card(lines: VBoxContainer, ends: Label) -> void:
	var joined: Array = GameState.boards().keys()
	if joined.is_empty():
		var res0 := await GameState.leaderboard(VoltMath.MACHINE_ID)
		if not is_instance_valid(lines):
			return
		_clear(lines)
		if res0.get("ok", false):
			ends.text = "Resets in " + UIKit.fmt_duration(maxi(0, int(res0["ends_at"]) - GameState.now()))
		var l := UIKit.label("Enter up to %d machine boards a week. Every spin earns points, and the top players win up to %s coins." % [Economy.MAX_BOARDS, UIKit.fmt_short(int(Economy.BOARD_REWARDS[0]["coins"]))], 24, UIKit.TEXT_DIM, 600)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(l)
		return
	var first := true
	for mid in joined:
		var res := await GameState.leaderboard(mid)
		if not is_instance_valid(lines):
			return
		if first:
			_clear(lines)
			first = false
		if not res.get("ok", false):
			lines.add_child(UIKit.label("Can't load the leaderboard right now.", 24, UIKit.TEXT_DIM, 600))
			continue
		ends.text = "Resets in " + UIKit.fmt_duration(maxi(0, int(res["ends_at"]) - GameState.now()))
		var me: Dictionary = res["me"]
		var row := HBoxContainer.new()
		row.add_child(UIKit.label(machine_name(mid), 24, UIKit.CYAN, 900))
		row.add_child(UIKit.spacer())
		row.add_child(UIKit.label("#%d of %d" % [int(me["rank"]), int(res["total"])], 26, UIKit.TEXT, 900))
		row.add_child(UIKit.label("   %s pts" % UIKit.fmt(int(me["points"])), 22, UIKit.GOLD, 800))
		lines.add_child(row)
		if int(me["tier"]) >= 0:
			lines.add_child(UIKit.label("On track for: %s" % tier_text(int(me["tier"])), 20, UIKit.TEXT_DIM, 600))
	lines.add_child(UIKit.label("%d of %d boards entered this week" % [joined.size(), Economy.MAX_BOARDS], 20, UIKit.TEXT_DIM, 600))


static func _clear(c: Node) -> void:
	for ch in c.get_children():
		ch.queue_free()


# ---------------------------------------------------------------- full board

static func open(host: Node, machine_id: String = VoltMath.MACHINE_ID) -> void:
	var m := Modal.open(host, "Weekly leaderboard", 680)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	m.content.add_child(tabs)
	for mid in Economy.PLAYABLE:
		var b := UIKit.button(machine_name(mid), 22, mid == machine_id, UIKit.CYAN)
		b.custom_minimum_size.y = 56
		tabs.add_child(b)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	m.content.add_child(body)
	_fill_board(m, body, machine_id)


static func _fill_board(m: Modal, body: VBoxContainer, machine_id: String) -> void:
	_clear(body)
	var status := UIKit.label("Loading…", 24, UIKit.TEXT_DIM, 600)
	body.add_child(status)
	var res := await GameState.leaderboard(machine_id, true)
	if not is_instance_valid(status):
		return
	if not res.get("ok", false):
		status.text = "Can't load the leaderboard right now. Please try again."
		return
	status.text = "Resets in %s  ·  %d on this board" % [UIKit.fmt_duration(maxi(0, int(res["ends_at"]) - GameState.now())), int(res["total"])]
	var me: Dictionary = res["me"]
	body.add_child(_rewards_table(int(me["tier"])))
	# Your place, or a button to enter.
	if bool(me["joined"]):
		var line := UIKit.label("You're #%d with %s points." % [int(me["rank"]), UIKit.fmt(int(me["points"]))] + ("  On track for %s." % tier_text(int(me["tier"])) if int(me["tier"]) >= 0 else ""), 24, UIKit.TEXT, 700)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = 600
		body.add_child(line)
	else:
		var used: int = res["boards"].size()
		if used >= int(res["max_boards"]):
			body.add_child(_wrap(UIKit.label("You've entered %d boards this week, the most allowed. You can still play %s; it just won't score here until Monday." % [used, machine_name(machine_id)], 22, UIKit.TEXT_DIM, 600)))
		else:
			var join := UIKit.button("ENTER THIS BOARD  ·  %d of %d left" % [int(res["max_boards"]) - used, int(res["max_boards"])], 26, true, UIKit.GOLD)
			join.custom_minimum_size.y = 76
			join.pressed.connect(func() -> void:
				join.disabled = true
				var r := await GameState.join_board(machine_id)
				if r.get("ok", false):
					Sfx.play("levelup")
					_fill_board(m, body, machine_id)
				else:
					join.disabled = false
					var err := String(r.get("error", "try again"))
					if err == "machine_locked":
						join.text = "Opens at level %d" % Economy.machine_level(machine_id)
					else:
						join.text = "Couldn't enter: " + err)
			body.add_child(join)
			body.add_child(_wrap(UIKit.label("Points only count after you enter. You can enter %d boards a week." % int(res["max_boards"]), 20, UIKit.TEXT_DIM, 600)))
	var top: Array = res["top"]
	if top.is_empty():
		body.add_child(UIKit.label("Nobody has scored yet this week. Be the first!", 24, UIKit.TEXT, 700))
	else:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(600, minf(640.0, top.size() * 70.0))
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 6)
		scroll.add_child(list)
		var me_listed := false
		var any_rival := false
		for row in top:
			list.add_child(_row(row))
			me_listed = me_listed or bool(row.get("me", false))
			any_rival = any_rival or bool(row.get("rival", false))
		body.add_child(scroll)
		if not me_listed and bool(me["joined"]):
			body.add_child(_row({"rank": me["rank"], "name": me["name"], "points": me["points"], "level": GameState.level, "me": true}))
		if any_rival:
			body.add_child(_wrap(UIKit.label(RIVAL_NOTE, 18, UIKit.TEXT_DIM, 500)))
	body.add_child(_wrap(UIKit.label(HOW_POINTS, 18, UIKit.TEXT_DIM, 500)))


static func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 600
	return l


## The prize ladder, with the player's current tier lit up.
static func _rewards_table(current: int) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.04), 18, Color(UIKit.GOLD, 0.35), 1, Color.TRANSPARENT, 0, 12.0))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 4)
	p.add_child(g)
	for h in ["PLACE", "COINS", "XP"]:
		g.add_child(UIKit.label(h, 16, UIKit.TEXT_DIM, 800))
	for i in Economy.BOARD_REWARDS.size():
		var r: Dictionary = Economy.BOARD_REWARDS[i]
		var on := i == current
		var col := UIKit.GOLD if on else UIKit.TEXT
		var place := UIKit.label(("▶ " if on else "") + String(r["text"]), 20, col, 900 if on else 600)
		place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(place)
		g.add_child(UIKit.label(UIKit.fmt(int(r["coins"])), 20, col, 800, HORIZONTAL_ALIGNMENT_RIGHT))
		g.add_child(UIKit.label(UIKit.fmt(int(r["xp"])), 20, col, 800, HORIZONTAL_ALIGNMENT_RIGHT))
	return p


static func _row(r: Dictionary) -> Control:
	var me := bool(r.get("me", false))
	var rival := bool(r.get("rival", false))
	var rank := int(r["rank"])
	var p := PanelContainer.new()
	var bg := Color(UIKit.PINK, 0.22) if me else Color(1, 1, 1, 0.04)
	p.add_theme_stylebox_override("panel", UIKit.box(bg, 18, Color(UIKit.BLUE, 0.7) if me else Color(1, 1, 1, 0.07), 2 if me else 1, Color.TRANSPARENT, 0, 10.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var badge := UIKit.label("#%d" % rank, 24, MEDALS[rank - 1] if rank >= 1 and rank <= 3 else UIKit.TEXT_DIM, 900, HORIZONTAL_ALIGNMENT_CENTER)
	badge.custom_minimum_size.x = 66
	h.add_child(badge)
	var name := UIKit.label(String(r["name"]) + ("  (you)" if me else ""), 23, UIKit.TEXT if not rival else UIKit.TEXT_DIM, 800 if me else 600)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	h.add_child(name)
	if rival:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.06), 999, Color(1, 1, 1, 0.18), 1, Color.TRANSPARENT, 0, 4.0))
		chip.add_child(UIKit.label(" RIVAL ", 14, UIKit.TEXT_DIM, 800))
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(chip)
	h.add_child(UIKit.label("LV %d" % int(r["level"]), 18, UIKit.TEXT_DIM, 700))
	var pts := UIKit.label(UIKit.fmt(int(r["points"])), 26, UIKit.GOLD, 900, HORIZONTAL_ALIGNMENT_RIGHT)
	pts.custom_minimum_size.x = 120
	h.add_child(pts)
	return p


# ---------------------------------------------------------------- last week's rewards

static func open_claim(host: Node) -> void:
	var res := await GameState.claim_week()
	var m := Modal.open(host, "Last week's results", 640)
	if not res.get("ok", false):
		m.add_text("Couldn't collect your rewards right now. Please try again." if res.get("error", "") != "nothing_to_claim" else "There's nothing left to collect.", 24)
		return
	var rewards: Array = res.get("rewards", [])
	if rewards.is_empty():
		m.add_text("You didn't score on a board last week, so there's no reward this time. Enter a board and spin to climb this week!", 24, UIKit.TEXT)
		return
	for r in rewards:
		var box := UIKit.panel(Color(1, 1, 1, 0.05), 20, Color(UIKit.GOLD, 0.4), 16.0)
		var v := VBoxContainer.new()
		box.add_child(v)
		var top := HBoxContainer.new()
		top.add_child(UIKit.label(machine_name(String(r["machine"])), 24, UIKit.CYAN, 900))
		top.add_child(UIKit.spacer())
		top.add_child(UIKit.label("#%d of %d" % [int(r["rank"]), int(r["total"])], 30, UIKit.GOLD, 900))
		v.add_child(top)
		v.add_child(UIKit.label("%s points  ·  %s" % [UIKit.fmt(int(r["points"])), String(Economy.BOARD_REWARDS[int(r["tier"])]["text"])], 20, UIKit.TEXT_DIM, 600))
		v.add_child(UIKit.label("+%s coins   +%s XP" % [UIKit.fmt(int(r["coins"])), UIKit.fmt(int(r["xp"]))], 28, UIKit.TEXT, 900))
		m.content.add_child(box)
	Sfx.play("coin_pile")
	Sfx.play("bigwin")
	m.add_text("Total: %s coins and %s XP. A new week has started: enter a board and go again!" % [UIKit.fmt(int(res["reward"])), UIKit.fmt(int(res["xp"]))], 22, UIKit.TEXT)
