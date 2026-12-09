class_name LeaderboardView
extends RefCounted
## Weekly leaderboard: the lobby card and the full list.
## Ranked by the best single win as a multiple of the bet, so bigger spenders can't buy the top spot.

const MEDALS := [Color("ffcc4d"), Color("d9e2f0"), Color("e0955a")]


## Lobby card: your rank, your best and when the week resets. Fills in once the board loads.
static func lobby_card(host: Control) -> Control:
	var card := UIKit.panel(UIKit.PANEL, 28, UIKit.GLASS_EDGE, 22.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(Glyph.new("trophy", 34, UIKit.GOLD))
	head.add_child(UIKit.label("  WEEKLY LEADERBOARD", 28, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	var ends := UIKit.label("", 20, UIKit.TEXT_DIM, 700)
	head.add_child(ends)
	v.add_child(head)
	var line := UIKit.label("Loading…", 24, UIKit.TEXT_DIM, 600)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(line)
	var view := UIKit.button("VIEW LEADERBOARD", 26, false, UIKit.CYAN)
	view.custom_minimum_size.y = 68
	view.pressed.connect(func() -> void: open(host.get_tree().get_first_node_in_group("ui_root")))
	v.add_child(view)
	UIKit.lift(card)
	_fill_card.call_deferred(host, line, ends)
	return card


static func _fill_card(host: Control, line: Label, ends: Label) -> void:
	var res := await GameState.leaderboard()
	if not is_instance_valid(line):
		return
	if not res.get("ok", false):
		line.text = "Can't load the leaderboard right now."
		return
	ends.text = "Resets in " + UIKit.fmt_duration(maxi(0, int(res["ends_at"]) - GameState.now()))
	var me: Dictionary = res["me"]
	if int(me["rank"]) > 0:
		line.text = "You're #%d this week with a best win of %s your bet." % [int(me["rank"]), UIKit.fmt_x(int(me["best_x100"]))]
		line.add_theme_color_override("font_color", UIKit.TEXT)
	else:
		line.text = "Land a win to get on this week's board. Ranked by your best win × bet, not by coins."


## Full list in a modal.
static func open(host: Node) -> void:
	var m := Modal.open(host, "This week", 660)
	m.add_text("Ranked by best single win as a multiple of the bet. Resets every Monday at 00:00 UTC.", 22)
	var status := m.add_text("Loading…", 24)
	var res := await GameState.leaderboard(true)
	if not is_instance_valid(status):
		return
	if not res.get("ok", false):
		status.text = "Can't load the leaderboard right now. Please try again."
		return
	status.text = "Resets in " + UIKit.fmt_duration(maxi(0, int(res["ends_at"]) - GameState.now()))
	if res.get("offline", false):
		status.text += " · Offline: only your own score shows."
	var top: Array = res["top"]
	var me: Dictionary = res["me"]
	if top.is_empty():
		m.add_text("No wins yet this week. Be the first!", 26, UIKit.TEXT)
		return
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(600, minf(900.0, top.size() * 78.0))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var me_listed := false
	for row in top:
		list.add_child(_row(row))
		me_listed = me_listed or bool(row.get("me", false))
	m.content.add_child(scroll)
	if not me_listed and int(me["rank"]) > 0:
		m.content.add_child(_row({"rank": me["rank"], "name": me["name"], "best_x100": me["best_x100"], "level": GameState.level, "me": true}))


static func _row(r: Dictionary) -> Control:
	var me := bool(r.get("me", false))
	var rank := int(r["rank"])
	var p := PanelContainer.new()
	var bg := Color(UIKit.PINK, 0.22) if me else Color(1, 1, 1, 0.04)
	p.add_theme_stylebox_override("panel", UIKit.box(bg, 18, Color(UIKit.BLUE, 0.7) if me else Color(1, 1, 1, 0.07), 2 if me else 1, Color.TRANSPARENT, 0, 12.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var badge := UIKit.label("#%d" % rank, 26, MEDALS[rank - 1] if rank >= 1 and rank <= 3 else UIKit.TEXT_DIM, 900, HORIZONTAL_ALIGNMENT_CENTER)
	badge.custom_minimum_size.x = 70
	h.add_child(badge)
	var name := UIKit.label(String(r["name"]) + ("  (you)" if me else ""), 24, UIKit.TEXT, 800 if me else 600)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	h.add_child(name)
	h.add_child(UIKit.label("LV %d" % int(r["level"]), 20, UIKit.TEXT_DIM, 700))
	var best := UIKit.label(UIKit.fmt_x(int(r["best_x100"])), 28, UIKit.GOLD, 900, HORIZONTAL_ALIGNMENT_RIGHT)
	best.custom_minimum_size.x = 120
	h.add_child(best)
	return p
