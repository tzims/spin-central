class_name ClubPage
extends Page
## Clubs: find or create one; inside a club, the weekly Spinoff, club chat, members and the
## club leaderboard. Club ranks (from Spinoff results) give every member an XP bonus and
## unlock club-only banners and machine styles.

var _info := {}
var _content: VBoxContainer
var _chat_list: VBoxContainer
var _chat_timer: Timer
var _ends_label: Label
var _last_chat := ""


func _init() -> void:
	title = "Club"


func build() -> void:
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 16)
	body.add_child(_content)
	_chat_timer = Timer.new()
	_chat_timer.wait_time = 8.0
	_chat_timer.timeout.connect(_refresh_chat)
	add_child(_chat_timer)
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_tick)
	add_child(t)
	await _open()


func _open(start_tab: int = 0) -> void:
	_set_loading()
	for ch in header_right.get_children():
		ch.queue_free()
	if GameState.in_club():
		var res := await GameState.social_call("club_info")
		if not is_inside_tree():
			return
		if res.get("ok", false):
			_info = res
			_in_club_tabs(start_tab)
			return
		if res.get("error", "") != "no_club" and res.get("error", "") != "not_in_club":
			_show_error(res)
			return
	_info = {}
	set_tabs(["FIND", "TOP CLUBS", "INVITES"], _outside_tab, start_tab)


func _set_loading() -> void:
	for ch in _content.get_children():
		ch.queue_free()
	_content.add_child(UIKit.label("Loading…", 24, UIKit.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER))


func _show_error(res: Dictionary) -> void:
	for ch in _content.get_children():
		ch.queue_free()
	_content.add_child(Page.wrap(ClubRules.error_text(String(res.get("error", ""))), 24))


func _clear() -> void:
	_chat_timer.stop()
	_chat_list = null
	_ends_label = null
	for ch in _content.get_children():
		ch.queue_free()


func _tick() -> void:
	if _ends_label and is_instance_valid(_ends_label) and _info.has("spinoff"):
		var left := int(_info["spinoff"]["ends_at"]) - GameState.now()
		_ends_label.text = "Ends in " + UIKit.fmt_duration(maxi(0, left))


# ================================================================ not in a club

func _outside_tab(i: int) -> void:
	_clear()
	match i:
		0:
			_find_tab()
		1:
			_top_tab()
		2:
			_invites_tab()


func _find_tab() -> void:
	var cv: Array = Page.card(UIKit.BLUE, true)
	var v: VBoxContainer = cv[1]
	v.add_child(UIKit.label("PLAY TOGETHER", 30, UIKit.TEXT, 900))
	v.add_child(Page.wrap("Up to %d players. Beat another club in the weekly Spinoff to rank up." % Economy.CLUB_MAX, 22))
	if GameState.level < Economy.CLUB_LEVEL:
		v.add_child(ClubPage.level_bar())
	var create := UIKit.button("CREATE A CLUB · %s COINS" % UIKit.fmt_short(Economy.CLUB_CREATE_COST), 25, true, UIKit.BLUE)
	create.custom_minimum_size.y = 72
	if GameState.level < Economy.CLUB_CREATE_LEVEL:
		create.text = "CREATE A CLUB · LEVEL %d" % Economy.CLUB_CREATE_LEVEL
		create.disabled = true
	create.pressed.connect(func() -> void: ClubForms.create(_root(), func() -> void: _open()))
	v.add_child(create)
	_content.add_child(cv[0])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var edit := LineEdit.new()
	edit.placeholder_text = "Search clubs by name"
	edit.custom_minimum_size.y = 70
	edit.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(edit)
	var go := Page.small_button("SEARCH", UIKit.CYAN, true, 140)
	go.custom_minimum_size.y = 70
	row.add_child(go)
	_content.add_child(row)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	_content.add_child(list)
	var search := func() -> void:
		for ch in list.get_children():
			ch.queue_free()
		var res := await GameState.social_call("clubs_browse", {"q": edit.text.strip_edges()})
		if not is_instance_valid(list):
			return
		if not res.get("ok", false):
			list.add_child(Page.wrap(ClubRules.error_text(String(res.get("error", ""))), 22))
			return
		if (res["clubs"] as Array).is_empty():
			list.add_child(Page.wrap("No clubs found. Why not create one?", 22))
		for c in res["clubs"]:
			list.add_child(_club_row(c))
	go.pressed.connect(search)
	edit.text_submitted.connect(func(_t: String) -> void: search.call())
	search.call()


func _root() -> Node:
	return get_tree().get_first_node_in_group("ui_root")


## Progress towards the level clubs open at.
static func level_bar() -> Control:
	var p := MilestoneCard.xp_towards(GameState.level, GameState.xp, Economy.CLUB_LEVEL)
	return MilestoneCard.mini_bar(p[0], p[1], "Clubs open at level %d · %s XP to go" % [Economy.CLUB_LEVEL, UIKit.fmt(int(p[1]) - int(p[0]))], UIKit.CYAN)


