class_name BannerEditor
extends RefCounted
## Choose a banner background and pin up to three badges. Backgrounds unlock with levels,
## special achievements and club ranks.


static func open(host: Node, on_saved: Callable = Callable()) -> void:
	var m := Modal.open(host, "Your banner", 680)
	var cur: Dictionary = GameState.profile.get("banner", {"bg": "night", "badges": []})
	var state := {"bg": String(cur["bg"]), "badges": (cur["badges"] as Array).duplicate()}
	var preview := BannerArt.new(BannerArt.mine(state["bg"], state["badges"]), false, false)
	m.content.add_child(preview)
	m.content.add_child(UIKit.label("BACKGROUND", 20, UIKit.TEXT_DIM, 900))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	m.content.add_child(grid)
	m.content.add_child(Page.heading("BADGES", "pick up to %d" % Economy.BANNER_BADGES))
	var badges := GridContainer.new()
	badges.columns = 5
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_theme_constant_override("v_separation", 10)
	m.content.add_child(badges)
	var save := UIKit.button("SAVE BANNER", 28, true, UIKit.PINK)
	save.custom_minimum_size.y = 80

	var refresh := func() -> void:
		preview.refresh(BannerArt.mine(state["bg"], state["badges"]))
	var fill := func(self_ref: Callable) -> void:
		for ch in grid.get_children():
			ch.queue_free()
		for b in Economy.BANNERS:
			grid.add_child(_bg_option(b, state, func() -> void:
				refresh.call()
				self_ref.call(self_ref)))
		for ch in badges.get_children():
			ch.queue_free()
		var owned: Array = GameState.profile.get("achievements", [])
		if owned.is_empty():
			var none := UIKit.label("Earn achievements to get badges.", 21, UIKit.TEXT_DIM, 600)
			badges.add_child(none)
		for a in Economy.ACHIEVEMENTS:
			if owned.has(a["id"]):
				badges.add_child(_badge_option(a["id"], state, func() -> void:
					refresh.call()
					self_ref.call(self_ref)))
	fill.call(fill)

	save.pressed.connect(func() -> void:
		save.disabled = true
		var res := await GameState.set_banner(state["bg"], state["badges"])
		if res.get("ok", false):
			Sfx.play("levelup")
			host.get_tree().call_group("ui_root", "show_toast", "Banner saved. Friends and club mates will see it.")
			if on_saved.is_valid():
				on_saved.call()
			m.close()
		else:
			save.disabled = false
			host.get_tree().call_group("ui_root", "show_toast", "That banner isn't unlocked yet."))
	m.content.add_child(save)


static func _unlock_text(b: Dictionary) -> String:
	if b.has("achievement"):
		return "Badge: %s" % Economy.achievement(b["achievement"])["name"]
	if b.has("club_rank"):
		return "Club rank: %s" % ClubRules.rank_name(int(b["club_rank"]))
	return "Level %d" % int(b["level"])


static func _bg_option(b: Dictionary, state: Dictionary, on_pick: Callable) -> Control:
	var unlocked := Economy.banner_unlocked(GameState.profile, b["id"])
	var picked: bool = state["bg"] == b["id"]
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var art := BannerArt.new({"name": b["name"], "level": GameState.level, "banner": {"bg": b["id"], "badges": []}, "swatch": true}, true, false)
	art.custom_minimum_size.y = 92
	if not unlocked:
		art.modulate = Color(1, 1, 1, 0.4)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIKit.box(Color.TRANSPARENT, 26, UIKit.PINK if picked else Color.TRANSPARENT, 4 if picked else 0, Color(UIKit.PINK, 0.4) if picked else Color.TRANSPARENT, 10, 3.0))
	frame.add_child(art)
	v.add_child(frame)
	var cap := UIKit.label("✓ SELECTED" if picked else ("" if unlocked else "LOCKED · " + _unlock_text(b)), 17, UIKit.PINK if picked else UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(cap)
	Page.tappable(v, func() -> void:
		if not unlocked:
			Sfx.play("deny")
			return
		state["bg"] = b["id"]
		on_pick.call())
	return v


static func _badge_option(id: String, state: Dictionary, on_pick: Callable) -> Control:
	var picked: bool = (state["badges"] as Array).has(id)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.PINK, 0.18) if picked else UIKit.SLOT, 20, UIKit.PINK if picked else Color(1, 1, 1, 0.08), 3 if picked else 1, Color.TRANSPARENT, 0, 6.0))
	p.add_child(BadgeArt.new(id, 96.0))
	Page.tappable(p, func() -> void:
		var list: Array = state["badges"]
		if list.has(id):
			list.erase(id)
		else:
			if list.size() >= Economy.BANNER_BADGES:
				list.pop_front()
			list.append(id)
		on_pick.call())
	return p
