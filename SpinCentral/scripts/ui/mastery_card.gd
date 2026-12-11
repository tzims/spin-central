class_name MasteryCard
extends PanelContainer
## One machine's mastery: the level track (spins played on it), rewards to claim, free-spin
## tokens, and the three long challenges that earn the machine's Legend badge.

var machine_id := ""
var _v: VBoxContainer
var _busy := false


func _init(p_machine: String = "") -> void:
	machine_id = p_machine
	size_flags_horizontal = SIZE_EXPAND_FILL


func _ready() -> void:
	var col := _color()
	add_theme_stylebox_override("panel", UIKit.box(UIKit.PANEL, 28, Color(col, 0.55), 2, Color(col, 0.18), 12, 22.0))
	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", 14)
	add_child(_v)
	_fill()


func _color() -> Color:
	var m := Machines.find(machine_id)
	return m.get("color", UIKit.CYAN)


func _fill() -> void:
	for ch in _v.get_children():
		ch.queue_free()
	var col := _color()
	var spins := GameState.machine_spins(machine_id)
	var level := Economy.mastery_level(spins)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.add_child(UIKit.label(LeaderboardView.machine_name(machine_id), 32, UIKit.TEXT, 900))
	top.add_child(UIKit.spacer())
	var toks := GameState.tokens(machine_id)
	if toks > 0:
		top.add_child(Page.chip("%d FREE SPIN%s" % [toks, "" if toks == 1 else "S"], UIKit.MINT))
	top.add_child(Page.chip("MASTERY %d/%d" % [level, Economy.MASTERY_SPINS.size()], col))
	_v.add_child(top)
	if level < Economy.MASTERY_SPINS.size():
		var lo: int = Economy.MASTERY_SPINS[level - 1]
		var hi: int = Economy.MASTERY_SPINS[level]
		var nxt: Dictionary = Economy.MASTERY_REWARDS[level]
		var what := "%s coins" % UIKit.fmt(Economy.mastery_coins(GameState.level, level + 1))
		if int(nxt["tokens"]) > 0:
			what += " + %d free spins" % int(nxt["tokens"])
		_v.add_child(MilestoneCard.mini_bar(spins - lo, hi - lo, "%s / %s spins to mastery %d  ·  %s" % [UIKit.fmt(spins), UIKit.fmt(hi), level + 1, what], col))
	else:
		_v.add_child(UIKit.label("Fully mastered!", 24, UIKit.GOLD, 900))
	_v.add_child(_track(level, col))
	var pending := _pending_levels(level)
	if not pending.is_empty():
		var coins := 0
		var tk := 0
		for lv in pending:
			coins += Economy.mastery_coins(GameState.level, lv)
			tk += int(Economy.MASTERY_REWARDS[lv - 1]["tokens"])
		var b := UIKit.button("CLAIM %s COINS%s" % [UIKit.fmt(coins), (" + %d FREE SPINS" % tk) if tk > 0 else ""], 25, true, col)
		b.add_theme_color_override("font_color", UIKit.BG_DEEP)
		b.custom_minimum_size.y = 72
		b.pressed.connect(_claim_levels.bind(pending, b))
		_v.add_child(b)
	_v.add_child(UIKit.label("CHALLENGES", 20, UIKit.TEXT_DIM, 900))
	var rec: Dictionary = GameState.profile.get("mastery", {}).get(machine_id, {})
	var done_all := true
	for ch in Economy.MASTERY_CHALLENGES:
		var have := int(rec.get(ch["id"], 0))
		var claimed: bool = rec.get("done", []).has(ch["id"])
		done_all = done_all and claimed
		_v.add_child(_challenge_row(ch, have, claimed, col))
	var legend: String = Economy.MASTERY_LEGEND.get(machine_id, "")
	if legend != "":
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(BadgeArt.new(legend, 64.0, done_all))
		row.add_child(Page.wrap("Finish all three: %s badge, +%s coins" % [Economy.achievement(legend)["name"], UIKit.fmt_short(int(Economy.achievement(legend)["reward"]))] if not done_all else "%s badge earned!" % Economy.achievement(legend)["name"], 20, UIKit.GOLD if done_all else UIKit.TEXT_DIM, 700))
		_v.add_child(row)


