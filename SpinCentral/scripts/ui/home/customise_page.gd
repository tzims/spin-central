class_name CustomisePage
extends Page
## The home screen's Customise page: the player's banner at the top (live, so every change shows
## straight away), their collection progress, then tabs for banner backgrounds, avatar frames,
## titles, badges (achievements) and machine styles. Every look has a rarity; locked ones show
## exactly what earns them and how close the player is. Anything unlocked since the last visit
## gets a reveal when the page opens and a NEW tag until it's been looked at.

const TABS := ["BANNERS", "PICTURES", "FRAMES", "TITLES", "BADGES", "STYLES"] ## counts of new unlocks show beside them
const TAB_KIND := ["banner", "pic", "frame", "title", "badge", "style"]
const KIND_NAME := {"banner": "BANNER", "pic": "PICTURE", "frame": "AVATAR FRAME", "title": "TITLE"}

var _banner: BannerArt
var _coll_bar: MeterBar
var _coll_text: Label
var _style_machine := "volt_grid"
var _revealing := false


func _init() -> void:
	title = "Customise"
	embedded = true


func build() -> void:
	for ch in top.get_children():
		ch.queue_free()
	_banner = BannerArt.new(_banner_data(), false, true)
	top.add_child(_banner)
	var coll := HBoxContainer.new()
	coll.add_theme_constant_override("separation", 12)
	coll.add_child(UIKit.label("COLLECTION", 19, UIKit.TEXT_DIM, 900))
	_coll_bar = MeterBar.new(14)
	_coll_bar.color_a = Color("b18cff")
	_coll_bar.color_b = UIKit.GOLD
	_coll_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_coll_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	coll.add_child(_coll_bar)
	_coll_text = UIKit.label("", 21, UIKit.GOLD, 900)
	coll.add_child(_coll_text)
	top.add_child(coll)
	_update_collection()
	set_tabs(TABS, _show_tab, tab)
	_update_tab_badges()


func _banner_data() -> Dictionary:
	var d := BannerArt.mine()
	d["ring"] = float(GameState.xp) / maxf(1.0, Economy.xp_needed(GameState.level))
	return d


func _update_collection() -> void:
	var c := Looks.collection()
	_coll_bar.max_value = maxi(1, int(c[1]))
	_coll_bar.set_value(int(c[0]), false)
	_coll_text.text = "%d / %d" % [c[0], c[1]]


func _update_tab_badges() -> void:
	for i in Looks.WEARABLE.size():
		var n := 0
		for item in Looks.list(TAB_KIND[i]):
			n += 1 if Looks.is_new(TAB_KIND[i], String(item["id"])) else 0
		tab_badge(i, n)


## Called by the home screen whenever this page comes into view: reveal anything new.
func on_shown() -> void:
	if _banner:
		_banner.refresh(_banner_data())
		_update_collection()
	if not Tutorial.is_active():
		_reveal_next()


func _show_tab(i: int) -> void:
	clear_body()
	match TAB_KIND[i]:
		"badge":
			_badges()
		"style":
			_styles()
		_:
			_looks(TAB_KIND[i])
	body.add_child(UIKit.spacer(false, 30, true))


# ---------------------------------------------------------------- banners, frames, titles

func _looks(kind: String) -> void:
	var items: Array = Looks.list(kind).duplicate()
	# owned first (newest unlocks on top), then locked from closest to furthest
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ua := Looks.unlocked(kind, a)
		var ub := Looks.unlocked(kind, b)
		if ua != ub:
			return ua
		return Looks.rarity(kind, a["id"]) < Looks.rarity(kind, b["id"]))
	var grid := GridContainer.new()
	grid.columns = 2 if kind == "banner" else 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for item in items:
		grid.add_child(_tile(kind, item))
	body.add_child(grid)


