class_name FriendsPage
extends Page
## Friends list, friend requests and the gift inbox. Gifts are paid by the game: sending one
## costs the sender nothing, so coins never move from one player to another.

var _friends := {}
var _gifts := {}
var _content: VBoxContainer


func _init() -> void:
	title = "Friends"


func build() -> void:
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 16)
	body.add_child(_content)
	_content.add_child(UIKit.label("Loading…", 24, UIKit.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER))
	await _load()
	if not is_inside_tree():
		return
	set_tabs(["FRIENDS", "REQUESTS", "GIFTS"], _show, 0)
	_badges()


func _load() -> void:
	var f := await GameState.social_call("friends")
	var g := await GameState.social_call("gifts")
	_friends = f if f.get("ok", false) else {"error": f.get("error", "network"), "friends": [], "incoming": [], "outgoing": []}
	_gifts = g if g.get("ok", false) else {"inbox": [], "can_open": 0}


func _badges() -> void:
	tab_badge(1, (_friends.get("incoming", []) as Array).size())
	tab_badge(2, (_gifts.get("inbox", []) as Array).size())


func _reload(show_tab: int) -> void:
	await _load()
	if is_inside_tree():
		_badges()
		_show(show_tab)


func _show(i: int) -> void:
	for ch in _content.get_children():
		ch.queue_free()
	if _friends.has("error"):
		_content.add_child(Page.wrap(ClubRules.error_text(String(_friends["error"])), 24, UIKit.TEXT_DIM))
		return
	match i:
		0:
			_friends_tab()
		1:
			_requests_tab()
		2:
			_gifts_tab()


# ---------------------------------------------------------------- friends

func _friends_tab() -> void:
	var cv: Array = Page.card(UIKit.CYAN)
	var v: VBoxContainer = cv[1]
	v.add_child(Page.heading("ADD A FRIEND", "%d / %d" % [(_friends["friends"] as Array).size(), int(_friends.get("max", Economy.FRIENDS_MAX))]))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var edit := LineEdit.new()
	edit.placeholder_text = "Their player name"
	edit.max_length = 16
	edit.custom_minimum_size.y = 72
	edit.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(edit)
	var add := Page.small_button("ADD", UIKit.CYAN, true, 120)
	add.custom_minimum_size.y = 72
	row.add_child(add)
	v.add_child(row)
	var err := Page.wrap("", 20, Color("ff8a8a"))
	v.add_child(err)
	var send := func() -> void:
		if edit.text.strip_edges() == "":
			return
		add.disabled = true
		var res := await GameState.social_call("friend_request", {"name": edit.text.strip_edges()})
		if not is_instance_valid(add):
			return
		add.disabled = false
		if res.get("ok", false):
			Sfx.play("levelup")
			toast("You're now friends!" if res.get("friends", false) else "Friend request sent")
			_reload(0)
		else:
			Sfx.play("deny")
			err.text = ClubRules.error_text(String(res.get("error", "")))
	add.pressed.connect(send)
	edit.text_submitted.connect(func(_t: String) -> void: send.call())
	var left := int(_friends.get("gifts_left", 0))
	v.add_child(Page.wrap("Send each friend a free gift of %s coins every day (%d left today). Gifts are on us: sending one never costs you coins, and you earn %d XP." % [UIKit.fmt(Economy.GIFT_AMOUNT), left, Economy.GIFT_XP], 20))
	_content.add_child(cv[0])

	var list: Array = _friends["friends"]
	if list.is_empty():
		_content.add_child(Page.wrap("No friends yet. Add someone by their player name, or meet people in a club.", 23, UIKit.TEXT_DIM, 600))
		return
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("seen", 0)) > int(b.get("seen", 0)))
	var gifted: Array = _friends.get("gifted", [])
	for f in list:
		_content.add_child(friend_row(self, f, gifted.has(f["uid"]), left > 0, func() -> void: _reload(0)))


## A friend (or club mate): their banner, when they last played, and gift / view buttons.
static func friend_row(page: Page, f: Dictionary, gifted: bool, can_gift: bool, on_change: Callable, extra: Control = null) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var art := BannerArt.new(f, true)
	v.add_child(art)
	Page.tappable(art, func() -> void: PlayerCard.open(page.get_tree().get_first_node_in_group("ui_root"), f, on_change))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var seen := Page.time_ago(int(f.get("seen", 0)))
	var info := "Mastery " + ", ".join(_mastery_bits(f)) if not _mastery_bits(f).is_empty() else ""
	var sub := UIKit.label(("Played " + seen if seen != "" else "") + ("  ·  " if seen != "" and info != "" else "") + info, 18, UIKit.TEXT_DIM, 700)
	sub.size_flags_horizontal = SIZE_EXPAND_FILL
	sub.clip_text = true
	row.add_child(sub)
	if extra:
		row.add_child(extra)
	if gifted:
		row.add_child(UIKit.label("GIFT SENT ✓ ", 19, UIKit.MINT, 900))
	else:
		var g := Page.small_button("GIFT", UIKit.GOLD, true, 110)
		g.disabled = not can_gift
		g.pressed.connect(func() -> void:
			g.disabled = true
			var res := await GameState.social_call("gift_send", {"uid": f["uid"]})
			if res.get("ok", false):
				Sfx.play("coins")
				page.burst(g)
				page.toast("Gift sent to %s! +%d XP" % [f["name"], Economy.GIFT_XP])
				on_change.call()
			else:
				Sfx.play("deny")
				page.toast(ClubRules.error_text(String(res.get("error", ""))))
				if is_instance_valid(g):
					g.disabled = false)
		row.add_child(g)
	v.add_child(row)
	return v