## The suggestion shown on the Club page to players who aren't in a club yet: join one or start
## one. Both stay locked until level CLUB_LEVEL.
static func show_prompt(host: Node, on_join: Callable, on_create: Callable) -> Modal:
	var m := Modal.open(host, "Join the club!", 640)
	var art := ClubEmblem.new(3, 1, 3, 170.0)
	art.size_flags_horizontal = SIZE_SHRINK_CENTER
	m.content.add_child(art)
	m.add_text("Team up with up to %d players and win the weekly Club Spinoff together." % (Economy.CLUB_MAX - 1), 24, UIKit.TEXT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var locked := GameState.level < Economy.CLUB_LEVEL
	if locked:
		m.content.add_child(level_bar())
	var join := UIKit.button("JOIN A CLUB" if not locked else "JOIN A CLUB · LV %d" % Economy.CLUB_LEVEL, 28, true, UIKit.MINT)
	join.add_theme_color_override("font_color", UIKit.BG_DEEP)
	join.custom_minimum_size.y = 84
	join.disabled = locked
	join.pressed.connect(func() -> void:
		m.close()
		on_join.call())
	m.content.add_child(join)
	var make_locked := GameState.level < Economy.CLUB_CREATE_LEVEL
	var make := UIKit.button("CREATE A CLUB · %s" % UIKit.fmt_short(Economy.CLUB_CREATE_COST) if not make_locked else "CREATE A CLUB · LV %d" % Economy.CLUB_CREATE_LEVEL, 26, false, UIKit.BLUE)
	make.custom_minimum_size.y = 78
	make.disabled = make_locked
	make.pressed.connect(func() -> void:
		m.close()
		on_create.call())
	m.content.add_child(make)
	if locked:
		m.add_text("Browse now, join at level %d." % Economy.CLUB_LEVEL, 22).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return m


func _club_row(c: Dictionary) -> Control:
	var col: Color = ClubRules.PALETTE[int(c["color"]) % ClubRules.PALETTE.size()]
	var p := UIKit.panel(UIKit.PANEL, 24, Color(col, 0.45), 16.0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	h.add_child(ClubEmblem.from(c, 88.0))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var name := UIKit.label("%s  [%s]" % [c["name"], c["tag"]], 26, UIKit.TEXT, 900)
	name.clip_text = true
	v.add_child(name)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	chips.add_child(Page.chip(ClubRules.rank_name(int(c["rank"])).to_upper(), ClubEmblem.RANK_RIMS[int(c["rank"])]))
	chips.add_child(Page.chip("%d/%d" % [int(c["members"]), int(c.get("max", Economy.CLUB_MAX))], UIKit.CYAN))
	if int(c["min_level"]) > 1:
		chips.add_child(Page.chip("LV %d+" % int(c["min_level"]), UIKit.TEXT_DIM))
	v.add_child(chips)
	var d := UIKit.label(String(c.get("desc", "")), 18, UIKit.TEXT_DIM, 600)
	d.clip_text = true
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(d)
	h.add_child(v)
	var label: String = {"open": "JOIN", "request": "ASK", "invite": "INVITE"}.get(c["join"], "JOIN")
	var locked := GameState.level < Economy.CLUB_LEVEL
	var b := Page.small_button("LV %d" % Economy.CLUB_LEVEL if locked else label, UIKit.MINT if c["join"] == "open" else UIKit.CYAN, c["join"] != "invite" and not locked, 116)
	b.disabled = locked or c["join"] == "invite" or int(c["members"]) >= Economy.CLUB_MAX or GameState.level < int(c["min_level"])
	b.pressed.connect(_join.bind(String(c["id"]), b))
	h.add_child(b)
	Page.tappable(v, func() -> void: _preview(c))
	return p


func _join(cid: String, b: Button) -> void:
	b.disabled = true
	var res := await GameState.social_call("club_join", {"cid": cid})
	if res.get("ok", false):
		if res.get("requested", false):
			toast("Request sent. The club's leaders will let you know.")
			return
		Sfx.play("levelup")
		toast("Welcome to the club!")
		_open()
	else:
		Sfx.play("deny")
		toast(ClubRules.error_text(String(res.get("error", ""))))
		if is_instance_valid(b):
			b.disabled = false


## A club's public page: description and members.
func _preview(c: Dictionary) -> void:
	var m := Modal.open(_root(), String(c["name"]), 640)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(ClubEmblem.from(c, 120.0))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(UIKit.label("[%s]  ·  %s rank" % [c["tag"], ClubRules.rank_name(int(c["rank"]))], 24, UIKit.TEXT, 800))
	v.add_child(UIKit.label("Spinoffs won %d · lost %d" % [int(c["wins"]), int(c["losses"])], 21, UIKit.TEXT_DIM, 700))
	v.add_child(UIKit.label("%d of %d members" % [int(c["members"]), Economy.CLUB_MAX], 21, UIKit.TEXT_DIM, 700))
	top.add_child(v)
	m.content.add_child(top)
	if String(c.get("desc", "")) != "":
		m.add_text(c["desc"], 23, UIKit.TEXT)
	var list := VBoxContainer.new()
	m.content.add_child(list)
	var res := await GameState.social_call("club_info", {"cid": c["id"]})
	if res.get("ok", false) and is_instance_valid(list):
		for mem in res["members"]:
			list.add_child(_member_line(mem, false))


func _top_tab() -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	_content.add_child(list)
	var res := await GameState.social_call("clubs_top")
	if not is_instance_valid(list):
		return
	if not res.get("ok", false):
		list.add_child(Page.wrap(ClubRules.error_text(String(res.get("error", ""))), 22))
		return
	for c in res["clubs"]:
		var mine: bool = c.get("mine", false)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.CYAN, 0.12) if mine else UIKit.SLOT, 20, Color(UIKit.CYAN, 0.7) if mine else Color(1, 1, 1, 0.06), 2 if mine else 1, Color.TRANSPARENT, 0, 10.0))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var place := int(c["place"])
		var pl := UIKit.label("#%d" % place, 26, [UIKit.GOLD, Color("dfe6f2"), Color("e39a5b")][place - 1] if place <= 3 else UIKit.TEXT_DIM, 900)
		pl.custom_minimum_size.x = 64
		h.add_child(pl)
		h.add_child(ClubEmblem.from(c, 64.0))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		var n := UIKit.label("%s [%s]" % [c["name"], c["tag"]], 23, UIKit.TEXT, 900)
		n.clip_text = true
		v.add_child(n)
		v.add_child(UIKit.label("%s · %d members" % [ClubRules.rank_name(int(c["rank"])), int(c["members"])], 18, UIKit.TEXT_DIM, 700))
		h.add_child(v)
		var w := VBoxContainer.new()
		w.add_child(UIKit.label(str(int(c["wins"])), 28, UIKit.GOLD, 900, HORIZONTAL_ALIGNMENT_RIGHT))
		w.add_child(UIKit.label("WINS", 14, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_RIGHT))
		h.add_child(w)
		p.add_child(h)
		Page.tappable(p, func() -> void: _preview(c))
		list.add_child(p)


