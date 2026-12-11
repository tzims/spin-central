class_name RewardsPage
extends Page
## Everything there is to collect, in one place: TODAY (daily reward and daily missions),
## WEEKLY (weekly missions and the leaderboards) and MASTERY (rewards for playing each machine).

var _timers: Array = [] ## [Label, Callable returning seconds left, prefix]
var _claiming := false


func _init() -> void:
	title = "Rewards"
	embedded = true


func build() -> void:
	set_tabs(["TODAY", "WEEKLY", "MASTERY"], _show, 0)
	_badges()
	GameState.profile_changed.connect(_on_profile)
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_tick)
	add_child(t)


func _on_profile() -> void:
	_badges()
	if is_visible_in_tree() and not _claiming:
		_show(tab)


func _badges() -> void:
	var c := RewardsPage.counts()
	tab_badge(0, int(c["today"]))
	tab_badge(1, int(c["weekly"]))
	tab_badge(2, int(c["mastery"]))


## How many things are waiting to be collected on each tab.
static func counts() -> Dictionary:
	var today := 1 if GameState.daily_status()["available"] else 0
	if GameState.starter_mission_open() and GameState.level >= Economy.STARTER_MISSION_LEVEL:
		today += 1
	for m in GameState.missions():
		if not m["claimed"] and int(m["progress"]) >= int(Economy.mission_template(m["id"])["target"]):
			today += 1
	var weekly := 1 if GameState.week_to_claim() else 0
	for m in GameState.weekly_missions():
		if not m["claimed"] and int(m["progress"]) >= int(Economy.mission_template(m["id"])["target"]):
			weekly += 1
	var mastery := 0
	for mid in Economy.PLAYABLE:
		mastery += GameState.mastery_claims(mid)
	return {"today": today, "weekly": weekly, "mastery": mastery, "total": today + weekly + mastery}


func _show(i: int) -> void:
	clear_body()
	_timers.clear()
	match i:
		0:
			if GameState.starter_mission_open():
				body.add_child(StarterMissionCard.new())
			body.add_child(_daily_card())
			body.add_child(_missions_card(false))
			body.add_child(SocialView.lobby_card(self))
		1:
			body.add_child(_missions_card(true))
			body.add_child(LeaderboardView.lobby_card(self))
		2:
			for mid in Economy.PLAYABLE:
				if GameState.level >= int(Economy.MACHINE_LEVEL.get(mid, 1)):
					body.add_child(MasteryCard.new(mid))
	var foot := UIKit.label("Virtual coins only · No real-money prizes · Coins have no cash value", 18, Color(UIKit.TEXT_DIM, 0.7), 500, HORIZONTAL_ALIGNMENT_CENTER)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(foot)
	body.add_child(UIKit.spacer(false, 20, true))


func _tick() -> void:
	if not is_visible_in_tree():
		return
	if tab == 0 and GameState.daily_status()["available"] and not _timers.is_empty() and String(_timers[0][2]) == "Next reward in ":
		_show(0) # a new day began while the page was open
		return
	for t in _timers:
		var l: Label = t[0]
		if is_instance_valid(l):
			l.text = String(t[2]) + UIKit.fmt_duration(maxi(0, int((t[1] as Callable).call())))


static func week_left() -> int:
	return Economy.week_starts_at(Economy.week_of(GameState.now()) + 1) - GameState.now()


# ---------------------------------------------------------------- daily reward