static func _mastery_bits(f: Dictionary) -> Array:
	var out := []
	var m: Variant = f.get("mastery")
	if typeof(m) == TYPE_DICTIONARY:
		for mid in m:
			if int(m[mid]) > 1:
				out.append("%s %d" % [LeaderboardView.machine_name(mid).split(" ")[0], int(m[mid])])
	return out


# ---------------------------------------------------------------- requests

func _requests_tab() -> void:
	var inc: Array = _friends["incoming"]
	var out: Array = _friends["outgoing"]
	if inc.is_empty() and out.is_empty():
		_content.add_child(Page.wrap("No friend requests right now.", 23, UIKit.TEXT_DIM, 600))
		return
	if not inc.is_empty():
		_content.add_child(UIKit.label("WANT TO BE FRIENDS", 22, UIKit.TEXT_DIM, 900))
	for f in inc:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.add_child(BannerArt.new(f, true))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UIKit.spacer())
		for pair in [["DECLINE", false], ["ACCEPT", true]]:
			var b := Page.small_button(pair[0], UIKit.MINT if pair[1] else UIKit.TEXT_DIM, pair[1], 150)
			b.pressed.connect(func() -> void:
				b.disabled = true
				var res := await GameState.social_call("friend_respond", {"uid": f["uid"], "accept": pair[1]})
				if res.get("ok", false) and pair[1]:
					Sfx.play("levelup")
					toast("You and %s are now friends" % f["name"])
				_reload(1))
			row.add_child(b)
		v.add_child(row)
		_content.add_child(v)
	if not out.is_empty():
		_content.add_child(UIKit.label("WAITING FOR A REPLY", 22, UIKit.TEXT_DIM, 900))
	for f in out:
		_content.add_child(BannerArt.new(f, true))


# ---------------------------------------------------------------- gifts

func _gifts_tab() -> void:
	var inbox: Array = _gifts.get("inbox", [])
	var can_open := int(_gifts.get("can_open", 0))
	var cv: Array = Page.card(UIKit.GOLD, not inbox.is_empty())
	var v: VBoxContainer = cv[1]
	v.add_child(Page.heading("GIFT INBOX", "%d waiting" % inbox.size(), UIKit.GOLD))
	v.add_child(Page.wrap("Each gift is %s coins from Spin Central, sent by a friend or club mate. You can open %d more today." % [UIKit.fmt(int(_gifts.get("amount", Economy.GIFT_AMOUNT))), maxi(0, can_open)], 21))
	if not inbox.is_empty():
		var n := mini(inbox.size(), maxi(0, can_open))
		var b := UIKit.button("OPEN %d GIFT%s · +%s" % [n, "" if n == 1 else "S", UIKit.fmt(n * Economy.GIFT_AMOUNT)], 28, true, UIKit.GOLD)
		b.add_theme_color_override("font_color", UIKit.BG_DEEP)
		b.custom_minimum_size.y = 82
		b.disabled = n <= 0
		b.pressed.connect(func() -> void:
			b.disabled = true
			var res := await GameState.social_call("gift_open")
			if res.get("ok", false):
				Sfx.play("bigwin")
				GameState.haptic(40, 0.8)
				burst(b)
				toast("Opened %d gift%s! +%s coins" % [int(res["opened"]), "" if int(res["opened"]) == 1 else "s", UIKit.fmt(int(res["reward"]))])
			else:
				toast(ClubRules.error_text(String(res.get("error", ""))))
			_reload(2))
		v.add_child(b)
	_content.add_child(cv[0])
	for g in inbox:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_child(_gift_icon())
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_child(UIKit.label(String(g.get("name", "A friend")), 25, UIKit.TEXT, 900))
		col.add_child(UIKit.label("sent you a gift  ·  " + Page.time_ago(int(g.get("at", 0))), 19, UIKit.TEXT_DIM, 700))
		row.add_child(col)
		row.add_child(UIKit.label(UIKit.fmt(Economy.GIFT_AMOUNT), 24, UIKit.GOLD, 900))
		_content.add_child(row)


static func _gift_icon() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(64, 64)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		UIKit.disc(c, c.size / 2.0, 32, Color(UIKit.GOLD, 0.16))
		BadgeArt.draw_icon(c, "gift", c.size / 2.0, 22, UIKit.GOLD))
	return c