func _invites_tab() -> void:
	var res := await GameState.social_call("my_invites")
	if not is_inside_tree():
		return
	var list: Array = res.get("invites", [])
	if list.is_empty():
		_content.add_child(Page.wrap("No invites yet. Club leaders can invite you by your player name: %s" % GameState.profile.get("name", ""), 22))
		return
	for inv in list:
		var p := UIKit.panel(UIKit.PANEL, 24, UIKit.GLASS_EDGE, 16.0)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		h.add_child(ClubEmblem.from(inv, 72.0))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_child(UIKit.label("%s [%s]" % [inv["name"], inv["tag"]], 24, UIKit.TEXT, 900))
		v.add_child(UIKit.label("Invited by %s" % inv["from"], 19, UIKit.TEXT_DIM, 700))
		h.add_child(v)
		var b := Page.small_button("JOIN" if GameState.level >= Economy.CLUB_LEVEL else "LV %d" % Economy.CLUB_LEVEL, UIKit.MINT)
		b.disabled = GameState.level < Economy.CLUB_LEVEL
		b.pressed.connect(_join.bind(String(inv["cid"]), b))
		h.add_child(b)
		p.add_child(h)
		_content.add_child(p)


# ================================================================ in a club

func _in_club_tabs(start: int) -> void:
	for ch in header_right.get_children():
		ch.queue_free()
	if _info.get("my_role", "member") == "owner":
		var gear := IconButton.new("menu", 60, UIKit.CYAN)
		gear.pressed.connect(func() -> void: ClubForms.settings(_root(), _info["club"], func() -> void: _open(tab)))
		header_right.add_child(gear)
	set_tabs(["SPINOFF", "CHAT", "MEMBERS", "TOP"], _inside_tab, start)
	tab_badge(2, (_info.get("requests", []) as Array).size())


func _inside_tab(i: int) -> void:
	_clear()
	_content.add_child(_club_header())
	match i:
		0:
			_spinoff_tab()
		1:
			_chat_tab()
		2:
			_members_tab()
		3:
			_top_tab()