func _daily_card() -> Control:
	var st := GameState.daily_status()
	var available: bool = st["available"]
	var accent := UIKit.GOLD if available else UIKit.PURPLE
	var card := UIKit.panel(UIKit.PANEL, 28, Color(accent, 0.7 if available else 0.35), 22.0, Color(accent, 0.25) if available else Color.TRANSPARENT)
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
	var amounts := Economy.daily_rewards(GameState.level)
	for d in amounts.size():
		var claimed := d < slot or (d == slot and not available)
		var today := d == slot and available
		var box := PanelContainer.new()
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.PURPLE, 0.3) if claimed else UIKit.SLOT, 16, UIKit.GOLD if today else Color(UIKit.PURPLE, 0.3), 3 if today else 1, Color(UIKit.GOLD, 0.4) if today else Color.TRANSPARENT, 10, 6.0))
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 0)
		bv.add_child(UIKit.label("DAY %d" % (d + 1), 15, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
		var amount := UIKit.label(UIKit.fmt_short(int(amounts[d])), 24, UIKit.GOLD if d == 6 else UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER)
		if claimed:
			amount.text = "✓"
			amount.add_theme_color_override("font_color", UIKit.MINT)
		bv.add_child(amount)
		box.add_child(bv)
		days.add_child(box)
	v.add_child(days)
	if available:
		var b := UIKit.button("CLAIM %s COINS" % UIKit.fmt(st["reward"]), 30, true, UIKit.GOLD)
		b.add_theme_color_override("font_color", UIKit.BG_DEEP)
		b.custom_minimum_size.y = 80
		b.pressed.connect(_claim_daily.bind(b))
		v.add_child(b)
	else:
		var l := UIKit.label("", 22, UIKit.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(l)
		_timers.append([l, func() -> int: return int(GameState.daily_status()["seconds_left"]), "Next reward in "])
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
		Sfx.play("reward")
		GameState.haptic(40, 0.8)
		get_tree().call_group("ui_root", "burst_at", center)
		_show(tab)
		# the reason to come back: what tomorrow's reward is
		var day := int(GameState.daily_status()["streak"]) + 1
		var amount := int(Economy.DAILY_BETS[mini(day, Economy.DAILY_BETS.size()) - 1]) * Economy.bet_unit(GameState.level)
		toast("Come back tomorrow for Day %d: %s coins!" % [day, UIKit.fmt(amount)])
	else:
		if is_instance_valid(b):
			b.disabled = false
		toast("Couldn't claim right now. Please try again.")


# ---------------------------------------------------------------- missions

func _missions_card(weekly: bool) -> Control:
	var col := UIKit.GOLD if weekly else UIKit.CYAN
	var card := UIKit.panel(UIKit.PANEL, 28, Color(col, 0.45), 22.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UIKit.label("WEEKLY MISSIONS" if weekly else "DAILY MISSIONS", 28, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	var timer := UIKit.label("", 20, UIKit.TEXT_DIM, 700)
	head.add_child(timer)
	if weekly:
		_timers.append([timer, RewardsPage.week_left, "New in "])
	else:
		_timers.append([timer, func() -> int: return int(GameState.daily_status()["seconds_left"]), "New in "])
	v.add_child(head)
	var list := GameState.weekly_missions() if weekly else GameState.missions()
	var claimed := 0
	for m in list:
		v.add_child(_mission_row(m, weekly))
		claimed += 1 if m["claimed"] else 0
	if weekly:
		var a := Economy.achievement("weekly_all")
		v.add_child(UIKit.label("Finish all three for the %s badge" % a["name"] if claimed < 3 else "All done this week!", 19, UIKit.GOLD if claimed >= 3 else UIKit.TEXT_DIM, 700))
	_tick.call_deferred()
	return card


func _mission_row(m: Dictionary, weekly: bool) -> Control:
	var t := Economy.mission_template(m["id"])
	var target: int = t["target"]
	var progress: int = m["progress"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	var top_row := HBoxContainer.new()
	var text := UIKit.label(t["text"], 23, UIKit.TEXT_DIM if m["claimed"] else UIKit.TEXT, 700)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_row.add_child(text)
	top_row.add_child(UIKit.label("%s / %s" % [UIKit.fmt_short(progress), UIKit.fmt_short(target)], 20, UIKit.TEXT_DIM, 800))
	col.add_child(top_row)
	var bar := MeterBar.new(12)
	bar.color_a = UIKit.CYAN
	bar.color_b = UIKit.MINT
	bar.max_value = target
	bar.set_value(progress, false)
	col.add_child(bar)
	row.add_child(col)
	if m["claimed"]:
		row.add_child(UIKit.label("  DONE  ", 20, UIKit.MINT, 900))
	elif progress >= target:
		var b := Page.small_button("+" + UIKit.fmt_short(Economy.mission_reward(GameState.level, t)), UIKit.GOLD if weekly else UIKit.MINT, true, 120)
		b.pressed.connect(func() -> void:
			b.disabled = true
			_claiming = true
			var center := b.get_global_rect().get_center()
			var res := {}
			if weekly:
				res = await GameState.claim_weekly(m["id"])
			else:
				res = await GameState.claim_mission(m["id"])
			_claiming = false
			if res.get("ok", false):
				Sfx.play("reward")
				get_tree().call_group("ui_root", "burst_at", center)
				_show(tab)
			elif is_instance_valid(b):
				b.disabled = false)
		row.add_child(b)
	else:
		var reward := UIKit.label(UIKit.fmt_short(Economy.mission_reward(GameState.level, t)), 20, UIKit.GOLD, 900)
		reward.custom_minimum_size.x = 70
		reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(reward)
	return row