func _tile(kind: String, item: Dictionary) -> Control:
	var id := String(item["id"])
	var got := Looks.unlocked(kind, item)
	var on := Looks.equipped(kind) == id
	var rc := Looks.rarity_color(kind, id)
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UIKit.box(Color(rc, 0.1) if got else UIKit.SLOT, 22, Color(UIKit.CYAN, 0.95) if on else Color(rc, 0.55 if got else 0.2), 3 if on else 2, Color(rc, 0.25) if on else Color.TRANSPARENT, 12 if on else 0, 10.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(v)
	var art := look_art(kind, id, 120.0)
	art.mouse_filter = MOUSE_FILTER_IGNORE
	if not got:
		art.modulate = Color(1, 1, 1, 0.4)
	v.add_child(art)
	var n := UIKit.label(String(item["name"]), 21, UIKit.TEXT if got else UIKit.TEXT_DIM, 900, HORIZONTAL_ALIGNMENT_CENTER)
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.clip_text = true
	v.add_child(n)
	var r: Dictionary = Looks.RARITY[Looks.rarity(kind, id)]
	if on:
		v.add_child(UIKit.label("EQUIPPED", 16, UIKit.CYAN, 900, HORIZONTAL_ALIGNMENT_CENTER))
	elif got:
		v.add_child(UIKit.label(String(r["name"]), 16, rc.lightened(0.2), 900, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		var req := Looks.requirement(kind, item)
		if int(req["need"]) > 0:
			var bar := MeterBar.new(10)
			bar.color_a = rc
			bar.color_b = rc.lightened(0.3)
			bar.max_value = int(req["need"])
			bar.mouse_filter = MOUSE_FILTER_IGNORE
			v.add_child(bar)
			bar.set_value(int(req["have"]), false)
		var lk := UIKit.label(_short_req(kind, item), 15, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER)
		lk.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lk.clip_text = true
		v.add_child(lk)
	if got and Looks.is_new(kind, id):
		var tag := Page.chip("NEW", UIKit.PINK, 15)
		var holder := Control.new()
		holder.mouse_filter = MOUSE_FILTER_IGNORE
		holder.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		holder.add_child(tag)
		tag.position = Vector2(-70, 4)
		p.add_child(holder)
	Page.tappable(p, func() -> void: _open_look(kind, item))
	return p


func _short_req(kind: String, item: Dictionary) -> String:
	if item.has("achievement"):
		return "Badge: %s" % Economy.achievement(String(item["achievement"]))["name"]
	if item.has("club_rank"):
		return "%s club rank" % ClubRules.rank_name(int(item["club_rank"]))
	if item.has("mastery"):
		return "Mastery %d · %s" % [int(item["mastery"][1]), LeaderboardView.machine_name(String(item["mastery"][0]))]
	if kind == "style" and item.get("featured", false) and Economy.featured_style(GameState.now()) == item["id"] and not GameState.owns(String(item["id"])):
		return "This week · %s" % UIKit.fmt_short(Economy.style_price(GameState.level, item))
	if kind == "style" and GameState.level >= int(item["level"]):
		return "%s coins" % UIKit.fmt_short(Economy.style_price(GameState.level, item))
	return "Level %d" % int(item.get("level", 1))


## The picture of a look: a mini banner, a profile picture, a framed avatar, a title plate or a machine style.
static func look_art(kind: String, id: String, px: float) -> Control:
	match kind:
		"banner":
			var b := BannerArt.new({"name": "", "banner": {"bg": id, "badges": []}, "swatch": true}, true)
			b.custom_minimum_size = Vector2(0, px * 0.9)
			return b
		"style":
			var holder := CenterContainer.new()
			holder.custom_minimum_size = Vector2(0, px)
			holder.add_child(MachineThemes.swatch(id, px * 0.8))
			return holder
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, px)
	var initial := String(GameState.profile.get("name", "P")).left(1).to_upper()
	c.draw.connect(func() -> void:
		var mid := c.size / 2.0
		if kind == "pic":
			var rr := px * 0.4
			UIKit.disc(c, mid, rr, Color(0, 0, 0, 0.45))
			UIKit.disc(c, mid, rr * 0.9, AvatarArt.tint(id, Color("1e2540")))
			c.draw_arc(mid, rr * 0.92, 0, TAU, 48, Color(1, 1, 1, 0.25), 2.0, true)
			AvatarArt.draw_pic(c, id, mid, rr, 0.6, initial)
		elif kind == "frame":
			var rr := px * 0.36
			UIKit.disc(c, mid, rr * 0.86, Color("1e2540"))
			UIKit.draw_text_centered(c, initial, mid, int(rr * 0.9), Color.WHITE)
			BannerArt.draw_frame(c, id, mid, rr, 0.6, UIKit.CYAN, 0.7)
		else:
			var col := Looks.rarity_color("title", id)
			var r := Rect2(Vector2(8, mid.y - px * 0.2), Vector2(c.size.x - 16, px * 0.4))
			UIKit.draw_box(c, r, Color(col, 0.16), 999, Color(col, 0.8), 2)
			var nm := String(Economy.find_look(Economy.TITLES, id).get("name", "")).to_upper()
			UIKit.draw_text_centered(c, nm, r.get_center(), int(minf(px * 0.17, r.size.x / maxf(5.0, nm.length()) * 1.55)), col.lightened(0.35)))
	return c


## A look's details: a big preview on the player's own banner, how it's earned, and EQUIP.
func _open_look(kind: String, item: Dictionary) -> void:
	var id := String(item["id"])
	var got := Looks.unlocked(kind, item)
	if got and Looks.is_new(kind, id):
		Looks.mark_seen(kind, id)
		_update_tab_badges()
	var host := get_tree().get_first_node_in_group("ui_root")
	var m := Modal.open(host, String(item["name"]), 640)
	var preview := BannerArt.new(_preview_data(kind, id), false, true)
	m.content.add_child(preview)
	var r: Dictionary = Looks.RARITY[Looks.rarity(kind, id)]
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.add_child(Page.chip(String(r["name"]), r["color"]))
	row.add_child(Page.chip(KIND_NAME[kind], UIKit.TEXT_DIM))
	m.content.add_child(row)
	var req := Looks.requirement(kind, item)
	if got:
		m.add_text("Unlocked: " + String(req["text"]).replace("Reach level 1", "everyone starts with this"), 22).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var on := Looks.equipped(kind) == id
		var eq := UIKit.button("EQUIPPED" if on else "EQUIP", 28, not on, UIKit.CYAN)
		eq.disabled = on
		eq.custom_minimum_size.y = 80
		eq.pressed.connect(func() -> void:
			eq.disabled = true
			var ok: bool = await equip(kind, id)
			if not is_instance_valid(self) or not is_instance_valid(eq):
				return
			if ok:
				Sfx.play("reward")
				burst(_banner)
				m.close()
				build()
			else:
				eq.disabled = false)
		m.content.add_child(eq)
	else:
		var l := m.add_text("LOCKED  ·  " + String(req["text"]), 24, UIKit.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if int(req["need"]) > 0:
			m.content.add_child(MilestoneCard.mini_bar(int(req["have"]), int(req["need"]), "%s / %s" % [UIKit.fmt(int(req["have"])), UIKit.fmt(int(req["need"]))], r["color"]))


func _preview_data(kind: String, id: String) -> Dictionary:
	var d := _banner_data()
	match kind:
		"banner":
			d = BannerArt.mine(id)
		"frame":
			d = BannerArt.mine("", null, id)
		"pic":
			d = BannerArt.mine("", null, "", "", id)
		"title":
			d = BannerArt.mine("", null, "", id)
	d["ring"] = float(GameState.xp) / maxf(1.0, Economy.xp_needed(GameState.level))
	return d


## Wears a background, picture, frame or title (the server checks it's unlocked).
static func equip(kind: String, id: String) -> bool:
	var b: Dictionary = GameState.profile.get("banner", {})
	var bg := String(b.get("bg", "night"))
	var badges: Array = b.get("badges", []).duplicate()
	var res: Dictionary
	match kind:
		"banner":
			res = await GameState.set_banner(id, badges)
		"frame":
			res = await GameState.set_banner(bg, badges, id)
		"pic":
			res = await GameState.set_banner(bg, badges, "", "", id)
		"title":
			res = await GameState.set_banner(bg, badges, "", id)
	if not res.get("ok", false):
		Engine.get_main_loop().call_group("ui_root", "show_toast", "Couldn't change that right now")
		return false
	return true


# ---------------------------------------------------------------- unlock reveal

## One new unlock at a time: the look spins up out of a burst of light in its rarity's colour.
func _reveal_next() -> void:
	if _revealing or not is_visible_in_tree():
		return
	var fresh := Looks.fresh()
	if fresh.is_empty():
		return
	_revealing = true
	var kind := String(fresh[0]["kind"])
	var item: Dictionary = fresh[0]["item"]
	var id := String(item["id"])
	Looks.mark_seen(kind, id)
	var host := get_tree().get_first_node_in_group("ui_root")
	var r: Dictionary = Looks.RARITY[Looks.rarity(kind, id)]
	var col: Color = r["color"]
	var m := Modal.open(host, "NEW UNLOCK!", 620)
	var stage := CenterContainer.new()
	stage.custom_minimum_size = Vector2(0, 300)
	var st := {"t": 0.0}
	stage.draw.connect(func() -> void:
		var c := stage.size / 2.0
		for k in 16:
			var a := k * TAU / 16.0 + float(st["t"]) * 0.6
			UIKit.poly(stage, PackedVector2Array([c, c + Vector2(cos(a - 0.09), sin(a - 0.09)) * 420.0, c + Vector2(cos(a + 0.09), sin(a + 0.09)) * 420.0]), Color(col, 0.13))
		UIKit.disc(stage, c, 120.0, Color(col, 0.18)))
	var art := look_art(kind, id, 200.0)
	art.custom_minimum_size.x = 440 if kind == "banner" else 260
	stage.add_child(art)
	m.content.add_child(stage)
	var tw := stage.create_tween().set_loops()
	tw.tween_method(func(x: float) -> void:
		st["t"] = x
		stage.queue_redraw(), 0.0, TAU / 0.6, TAU / 0.6)
	var nm := UIKit.label(String(item["name"]).to_upper(), 40, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER)
	m.content.add_child(UIKit.glow(nm, col, 14))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.add_child(Page.chip(String(r["name"]), col, 22))
	row.add_child(Page.chip(KIND_NAME[kind], UIKit.TEXT_DIM, 22))
	m.content.add_child(row)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 14)
	var later := UIKit.button("LATER", 26, false, UIKit.TEXT_DIM)
	later.size_flags_horizontal = SIZE_EXPAND_FILL
	later.custom_minimum_size.y = 80
	var eq := UIKit.button("EQUIP NOW", 26, true, col)
	eq.add_theme_color_override("font_color", UIKit.BG_DEEP)
	eq.size_flags_horizontal = SIZE_EXPAND_FILL
	eq.custom_minimum_size.y = 80
	btns.add_child(later)
	btns.add_child(eq)
	m.content.add_child(btns)
	var finish := func() -> void:
		_revealing = false
		if is_instance_valid(self):
			build()
			_reveal_next.call_deferred()
	later.pressed.connect(func() -> void:
		m.close()
		finish.call())
	eq.pressed.connect(func() -> void:
		eq.disabled = true
		await equip(kind, id)
		if is_instance_valid(m):
			m.close()
		if is_instance_valid(self):
			finish.call())
	# the entrance: art pops up from nothing with an overshoot, the light bursts, a fanfare plays
	art.pivot_offset = art.custom_minimum_size / 2.0
	art.scale = Vector2(0.1, 0.1)
	art.rotation = -0.5
	var pop := art.create_tween().set_parallel()
	pop.tween_property(art, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.15)
	pop.tween_property(art, "rotation", 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.15)
	Sfx.play("levelup" if Looks.rarity(kind, id) >= 2 else "reward")
	# tied to the stage's own tween, so it never fires after the pop-up has gone
	stage.create_tween().tween_callback(_burst_stage.bind(stage)).set_delay(0.35)


func _burst_stage(stage: Control) -> void:
	if is_instance_valid(stage) and stage.is_inside_tree():
		stage.get_tree().call_group("ui_root", "burst_at", stage.get_global_rect().get_center())


# ---------------------------------------------------------------- badges

func _badges() -> void:
	var owned: Array = GameState.profile.get("achievements", [])
	var pinned: Array = GameState.profile.get("banner", {}).get("badges", [])
	body.add_child(_stats(owned))
	var cv: Array = Page.card(UIKit.PINK)
	(cv[1] as VBoxContainer).add_child(Page.heading("ON YOUR BANNER", "%d / %d" % [pinned.size(), Economy.BANNER_BADGES], UIKit.PINK))
	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", 26)
	for k in Economy.BANNER_BADGES:
		if k < pinned.size():
			var b := BadgeArt.new(String(pinned[k]), 110.0)
			var bid := String(pinned[k])
			Page.tappable(b, func() -> void: _badge(bid))
			slots.add_child(b)
		else:
			var empty := Control.new()
			empty.custom_minimum_size = Vector2(110, 110)
			empty.draw.connect(func() -> void:
				empty.draw_arc(empty.size / 2.0, 46.0, 0, TAU, 40, Color(1, 1, 1, 0.18), 3.0, true)
				UIKit.draw_text_centered(empty, "+", empty.size / 2.0, 40, Color(1, 1, 1, 0.3)))
			slots.add_child(empty)
	(cv[1] as VBoxContainer).add_child(slots)
	body.add_child(cv[0])
	for cat in ProfilePage.CATS:
		var col: Color = ProfilePage.CAT_COLORS[cat]
		var list := []
		var got := 0
		for a in Economy.ACHIEVEMENTS:
			if a["cat"] == cat:
				list.append(a)
				got += 1 if owned.has(a["id"]) else 0
		var card: Array = Page.card(col)
		(card[1] as VBoxContainer).add_child(Page.heading(cat.to_upper(), "%d / %d" % [got, list.size()], col))
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 14)
		for a in list:
			grid.add_child(_badge_tile(a, owned.has(a["id"])))
		(card[1] as VBoxContainer).add_child(grid)
		body.add_child(card[0])


func _badge(id: String) -> void:
	ProfilePage.show_badge(get_tree().get_first_node_in_group("ui_root"), id)


func _badge_tile(a: Dictionary, got: bool) -> Control:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var badge := BadgeArt.new(a["id"], 104.0, got, ProfilePage.progress_of(a))
	badge.size_flags_horizontal = SIZE_SHRINK_CENTER
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(badge)
	var n := UIKit.label(a["name"], 17, UIKit.TEXT if got else UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size.x = 140
	v.add_child(n)
	var id := String(a["id"])
	Page.tappable(v, func() -> void: _badge(id))
	return v


func _stats(owned: Array) -> Control:
	var st: Dictionary = GameState.stats
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	for t in [["SPINS", UIKit.fmt_short(int(st.get("spins", 0))), UIKit.CYAN], ["BIGGEST WIN", UIKit.fmt_short(int(st.get("biggest_win", 0))), UIKit.GOLD], ["BADGES", "%d/%d" % [owned.size(), Economy.ACHIEVEMENTS.size()], Color("b18cff")], ["BEST STREAK", "%d days" % int(st.get("best_streak", 0)), UIKit.MINT]]:
		var p := PanelContainer.new()
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UIKit.box(UIKit.SLOT, 18, Color(t[2], 0.4), 2, Color.TRANSPARENT, 0, 10.0))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(UIKit.label(t[1], 26, t[2], 900, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UIKit.label(t[0], 14, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
		p.add_child(v)
		grid.add_child(p)
	return grid


# ---------------------------------------------------------------- machine styles

func _styles() -> void:
	var sw := HBoxContainer.new()
	sw.add_theme_constant_override("separation", 10)
	for mid in Economy.PLAYABLE:
		var on: bool = mid == _style_machine
		var open := GameState.level >= Economy.machine_level(mid)
		var b := UIKit.button(LeaderboardView.machine_name(mid).to_upper(), 21, on, UIKit.GOLD)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 60
		b.disabled = not open
		if on:
			b.add_theme_color_override("font_color", UIKit.BG_DEEP)
		var id: String = mid
		b.pressed.connect(func() -> void:
			_style_machine = id
			_show_tab(tab))
		sw.add_child(b)
	body.add_child(sw)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	var week := Economy.featured_style(GameState.now())
	grid.add_child(_style_tile(Economy.cosmetic(week)))
	for c in Economy.COSMETICS:
		# featured styles show only in their week, or once owned
		if c.get("featured", false) and (c["id"] == week or not GameState.owns(String(c["id"]))):
			continue
		grid.add_child(_style_tile(c))
	body.add_child(grid)


func _style_tile(item: Dictionary) -> Control:
	var id := String(item["id"])
	var owned := GameState.owns(id)
	var using := GameState.equipped(_style_machine) == id
	var buyable := not owned and Looks.can_buy(item)
	var rc := Looks.rarity_color("style", id)
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UIKit.box(Color(rc, 0.1) if owned else UIKit.SLOT, 22, Color(UIKit.CYAN, 0.95) if using else Color(rc, 0.55 if owned or buyable else 0.2), 3 if using else 2, Color.TRANSPARENT, 0, 10.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(v)
	var art := look_art("style", id, 270.0)
	art.mouse_filter = MOUSE_FILTER_IGNORE
	if not owned and not buyable:
		art.modulate = Color(1, 1, 1, 0.4)
	v.add_child(art)
	var n := UIKit.label(MachineThemes.title(id, _style_machine), 23, UIKit.TEXT if owned or buyable else UIKit.TEXT_DIM, 900, HORIZONTAL_ALIGNMENT_CENTER)
	n.clip_text = true
	v.add_child(n)
	var sub := "IN USE" if using else ("OWNED" if owned else _short_req("style", item))
	v.add_child(UIKit.label(sub, 16, UIKit.CYAN if using else (UIKit.GOLD if buyable else UIKit.TEXT_DIM), 900, HORIZONTAL_ALIGNMENT_CENTER))
	Page.tappable(p, func() -> void: _open_style(item))
	return p


func _open_style(item: Dictionary) -> void:
	var id := String(item["id"])
	var host := get_tree().get_first_node_in_group("ui_root")
	var m := Modal.open(host, MachineThemes.title(id, _style_machine), 620)
	var art := look_art("style", id, 420.0)
	m.content.add_child(art)
	m.add_text(MachineThemes.tagline(id), 22, UIKit.TEXT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var r: Dictionary = Looks.RARITY[Looks.rarity("style", id)]
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(Page.chip(String(r["name"]), r["color"]))
	m.content.add_child(row)
	var owned := GameState.owns(id)
	var using := GameState.equipped(_style_machine) == id
	var mname := LeaderboardView.machine_name(_style_machine)
	var b: Button
	if using:
		b = UIKit.button("IN USE ON %s" % mname.to_upper(), 24, false, UIKit.CYAN)
		b.disabled = true
	elif owned:
		b = UIKit.button("USE ON %s" % mname.to_upper(), 24, true, UIKit.CYAN)
	elif Looks.can_buy(item):
		var price := Economy.style_price(GameState.level, item)
		b = UIKit.button("GET FREE" if price == 0 else "BUY  ·  %s" % UIKit.fmt(price), 24, true, UIKit.GOLD)
		b.disabled = not GameState.can_afford(price)
		if b.disabled:
			m.add_text("Not enough coins yet.", 21).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		m.add_text("LOCKED  ·  " + String(Looks.requirement("style", item)["text"]), 24, UIKit.TEXT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	b.custom_minimum_size.y = 80
	b.pressed.connect(func() -> void:
		b.disabled = true
		if not owned:
			var r1 := await GameState.buy_cosmetic(id)
			if not r1.get("ok", false):
				toast("Couldn't buy that right now")
				m.close()
				return
			Sfx.play("coins")
		var r2 := await GameState.equip_cosmetic(_style_machine, id)
		if r2.get("ok", false):
			Sfx.play("reward")
			toast("%s now wears %s" % [mname, MachineThemes.title(id, _style_machine)])
		m.close()
		_show_tab(tab))
	m.content.add_child(b)