func _club_header() -> Control:
	var c: Dictionary = _info["club"]
	var col: Color = ClubRules.PALETTE[int(c["color"]) % ClubRules.PALETTE.size()]
	var p := UIKit.panel(UIKit.PANEL, 28, Color(col, 0.6), 18.0, Color(col, 0.2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	h.add_child(ClubEmblem.from(c, 116.0))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var name := UIKit.glow(UIKit.label(String(c["name"]), 32, UIKit.TEXT, 900), col, 10)
	name.clip_text = true
	v.add_child(name)
	var rank := int(c["rank"])
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	chips.add_child(Page.chip("[%s]" % c["tag"], col))
	chips.add_child(Page.chip(ClubRules.rank_name(rank).to_upper(), ClubEmblem.RANK_RIMS[rank]))
	var bonus := int(Economy.CLUB_RANKS[rank]["xp_bonus"])
	if bonus > 0:
		chips.add_child(Page.chip("+%d%% XP" % bonus, UIKit.MINT))
	v.add_child(chips)
	if rank < Economy.CLUB_RANKS.size() - 1:
		var lo := int(Economy.CLUB_RANKS[rank]["xp"])
		var hi := int(Economy.CLUB_RANKS[rank + 1]["xp"])
		v.add_child(MilestoneCard.mini_bar(int(c["xp"]) - lo, hi - lo, "%s / %s club XP to %s" % [UIKit.fmt(int(c["xp"])), UIKit.fmt(hi), ClubRules.rank_name(rank + 1)], ClubEmblem.RANK_RIMS[rank + 1]))
	else:
		v.add_child(UIKit.label("Top rank reached!", 20, UIKit.GOLD, 900))
	h.add_child(v)
	Page.tappable(p, func() -> void: ClubForms.ranks(_root(), rank))
	return p


# ---------------------------------------------------------------- Spinoff

func _spinoff_tab() -> void:
	var so: Dictionary = _info.get("spinoff", {})
	_claim_card()
	var c: Dictionary = _info["club"]
	var cv: Array = Page.card(UIKit.PINK, true)
	var v: VBoxContainer = cv[1]
	var head := HBoxContainer.new()
	head.add_child(UIKit.label("CLUB SPINOFF", 30, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	_ends_label = UIKit.label("", 21, UIKit.PINK, 800)
	head.add_child(_ends_label)
	v.add_child(head)
	_tick()
	if so.get("searching", false) or typeof(so.get("opp")) != TYPE_DICTIONARY:
		v.add_child(Page.wrap("Finding an opponent… Keep spinning: your points already count.", 23, UIKit.TEXT, 700))
		v.add_child(_side("YOUR CLUB", c, int(so.get("us", 0)), true))
	else:
		var opp: Dictionary = so["opp"]
		var us := int(so["us"])
		var them := int(opp["points"])
		var vs := HBoxContainer.new()
		vs.add_theme_constant_override("separation", 8)
		vs.add_child(_side(String(c["name"]), c, us, us >= them))
		var mid := UIKit.label("VS", 34, UIKit.PINK, 900, HORIZONTAL_ALIGNMENT_CENTER)
		mid.size_flags_vertical = SIZE_SHRINK_CENTER
		vs.add_child(mid)
		vs.add_child(_side(String(opp["name"]), opp, them, them > us))
		v.add_child(vs)
		v.add_child(_tug(us, them, ClubRules.PALETTE[int(c["color"]) % 10], ClubRules.PALETTE[int(opp.get("color", 3)) % 10]))
		var lead := us - them
		v.add_child(UIKit.label(("You're ahead by %s points" % UIKit.fmt(lead)) if lead > 0 else (("Behind by %s points. Every spin counts!" % UIKit.fmt(-lead)) if lead < 0 else "Neck and neck!"), 22, UIKit.MINT if lead > 0 else UIKit.GOLD, 800, HORIZONTAL_ALIGNMENT_CENTER))
	var today := int(so.get("my_today", 0))
	var cap := int(so.get("daily_cap", Economy.SPINOFF_DAILY_CAP))
	v.add_child(MilestoneCard.mini_bar(today, cap, "Your points today %d / %d  ·  this week %s" % [today, cap, UIKit.fmt(int(so.get("my_points", 0)))], UIKit.PINK))
	_content.add_child(cv[0])
	_treasury_card(c)

	var how: Array = Page.card(UIKit.CYAN)
	var hv: VBoxContainer = how[1]
	hv.add_child(UIKit.label("HOW SCORING WORKS", 24, UIKit.TEXT, 900))
	hv.add_child(Page.wrap("• Every spin scores points. Bigger bets score more.\n• Up to %d points per player a day." % cap, 22, UIKit.TEXT_DIM, 600))
	hv.add_child(UIKit.label("REWARDS FOR EVERYONE WHO PLAYED", 20, UIKit.TEXT_DIM, 900))
	var unit := Economy.bet_unit(GameState.level)
	hv.add_child(Page.wrap("Win: %s coins + %s XP · Take part: %s coins + %s XP\nEarn %d points to share the rewards. Club chests at %s, %s and %s points." % [UIKit.fmt_short(int(Economy.SPINOFF_WIN["bets"]) * unit), UIKit.fmt(Economy.SPINOFF_WIN["xp"]), UIKit.fmt_short(int(Economy.SPINOFF_TAKE_PART["bets"]) * unit), UIKit.fmt(Economy.SPINOFF_TAKE_PART["xp"]), Economy.SPINOFF_MIN_POINTS, UIKit.fmt_short(Economy.SPINOFF_CHESTS[0][0]), UIKit.fmt_short(Economy.SPINOFF_CHESTS[1][0]), UIKit.fmt_short(Economy.SPINOFF_CHESTS[2][0])], 21, UIKit.TEXT, 700))
	_content.add_child(how[0])

	_content.add_child(UIKit.label("TOP SPINNERS THIS WEEK", 22, UIKit.TEXT_DIM, 900))
	var shown := 0
	for mem in _info.get("members", []):
		if shown >= 8:
			break
		_content.add_child(_member_line(mem, true))
		shown += 1
	var lr: Variant = _info.get("last_result")
	if typeof(lr) == TYPE_DICTIONARY:
		_content.add_child(UIKit.label("LAST WEEK", 22, UIKit.TEXT_DIM, 900))
		var opp_name := String(lr.get("opp", {}).get("name", "the other club")) if typeof(lr.get("opp")) == TYPE_DICTIONARY else "the other club"
		var txt := ("Won %s to %s against %s" if lr["won"] else "Lost %s to %s against %s") % [UIKit.fmt(int(lr["us"])), UIKit.fmt(int(lr["them"])), opp_name]
		_content.add_child(Page.wrap(txt + "  ·  +%s club XP" % UIKit.fmt(int(lr.get("xp", 0))), 22, UIKit.MINT if lr["won"] else UIKit.TEXT, 800))


func _side(name: String, club: Dictionary, pts: int, leading: bool) -> Control:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var e := ClubEmblem.from(club, 92.0)
	e.size_flags_horizontal = SIZE_SHRINK_CENTER
	v.add_child(e)
	var n := UIKit.label(name, 20, UIKit.TEXT, 800, HORIZONTAL_ALIGNMENT_CENTER)
	n.clip_text = true
	n.custom_minimum_size.x = 200
	v.add_child(n)
	v.add_child(UIKit.glow(UIKit.label(UIKit.fmt(pts), 40, UIKit.GOLD if leading else UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER), UIKit.GOLD if leading else Color.TRANSPARENT, 10))
	return v


func _tug(us: int, them: int, ca: Color, cb: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = 26
	c.mouse_filter = MOUSE_FILTER_IGNORE
	var k := 0.5 if us + them == 0 else float(us) / float(us + them)
	c.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, c.size)
		UIKit.draw_box(c, r, cb, 999)
		if k > 0.0:
			UIKit.draw_box(c, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * k), r.size.y)), ca, 999)
		UIKit.disc(c, Vector2(r.size.x * k, r.size.y / 2.0), r.size.y * 0.7, Color.WHITE))
	return c