func _pending_levels(level: int) -> Array:
	var rec: Dictionary = GameState.profile.get("mastery", {}).get(machine_id, {})
	var out := []
	for lv in range(2, level + 1):
		if not rec.get("levels", []).has(lv):
			out.append(lv)
	return out


## Ten dots: claimed (filled), ready to claim (glowing), still to reach (hollow).
func _track(level: int, col: Color) -> Control:
	var rec: Dictionary = GameState.profile.get("mastery", {}).get(machine_id, {})
	var claimed: Array = rec.get("levels", [])
	var c := Control.new()
	c.custom_minimum_size.y = 54
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var n := Economy.MASTERY_SPINS.size()
		var step := (c.size.x - 40.0) / float(n - 1)
		var y := c.size.y * 0.42
		c.draw_line(Vector2(20, y), Vector2(c.size.x - 20, y), Color(1, 1, 1, 0.12), 4.0)
		c.draw_line(Vector2(20, y), Vector2(20 + step * (level - 1), y), Color(col, 0.8), 4.0)
		for k in n:
			var lv := k + 1
			var p := Vector2(20 + step * k, y)
			var reached := lv <= level
			var got := lv == 1 or claimed.has(lv)
			if reached and not got:
				UIKit.disc(c, p, 17, Color(col, 0.35))
			UIKit.disc(c, p, 12, col if reached else Color(0.2, 0.22, 0.27))
			if not reached:
				UIKit.disc(c, p, 8, UIKit.BG_DEEP)
			if int(Economy.MASTERY_REWARDS[k]["tokens"]) > 0:
				UIKit.disc(c, p + Vector2(0, 24), 4, UIKit.MINT if reached else Color(UIKit.MINT, 0.35))
		)
	return c


func _challenge_row(ch: Dictionary, have: int, claimed: bool, col: Color) -> Control:
	var target := int(ch["target"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var t := UIKit.label(ch["text"], 21, UIKit.TEXT_DIM if claimed else UIKit.TEXT, 700)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var reward := "%s coins + %d free spins" % [UIKit.fmt_short(int(ch["coins"])), int(ch["tokens"])]
	v.add_child(MilestoneCard.mini_bar(mini(have, target), target, "%s / %s  ·  %s" % [UIKit.fmt_short(mini(have, target)), UIKit.fmt_short(target), reward], col))
	row.add_child(v)
	if claimed:
		row.add_child(UIKit.label(" DONE ", 20, UIKit.MINT, 900))
	elif have >= target:
		var b := Page.small_button("CLAIM", col)
		b.pressed.connect(func() -> void:
			if _busy:
				return
			_busy = true
			b.disabled = true
			var res := await GameState.claim_mastery(machine_id, 0, ch["id"])
			_busy = false
			if res.get("ok", false):
				Sfx.play("bigwin")
				get_tree().call_group("ui_root", "burst_at", b.get_global_rect().get_center())
				get_tree().call_group("ui_root", "show_toast", "Challenge complete! +%s coins, +%d free spins" % [UIKit.fmt(int(res["reward"])), int(res["tokens"])])
				_fill()
			elif is_instance_valid(b):
				b.disabled = false)
		row.add_child(b)
	return row


func _claim_levels(levels: Array, b: Button) -> void:
	if _busy:
		return
	_busy = true
	b.disabled = true
	var center := b.get_global_rect().get_center()
	var coins := 0
	var toks := 0
	for lv in levels:
		var res := await GameState.claim_mastery(machine_id, int(lv))
		if not res.get("ok", false):
			break
		coins += int(res["reward"])
		toks += int(res["tokens"])
	_busy = false
	if coins > 0 or toks > 0:
		Sfx.play("levelup")
		get_tree().call_group("ui_root", "burst_at", center)
		get_tree().call_group("ui_root", "show_toast", "Mastery rewards: +%s coins%s" % [UIKit.fmt(coins), (", +%d free spins" % toks) if toks > 0 else ""])
	if is_inside_tree():
		_fill()
