class_name ClubForms
extends RefCounted
## Club creation, the leader's club settings, and the club ranks and their rewards.


static func create(host: Node, on_done: Callable) -> void:
	var m := Modal.open(host, "Create a club", 660)
	var st := {"emblem": 0, "color": 0, "join": "open"}
	var preview := ClubEmblem.new(0, 0, 0, 120.0)
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.content.add_child(preview)
	var name := _field(m, "Club name (3 to 20 letters)", 20)
	var tag := _field(m, "Tag (2 to 5 capitals, e.g. NEON)", 5)
	tag.text_changed.connect(func(t: String) -> void:
		var up := t.to_upper()
		if up != t:
			tag.text = up
			tag.caret_column = up.length())
	var desc := _field(m, "Short description (optional)", ClubRules.DESC_MAX)
	_look_pickers(m, st, preview)
	_join_picker(m, st)
	var err := m.add_text("", 21, Color("ff8a8a"))
	var go := UIKit.button("CREATE · %s COINS" % UIKit.fmt(Economy.CLUB_CREATE_COST), 28, true, UIKit.BLUE)
	go.custom_minimum_size.y = 80
	if not GameState.can_afford(Economy.CLUB_CREATE_COST):
		go.disabled = true
		go.text = "NEEDS %s COINS" % UIKit.fmt(Economy.CLUB_CREATE_COST)
	m.content.add_child(go)
	m.add_text("You'll lead the club and can pick officers.", 21)
	go.pressed.connect(func() -> void:
		# stray spaces from a phone keyboard are tidied, not treated as mistakes
		var nm := name.text.strip_edges()
		while nm.contains("  "):
			nm = nm.replace("  ", " ")
		name.text = nm
		tag.text = tag.text.strip_edges()
		var e := ClubRules.check_club_name(nm)
		if e == "":
			e = ClubRules.check_tag(tag.text)
		if e == "":
			e = ClubRules.check_text(desc.text, ClubRules.DESC_MAX)
		if e != "":
			err.text = ClubRules.error_text(e)
			m.show_control(err)
			return
		go.disabled = true
		var res := await GameState.social_call("club_create", {"name": name.text, "tag": tag.text, "desc": desc.text, "emblem": st["emblem"], "color": st["color"], "join": st["join"]})
		if not is_instance_valid(go):
			return
		if res.get("ok", false):
			Sfx.play("bigwin")
			host.get_tree().call_group("ui_root", "burst_at", go.get_global_rect().get_center())
			host.get_tree().call_group("ui_root", "show_toast", "%s is open! Invite your friends." % name.text)
			m.close()
			on_done.call()
		else:
			go.disabled = false
			err.text = ClubRules.error_text(String(res.get("error", "")))
			m.show_control(err))


static func settings(host: Node, club: Dictionary, on_done: Callable) -> void:
	var m := Modal.open(host, "Club settings", 660)
	var st := {"emblem": int(club["emblem"]), "color": int(club["color"]), "join": String(club["join"]), "min_level": int(club["min_level"])}
	var preview := ClubEmblem.new(st["emblem"], st["color"], int(club["rank"]), 120.0)
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.content.add_child(preview)
	var desc := _field(m, "Short description", ClubRules.DESC_MAX)
	desc.text = String(club.get("desc", ""))
	_look_pickers(m, st, preview)
	_join_picker(m, st)
	var lv := HBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	lv.add_child(UIKit.label("Minimum level", 26, UIKit.TEXT, 700))
	lv.add_child(UIKit.spacer())
	var minus := IconButton.new("minus", 58)
	var val := UIKit.label(str(st["min_level"]), 30, UIKit.GOLD, 900, HORIZONTAL_ALIGNMENT_CENTER)
	val.custom_minimum_size.x = 70
	var plus := IconButton.new("plus", 58)
	minus.pressed.connect(func() -> void:
		st["min_level"] = maxi(1, int(st["min_level"]) - 1)
		val.text = str(st["min_level"]))
	plus.pressed.connect(func() -> void:
		st["min_level"] = mini(60, int(st["min_level"]) + 1)
		val.text = str(st["min_level"]))
	lv.add_child(minus)
	lv.add_child(val)
	lv.add_child(plus)
	m.content.add_child(lv)
	var err := m.add_text("", 21, Color("ff8a8a"))
	var save := UIKit.button("SAVE", 28, true, UIKit.CYAN)
	save.add_theme_color_override("font_color", UIKit.BG_DEEP)
	save.custom_minimum_size.y = 78
	m.content.add_child(save)
	save.pressed.connect(func() -> void:
		var e := ClubRules.check_text(desc.text, ClubRules.DESC_MAX)
		if e != "":
			err.text = ClubRules.error_text(e)
			return
		save.disabled = true
		var res := await GameState.social_call("club_update", {"desc": desc.text, "emblem": st["emblem"], "color": st["color"], "join": st["join"], "min_level": st["min_level"]})
		if not is_instance_valid(save):
			return
		if res.get("ok", false):
			host.get_tree().call_group("ui_root", "show_toast", "Club updated")
			m.close()
			on_done.call()
		else:
			save.disabled = false
			err.text = ClubRules.error_text(String(res.get("error", ""))))