## The club treasury: members chip in coins; when it fills, everyone gets bonus XP for a week.
func _treasury_card(c: Dictionary) -> void:
	var goal := int(c.get("boost_goal", Economy.CLUB_BOOST_GOAL))
	var till := int(c.get("boost_until", 0))
	var cv: Array = Page.card(UIKit.GOLD)
	var v: VBoxContainer = cv[1]
	var head := HBoxContainer.new()
	head.add_child(UIKit.label("CLUB TREASURY", 24, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	head.add_child(UIKit.label("+%d%% XP FOR A WEEK" % Economy.CLUB_BOOST_XP, 19, UIKit.GOLD, 900))
	v.add_child(head)
	if till > GameState.now():
		var left := till - GameState.now()
		v.add_child(UIKit.label("XP boost on · %dd %dh left" % [left / 86400, (left % 86400) / 3600], 22, UIKit.MINT, 800))
	else:
		var have := int(c.get("chips", 0))
		v.add_child(MilestoneCard.mini_bar(have, goal, "%d / %d chip-ins" % [have, goal], UIKit.GOLD))
		var amount := Economy.chip_in_amount(GameState.level)
		var b := UIKit.button("CHIP IN %s" % UIKit.fmt_short(amount), 24, true, UIKit.GOLD)
		b.add_theme_color_override("font_color", UIKit.BG_DEEP)
		b.custom_minimum_size.y = 68
		b.disabled = not GameState.can_afford(amount)
		b.pressed.connect(func() -> void:
			b.disabled = true
			var res := await GameState.social_call("club_chip_in")
			if res.get("ok", false):
				Sfx.play("coins")
				burst(b)
				toast("Chipped in %s coins" % UIKit.fmt(int(res["amount"])))
			else:
				toast(ClubRules.error_text(String(res.get("error", ""))))
			_open(0))
		v.add_child(b)
	_content.add_child(cv[0])


## Last week's rewards, if this player took part and hasn't collected them.
func _claim_card() -> void:
	var ls: Dictionary = GameState.profile.get("last_spinoff", {})
	if ls.is_empty() or bool(ls.get("claimed", true)) or int(ls.get("points", 0)) <= 0:
		return
	var cv: Array = Page.card(UIKit.GOLD, true)
	var v: VBoxContainer = cv[1]
	v.add_child(UIKit.label("LAST WEEK'S SPINOFF", 26, UIKit.GOLD, 900))
	v.add_child(Page.wrap("You scored %s points for your club. Collect your share!" % UIKit.fmt(int(ls["points"])), 22, UIKit.TEXT, 700))
	var b := UIKit.button("COLLECT REWARD", 28, true, UIKit.GOLD)
	b.add_theme_color_override("font_color", UIKit.BG_DEEP)
	b.custom_minimum_size.y = 80
	b.pressed.connect(func() -> void:
		b.disabled = true
		var res := await GameState.social_call("claim_spinoff")
		if res.get("ok", false):
			Sfx.play("bigwin")
			GameState.haptic(60, 1.0)
			burst(b)
			if res.get("too_few", false):
				toast("Score %d points in a week to share the rewards." % Economy.SPINOFF_MIN_POINTS)
			else:
				var chest := ("  · club chest +%s" % UIKit.fmt(int(res["chest"]))) if int(res.get("chest", 0)) > 0 else ""
				toast(("Your club WON! +%s coins, +%s XP%s" if res["won"] else "Thanks for playing! +%s coins, +%s XP%s") % [UIKit.fmt(int(res["reward"])), UIKit.fmt(int(res["xp"])), chest])
		else:
			toast(ClubRules.error_text(String(res.get("error", ""))))
		_open(0))
	v.add_child(b)
	_content.add_child(cv[0])


# ---------------------------------------------------------------- chat

func _chat_tab() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var edit := LineEdit.new()
	edit.placeholder_text = "Say something to your club"
	edit.max_length = ClubRules.CHAT_MAX
	edit.custom_minimum_size.y = 70
	edit.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(edit)
	var send := Page.small_button("SEND", UIKit.CYAN, true, 120)
	send.custom_minimum_size.y = 70
	row.add_child(send)
	_content.add_child(row)
	var err := Page.wrap("", 19, Color("ff8a8a"))
	_content.add_child(err)
	_chat_list = VBoxContainer.new()
	_chat_list.add_theme_constant_override("separation", 10)
	_content.add_child(_chat_list)
	var do_send := func() -> void:
		var text := edit.text.strip_edges()
		if text == "":
			return
		err.text = ClubRules.error_text(ClubRules.check_text(text, ClubRules.CHAT_MAX)) if ClubRules.check_text(text, ClubRules.CHAT_MAX) != "" else ""
		if err.text != "":
			return
		send.disabled = true
		var res := await GameState.social_call("club_chat_send", {"text": text})
		if not is_instance_valid(send):
			return
		send.disabled = false
		if res.get("ok", false):
			edit.text = ""
			Sfx.play("click")
			_refresh_chat()
		else:
			err.text = ClubRules.error_text(String(res.get("error", "")))
	send.pressed.connect(do_send)
	edit.text_submitted.connect(func(_t: String) -> void: do_send.call())
	_content.add_child(Page.wrap("Tap a message to report it.", 18, UIKit.TEXT_DIM))
	_last_chat = ""
	_refresh_chat()
	_chat_timer.start()


func _refresh_chat() -> void:
	if not _chat_list or not is_instance_valid(_chat_list):
		_chat_timer.stop()
		return
	var res := await GameState.social_call("club_chat")
	if not _chat_list or not is_instance_valid(_chat_list) or not res.get("ok", false):
		return
	var msgs: Array = res["messages"]
	var key := str(msgs.size()) + (String(msgs[-1]["id"]) if not msgs.is_empty() else "")
	if key == _last_chat:
		return
	_last_chat = key
	for ch in _chat_list.get_children():
		ch.queue_free()
	if msgs.is_empty():
		_chat_list.add_child(Page.wrap("No messages yet. Say hello!", 22))
	# newest first, right under the box
	for k in range(msgs.size() - 1, -1, -1):
		_chat_list.add_child(_message(msgs[k]))


func _message(msg: Dictionary) -> Control:
	var at := int(msg.get("at", 0)) / 1000
	if msg.get("kind", "msg") == "event":
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.GOLD, 0.08), 999, Color(UIKit.GOLD, 0.35), 1, Color.TRANSPARENT, 0, 8.0))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var ev := String(msg.get("ev", ""))
		if ev == "ach" and not Economy.achievement(String(msg.get("ev_id", ""))).is_empty():
			h.add_child(BadgeArt.new(String(msg["ev_id"]), 48.0))
		else:
			var icon := Control.new()
			icon.custom_minimum_size = Vector2(48, 48)
			icon.draw.connect(func() -> void:
				BadgeArt.draw_icon(icon, {"level": "star", "win": "coin"}.get(ev, "shield"), icon.size / 2.0, 20, UIKit.GOLD))
			h.add_child(icon)
		var text := String(msg["text"])
		if ev == "ach":
			text += ": " + String(Economy.achievement(String(msg.get("ev_id", ""))).get("name", ""))
		var l := Page.wrap(text, 20, UIKit.TEXT, 800)
		h.add_child(l)
		h.add_child(UIKit.label(Page.time_ago(at), 15, UIKit.TEXT_DIM, 700))
		p.add_child(h)
		return p
	var mine: bool = msg.get("uid", "") == GameState.uid
	var row := HBoxContainer.new()
	if mine:
		row.add_child(UIKit.spacer())
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.BLUE, 0.35) if mine else UIKit.PANEL_HI, 22, Color(1, 1, 1, 0.08), 1, Color.TRANSPARENT, 0, 12.0))
	bubble.custom_minimum_size.x = 200
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(UIKit.label("%s  ·  %s" % ["You" if mine else String(msg.get("name", "")), Page.time_ago(at)], 16, UIKit.CYAN if not mine else UIKit.TEXT_DIM, 800))
	var long := String(msg["text"]).length() > 30
	var t := UIKit.label(String(msg["text"]), 22, UIKit.TEXT, 600)
	if long:
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(t)
	bubble.add_child(v)
	bubble.size_flags_horizontal = SIZE_EXPAND_FILL if long else SIZE_SHRINK_BEGIN
	row.add_child(bubble)
	if not mine:
		row.add_child(UIKit.spacer())
		Page.tappable(bubble, func() -> void: _report(msg))
	return row


