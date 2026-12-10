class_name ProfilePage
extends Page
## The player's profile: their banner (what friends and club mates see), stats, machine mastery
## with its long challenges, and every achievement badge.

const CATS := ["Spinning", "Winning", "Features", "Progress", "Mastery", "Social", "Clubs"]
const CAT_COLORS := {"Spinning": UIKit.CYAN, "Winning": UIKit.GOLD, "Features": Color("b18cff"), "Progress": UIKit.MINT, "Mastery": Color("ff7a1a"), "Social": Color("ff6b9d"), "Clubs": UIKit.BLUE}

var _banner: BannerArt


func _init() -> void:
	title = "Profile"


func build() -> void:
	clear_body()
	var data := BannerArt.mine()
	data["ring"] = float(GameState.xp) / maxf(1.0, Economy.xp_needed(GameState.level))
	_banner = BannerArt.new(data, false, true)
	body.add_child(_banner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var edit := UIKit.button("EDIT BANNER", 24, true, UIKit.PINK)
	edit.size_flags_horizontal = SIZE_EXPAND_FILL
	edit.custom_minimum_size.y = 70
	edit.pressed.connect(func() -> void: BannerEditor.open(get_tree().get_first_node_in_group("ui_root"), _on_banner_saved))
	row.add_child(edit)
	var share := UIKit.button("FRIENDS", 24, false, UIKit.CYAN)
	share.size_flags_horizontal = SIZE_EXPAND_FILL
	share.custom_minimum_size.y = 70
	share.pressed.connect(func() -> void: get_tree().call_group("ui_root", "open_page", "friends"))
	row.add_child(share)
	body.add_child(row)
	body.add_child(_stats())
	body.add_child(UIKit.label("MACHINE MASTERY", 30, UIKit.TEXT, 900))
	body.add_child(Page.wrap("Every spin on a machine counts towards its mastery. Each level pays coins and free-spin tokens, and the three long challenges on each machine take weeks to finish.", 21))
	for mid in Economy.PLAYABLE:
		body.add_child(MasteryCard.new(mid))
	_achievements()
	body.add_child(UIKit.spacer(false, 30, true))


func _on_banner_saved() -> void:
	var data := BannerArt.mine()
	data["ring"] = float(GameState.xp) / maxf(1.0, Economy.xp_needed(GameState.level))
	_banner.refresh(data)


func _stats() -> Control:
	var st: Dictionary = GameState.stats
	var owned: Array = GameState.profile.get("achievements", [])
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var tiles := [
		["SPINS", UIKit.fmt_short(int(st.get("spins", 0))), UIKit.CYAN],
		["BIGGEST WIN", UIKit.fmt_short(int(st.get("biggest_win", 0))), UIKit.GOLD],
		["BADGES", "%d/%d" % [owned.size(), Economy.ACHIEVEMENTS.size()], Color("b18cff")],
		["BEST STREAK", "%d days" % int(st.get("best_streak", 0)), UIKit.MINT],
	]
	for t in tiles:
		var p := PanelContainer.new()
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UIKit.box(UIKit.SLOT, 18, Color(t[2], 0.4), 2, Color.TRANSPARENT, 0, 10.0))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(UIKit.label(t[1], 28, t[2], 900, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UIKit.label(t[0], 14, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
		p.add_child(v)
		grid.add_child(p)
	return grid


func _achievements() -> void:
	var owned: Array = GameState.profile.get("achievements", [])
	body.add_child(Page.heading("ACHIEVEMENTS", "%d / %d" % [owned.size(), Economy.ACHIEVEMENTS.size()], UIKit.GOLD))
	body.add_child(Page.wrap("Earn badges for everything you do, then pin your favourite three to your banner.", 21))
	for cat in CATS:
		var col: Color = CAT_COLORS[cat]
		var list := []
		var got := 0
		for a in Economy.ACHIEVEMENTS:
			if a["cat"] == cat:
				list.append(a)
				got += 1 if owned.has(a["id"]) else 0
		var cv: Array = Page.card(col)
		(cv[1] as VBoxContainer).add_child(Page.heading(cat.to_upper(), "%d / %d" % [got, list.size()], col))
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 14)
		for a in list:
			grid.add_child(_tile(a, owned.has(a["id"])))
		(cv[1] as VBoxContainer).add_child(grid)
		body.add_child(cv[0])


static func progress_of(a: Dictionary) -> float:
	if not a.has("stat"):
		return -1.0
	return clampf(float(Economy.achievement_stat(GameState.profile, a["stat"])) / float(a["need"]), 0.0, 1.0)


func _tile(a: Dictionary, got: bool) -> Control:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var badge := BadgeArt.new(a["id"], 104.0, got, progress_of(a))
	badge.size_flags_horizontal = SIZE_SHRINK_CENTER
	v.add_child(badge)
	var n := UIKit.label(a["name"], 17, UIKit.TEXT if got else UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size.x = 140
	v.add_child(n)
	Page.tappable(v, func() -> void: show_badge(get_tree().get_first_node_in_group("ui_root"), a["id"]))
	return v


## Details of one badge: how to earn it, the reward, progress and (if owned) pin to banner.
static func show_badge(host: Node, id: String) -> void:
	var a := Economy.achievement(id)
	var owned: Array = GameState.profile.get("achievements", [])
	var got := owned.has(id)
	var m := Modal.open(host, a["name"], 600)
	var badge := BadgeArt.new(id, 200.0, got, progress_of(a))
	badge.size_flags_horizontal = SIZE_SHRINK_CENTER
	m.content.add_child(badge)
	var tier: Dictionary = BadgeArt.TIERS[int(a["tier"])]
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.add_child(Page.chip(String(tier["name"]).to_upper(), tier["a"]))
	row.add_child(Page.chip(String(a["cat"]).to_upper(), CAT_COLORS.get(a["cat"], UIKit.CYAN)))
	row.add_child(Page.chip("+%s COINS" % UIKit.fmt_short(int(a["reward"])), UIKit.GOLD))
	m.content.add_child(row)
	var l := m.add_text(a["text"], 28, UIKit.TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if a.has("stat") and not got:
		var have := Economy.achievement_stat(GameState.profile, a["stat"])
		m.content.add_child(MilestoneCard.mini_bar(have, int(a["need"]), "%s / %s" % [UIKit.fmt(have), UIKit.fmt(int(a["need"]))], tier["a"]))
	if got:
		var badges: Array = GameState.profile.get("banner", {}).get("badges", []).duplicate()
		var pinned := badges.has(id)
		var pin := UIKit.button("UNPIN FROM BANNER" if pinned else "PIN TO BANNER", 26, not pinned, UIKit.PINK)
		pin.custom_minimum_size.y = 76
		pin.pressed.connect(func() -> void:
			if pinned:
				badges.erase(id)
			else:
				if badges.size() >= Economy.BANNER_BADGES:
					badges.pop_front()
				badges.append(id)
			pin.disabled = true
			var res := await GameState.set_banner(String(GameState.profile["banner"]["bg"]), badges)
			if res.get("ok", false):
				host.get_tree().call_group("ui_root", "show_toast", "Banner updated")
				host.get_tree().call_group("profile_page", "build")
			m.close())
		m.content.add_child(pin)
	else:
		m.add_text("Not earned yet.", 22).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _enter_tree() -> void:
	add_to_group("profile_page")