static func _field(m: Modal, hint: String, max_len: int) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.max_length = max_len
	e.custom_minimum_size.y = 72
	m.content.add_child(e)
	return e


static func _look_pickers(m: Modal, st: Dictionary, preview: ClubEmblem) -> void:
	m.content.add_child(UIKit.label("EMBLEM", 20, UIKit.TEXT_DIM, 900))
	var eg := GridContainer.new()
	eg.columns = 6
	eg.add_theme_constant_override("h_separation", 8)
	eg.add_theme_constant_override("v_separation", 8)
	m.content.add_child(eg)
	m.content.add_child(UIKit.label("COLOUR", 20, UIKit.TEXT_DIM, 900))
	var cg := GridContainer.new()
	cg.columns = 10
	cg.add_theme_constant_override("h_separation", 6)
	m.content.add_child(cg)
	var paint := func(self_ref: Callable) -> void:
		for ch in eg.get_children():
			ch.queue_free()
		for ch in cg.get_children():
			ch.queue_free()
		for k in ClubRules.EMBLEMS:
			var on: bool = st["emblem"] == k
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.1) if on else UIKit.SLOT, 16, UIKit.CYAN if on else Color(1, 1, 1, 0.06), 3 if on else 1, Color.TRANSPARENT, 0, 4.0))
			p.add_child(ClubEmblem.new(k, st["color"], 0, 84.0))
			Page.tappable(p, func() -> void:
				st["emblem"] = k
				preview.set_look(st["emblem"], st["color"])
				self_ref.call(self_ref))
			eg.add_child(p)
		for k in ClubRules.COLORS:
			var on: bool = st["color"] == k
			var sw := Control.new()
			sw.custom_minimum_size = Vector2(54, 54)
			var col: Color = ClubRules.PALETTE[k]
			sw.draw.connect(func() -> void:
				UIKit.disc(sw, sw.size / 2.0, 25, col)
				if on:
					sw.draw_arc(sw.size / 2.0, 25, 0, TAU, 32, Color.WHITE, 4.0, true))
			Page.tappable(sw, func() -> void:
				st["color"] = k
				preview.set_look(st["emblem"], st["color"])
				self_ref.call(self_ref))
			cg.add_child(sw)
	paint.call(paint)


static func _join_picker(m: Modal, st: Dictionary) -> void:
	m.content.add_child(UIKit.label("WHO CAN JOIN", 20, UIKit.TEXT_DIM, 900))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	m.content.add_child(row)
	var names := {"open": "ANYONE", "request": "ON REQUEST", "invite": "INVITE ONLY"}
	var paint := func(self_ref: Callable) -> void:
		for ch in row.get_children():
			ch.queue_free()
		for mode in ClubRules.JOIN_MODES:
			var on: bool = st["join"] == mode
			var b := UIKit.button(names[mode], 19, on, UIKit.CYAN)
			if on:
				b.add_theme_color_override("font_color", UIKit.BG_DEEP)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 60
			b.pressed.connect(func() -> void:
				st["join"] = mode
				self_ref.call(self_ref))
			row.add_child(b)
	paint.call(paint)


## Every club rank, the club XP it needs and what it gives every member.
static func ranks(host: Node, current: int) -> void:
	var m := Modal.open(host, "Club ranks", 640)
	m.add_text("Spinoff win: +%s club XP · Taking part: +%s. Higher ranks give everyone bonus XP and club-only looks." % [UIKit.fmt(Economy.CLUB_XP_WIN), UIKit.fmt(Economy.CLUB_XP_TAKE_PART)], 21)
	for i in Economy.CLUB_RANKS.size():
		var r: Dictionary = Economy.CLUB_RANKS[i]
		var on := i == current
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UIKit.box(Color(ClubEmblem.RANK_RIMS[i], 0.12) if on else UIKit.SLOT, 20, Color(ClubEmblem.RANK_RIMS[i], 0.8 if on else 0.25), 3 if on else 1, Color.TRANSPARENT, 0, 12.0))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		h.add_child(ClubEmblem.new(4, 1, i, 70.0))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UIKit.label("%s%s" % [r["name"], "  (your club)" if on else ""], 25, UIKit.TEXT if i <= current else UIKit.TEXT_DIM, 900))
		var gives := ClubRules.rank_rewards(i)
		var l := UIKit.label(("%s club XP  ·  " % UIKit.fmt(int(r["xp"]))) + (", ".join(gives) if not gives.is_empty() else "Starting rank"), 18, UIKit.TEXT_DIM, 700)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
		h.add_child(v)
		if i <= current:
			h.add_child(UIKit.label("✓", 30, UIKit.MINT, 900))
		p.add_child(h)
		m.content.add_child(p)