func _report(msg: Dictionary) -> void:
	var m := Modal.open(_root(), "Report message?", 600)
	m.add_text("\"%s\"  from %s" % [msg["text"], msg.get("name", "")], 22, UIKit.TEXT)
	m.add_text("Our team will review it. Thanks for helping keep clubs friendly.", 21)
	var b := UIKit.button("REPORT", 26, true, UIKit.PINK)
	b.custom_minimum_size.y = 72
	b.pressed.connect(func() -> void:
		b.disabled = true
		await GameState.social_call("club_report", {"id": msg["id"]})
		toast("Reported. Thank you.")
		m.close())
	m.content.add_child(b)


# ---------------------------------------------------------------- members

func _members_tab() -> void:
	var role := String(_info.get("my_role", "member"))
	var c: Dictionary = _info["club"]
	if role != "member":
		var reqs: Array = _info.get("requests", [])
		if not reqs.is_empty():
			_content.add_child(UIKit.label("WANT TO JOIN", 22, UIKit.TEXT_DIM, 900))
		for r in reqs:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			var l := UIKit.label("%s  ·  LV %d" % [r["name"], int(r["level"])], 24, UIKit.TEXT, 800)
			l.size_flags_horizontal = SIZE_EXPAND_FILL
			h.add_child(l)
			for pair in [["NO", false], ["ACCEPT", true]]:
				var b := Page.small_button(pair[0], UIKit.MINT if pair[1] else UIKit.TEXT_DIM, pair[1], 120 if pair[1] else 80)
				b.pressed.connect(func() -> void:
					b.disabled = true
					var res := await GameState.social_call("club_request", {"uid": r["uid"], "accept": pair[1]})
					if not res.get("ok", false):
						toast(ClubRules.error_text(String(res.get("error", ""))))
					_open(2))
				h.add_child(b)
			_content.add_child(h)
		var inv := HBoxContainer.new()
		inv.add_theme_constant_override("separation", 10)
		var edit := LineEdit.new()
		edit.placeholder_text = "Invite a player by name"
		edit.custom_minimum_size.y = 68
		edit.size_flags_horizontal = SIZE_EXPAND_FILL
		inv.add_child(edit)
		var go := Page.small_button("INVITE", UIKit.CYAN, true, 130)
		go.custom_minimum_size.y = 68
		go.pressed.connect(func() -> void:
			if edit.text.strip_edges() == "":
				return
			go.disabled = true
			var res := await GameState.social_call("club_invite", {"name": edit.text.strip_edges()})
			if not is_instance_valid(go):
				return
			go.disabled = false
			toast("Invite sent" if res.get("ok", false) else ClubRules.error_text(String(res.get("error", ""))))
			if res.get("ok", false):
				_open(2))
		inv.add_child(go)
		_content.add_child(inv)
	var members: Array = _info.get("members", [])
	_content.add_child(Page.heading("MEMBERS", "%d / %d" % [members.size(), Economy.CLUB_MAX]))
	var gifted: Array = GameState.profile.get("gifts", {}).get("sent", [])
	for mem in members:
		var line := _member_line(mem, true)
		if mem["uid"] != GameState.uid:
			var g := Page.small_button("SENT ✓" if gifted.has(mem["uid"]) else "GIFT", UIKit.GOLD, not gifted.has(mem["uid"]), 104)
			g.disabled = gifted.has(mem["uid"]) or gifted.size() >= Economy.GIFT_SEND_CAP
			g.pressed.connect(func() -> void:
				g.disabled = true
				var res := await GameState.social_call("gift_send", {"uid": mem["uid"]})
				if res.get("ok", false):
					Sfx.play("coins")
					burst(g)
					g.text = "SENT ✓"
					toast("Gift sent to %s!" % mem["name"])
				else:
					toast(ClubRules.error_text(String(res.get("error", ""))))
					g.disabled = false)
			line.add_child(g)
			Page.tappable(line.get_child(0), func() -> void: _manage(mem, role))
		_content.add_child(line)
	var leave := UIKit.button("LEAVE CLUB", 22, false, UIKit.PINK)
	leave.custom_minimum_size.y = 66
	leave.pressed.connect(func() -> void:
		var m := Modal.open(_root(), "Leave %s?" % c["name"], 600)
		m.add_text("You'll stop earning points for this club and can't join another club for a day.%s" % ("\nYou lead this club: the next officer (or longest member) takes over." if role == "owner" else ""), 23, UIKit.TEXT)
		var b := UIKit.button("LEAVE", 26, true, UIKit.PINK)
		b.custom_minimum_size.y = 72
		b.pressed.connect(func() -> void:
			b.disabled = true
			var res := await GameState.social_call("club_leave")
			m.close()
			toast("You left the club" if res.get("ok", false) else ClubRules.error_text(String(res.get("error", ""))))
			_open(0))
		m.content.add_child(b))
	_content.add_child(leave)


