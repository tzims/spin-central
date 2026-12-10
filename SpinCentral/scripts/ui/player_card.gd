class_name PlayerCard
extends RefCounted
## Another player's profile card: their banner, badges and stats, with friend and gift buttons.


static func open(host: Node, card: Dictionary, on_change: Callable = Callable()) -> void:
	var m := Modal.open(host, String(card.get("name", "Player")), 660)
	m.content.add_child(BannerArt.new(card, false, true))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	for t in [["LEVEL", str(int(card.get("level", 1))), UIKit.CYAN], ["SPINS", UIKit.fmt_short(int(card.get("spins", 0))), UIKit.PURPLE], ["BADGES", str(int(card.get("achievements", 0))), UIKit.GOLD]]:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UIKit.box(UIKit.SLOT, 18, Color(t[2], 0.4), 2, Color.TRANSPARENT, 0, 10.0))
		var v := VBoxContainer.new()
		v.add_child(UIKit.label(t[1], 30, t[2], 900, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UIKit.label(t[0], 15, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
		p.add_child(v)
		grid.add_child(p)
	m.content.add_child(grid)
	m.add_text("Biggest win: %s coins" % UIKit.fmt(int(card.get("biggest_win", 0))), 22, UIKit.TEXT)
	var bits := FriendsPage._mastery_bits(card)
	if not bits.is_empty():
		m.add_text("Mastery: " + ", ".join(bits), 22, UIKit.TEXT)
	var club: Variant = card.get("club")
	if typeof(club) == TYPE_DICTIONARY:
		m.add_text("Club: %s [%s]" % [club.get("name", ""), club.get("tag", "")], 22, UIKit.TEXT)
	var seen := Page.time_ago(int(card.get("seen", 0)))
	if seen != "":
		m.add_text("Last played " + seen, 20)
	var badges: Array = card.get("banner", {}).get("badges", [])
	if not badges.is_empty():
		m.content.add_child(UIKit.label("PINNED BADGES", 20, UIKit.TEXT_DIM, 900))
		for id in badges:
			var a := Economy.achievement(String(id))
			if a.is_empty():
				continue
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			row.add_child(BadgeArt.new(String(id), 64.0))
			var col := VBoxContainer.new()
			col.add_child(UIKit.label(a["name"], 24, UIKit.TEXT, 900))
			col.add_child(UIKit.label(a["text"], 19, UIKit.TEXT_DIM, 600))
			row.add_child(col)
			m.content.add_child(row)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	var add := UIKit.button("ADD FRIEND", 24, true, UIKit.CYAN)
	add.add_theme_color_override("font_color", UIKit.BG_DEEP)
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.custom_minimum_size.y = 70
	add.pressed.connect(func() -> void:
		add.disabled = true
		var res := await GameState.social_call("friend_request", {"name": card["name"]})
		host.get_tree().call_group("ui_root", "show_toast", ("You're now friends!" if res.get("friends", false) else "Friend request sent") if res.get("ok", false) else ClubRules.error_text(String(res.get("error", ""))))
		if on_change.is_valid():
			on_change.call()
		m.close())
	row2.add_child(add)
	var remove := UIKit.button("REMOVE FRIEND", 22, false, UIKit.PINK)
	remove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remove.custom_minimum_size.y = 70
	remove.pressed.connect(func() -> void:
		remove.disabled = true
		await GameState.social_call("friend_remove", {"uid": card["uid"]})
		host.get_tree().call_group("ui_root", "show_toast", "Removed from friends")
		if on_change.is_valid():
			on_change.call()
		m.close())
	row2.add_child(remove)
	m.content.add_child(row2)