func _member_line(mem: Dictionary, with_points: bool) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var info := HBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 10)
	var role := String(mem.get("role", "member"))
	var initial := Control.new()
	initial.custom_minimum_size = Vector2(56, 56)
	initial.mouse_filter = MOUSE_FILTER_IGNORE
	var col: Color = {"owner": UIKit.GOLD, "officer": UIKit.CYAN}.get(role, Color(UIKit.PURPLE, 0.7))
	initial.draw.connect(func() -> void:
		UIKit.disc(initial, initial.size / 2.0, 28, Color(col, 0.25))
		initial.draw_arc(initial.size / 2.0, 26, 0, TAU, 32, col, 2.5, true)
		UIKit.draw_text_centered(initial, String(mem["name"]).left(1).to_upper(), initial.size / 2.0, 26, Color.WHITE))
	info.add_child(initial)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	var name := UIKit.label(String(mem["name"]) + ("  (you)" if mem["uid"] == GameState.uid else ""), 23, UIKit.TEXT, 800)
	name.clip_text = true
	v.add_child(name)
	var sub := "LV %d" % int(mem.get("level", 1))
	if role != "member":
		sub = role.capitalize() + "  ·  " + sub
	v.add_child(UIKit.label(sub, 17, col if role != "member" else UIKit.TEXT_DIM, 800))
	info.add_child(v)
	if with_points:
		var pv := VBoxContainer.new()
		pv.add_child(UIKit.label(UIKit.fmt(int(mem.get("points", 0))), 23, UIKit.PINK, 900, HORIZONTAL_ALIGNMENT_RIGHT))
		pv.add_child(UIKit.label("PTS", 13, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_RIGHT))
		info.add_child(pv)
	h.add_child(info)
	return h


## View a club mate; leaders can promote, demote, remove or hand over the club.
func _manage(mem: Dictionary, my_role: String) -> void:
	var m := Modal.open(_root(), String(mem["name"]), 600)
	var card := await GameState.social_call("player_card", {"uid": mem["uid"]})
	if not is_instance_valid(m):
		return
	if card.get("ok", false):
		m.content.add_child(BannerArt.new(card["card"], true))
	var their := String(mem.get("role", "member"))
	var ops := []
	if their == "member" and ClubRules.can(my_role, "promote", their):
		ops.append(["promote", "MAKE OFFICER", UIKit.CYAN])
	if their == "officer" and ClubRules.can(my_role, "demote", their):
		ops.append(["demote", "MAKE MEMBER", UIKit.TEXT_DIM])
	if my_role == "owner":
		ops.append(["transfer", "MAKE CLUB LEADER", UIKit.GOLD])
	if ClubRules.can(my_role, "kick", their):
		ops.append(["kick", "REMOVE FROM CLUB", UIKit.PINK])
	if card.get("ok", false):
		var view := UIKit.button("VIEW PROFILE", 24, false, UIKit.CYAN)
		view.custom_minimum_size.y = 68
		view.pressed.connect(func() -> void:
			m.close()
			PlayerCard.open(_root(), card["card"]))
		m.content.add_child(view)
	for op in ops:
		var b := UIKit.button(op[1], 24, false, op[2])
		b.custom_minimum_size.y = 68
		b.pressed.connect(func() -> void:
			b.disabled = true
			var res := await GameState.social_call("club_member", {"uid": mem["uid"], "op": op[0]})
			m.close()
			toast("Done" if res.get("ok", false) else ClubRules.error_text(String(res.get("error", ""))))
			_open(2))
		m.content.add_child(b)
