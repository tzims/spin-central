class_name MagmaScreen
extends Control
## Magma Vaults machine screen. Each spin is settled in one go on the server (features
## included); this screen plays it back: reels, way wins, then an Eruption or Vault Lock.

signal exit_requested

const MACHINE_ID := MagmaMath.MACHINE_ID
const AUTO_SPINS := 25
const BIG_WIN_X := 15.0
const MIN_SPIN_TIME := 0.35
const WIN_TIERS := [[15.0, "BIG WIN"], [40.0, "SUPER WIN"], [100.0, "MEGA WIN"], [250.0, "EPIC WIN"]]

var bet_index := 1
var busy := false
var auto_left := 0
## Debug only: the next spin uses this seed (see main.gd --magma=lock / --magma=erupt).
var debug_seed := 0

var board: MagmaBoard
var feature_bar: PanelContainer
var feature_left: Label
var feature_won: Label
var board_bar: PanelContainer
var board_rank: Label
var board_points: Label
var board_gain: Label
var mastery_label: Label
var mastery_bar: MeterBar
var title_label: Label
var win_label: WinText
var hint_label: Label
var bet_value: Label
var bet_minus: IconButton
var bet_plus: IconButton
var spin_btn: SpinButton
var auto_btn: Button
var mission_text: Label
var mission_count: Label
var mission_bar: MeterBar
var mission_claim: Button
var _mission_id := ""
var _next_timer: Timer
var _exit_after_spin := false
var _spins_since_rank := 0
var _lock_total := 0

const HINT := "Land 6 Vaults to lock them in"


func _ready() -> void:
	bet_index = mini(clampi(GameState.bet_index_for(MACHINE_ID, 1), 0, MagmaMath.BETS.size() - 1), GameState.max_bet_index(MACHINE_ID))
	_next_timer = Timer.new()
	_next_timer.one_shot = true
	_next_timer.timeout.connect(_on_next_timer)
	add_child(_next_timer)
	_build()
	board.bet = current_bet()
	GameState.profile_changed.connect(_update_mission_strip)
	_update_mission_strip()
	var seed := int(GameState.machine_data(MACHINE_ID).get("seed", 0))
	if seed > 0:
		# the screen the player last saw (before any feature), rebuilt from that spin's seed
		var sc := MagmaMath.roll_screen(MagmaMath._seed(seed))
		board.set_screen(sc["grid"], sc["tiers"], sc["values"])
	_refresh()


# ---------------------------------------------------------------- layout

func _build() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 14)
	add_child(v)

	var head := HBoxContainer.new()
	var back := IconButton.new("back", 64)
	back.pressed.connect(_on_back)
	head.add_child(back)
	head.add_child(UIKit.spacer())
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 2)
	title_box.mouse_filter = MOUSE_FILTER_STOP
	title_label = UIKit.glow(UIKit.label("MAGMA VAULTS", 44, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER), MagmaArt.ORANGE, 18)
	title_box.add_child(title_label)
	var pill := PanelContainer.new()
	pill.mouse_filter = MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", UIKit.box(Color(MagmaArt.ORANGE, 0.12), 999, Color(MagmaArt.ORANGE, 0.6), 2, Color.TRANSPARENT, 0, 6.0))
	pill.add_child(UIKit.label("  HOW TO PLAY ›  ", 18, MagmaArt.ORANGE, 800))
	title_box.add_child(pill)
	title_box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("click")
			_show_rules())
	head.add_child(title_box)
	head.add_child(UIKit.spacer())
	var style := IconButton.new("palette", 64, MagmaArt.ORANGE)
	style.pressed.connect(func() -> void: StyleShop.open(get_tree().root, MACHINE_ID, func(id: String) -> void: board.theme_id = id))
	head.add_child(style)
	var info := IconButton.new("info", 64)
	info.pressed.connect(_show_rules)
	head.add_child(info)
	v.add_child(head)

	v.add_child(_build_mission_strip())

	# Vault Lock bar and the weekly board strip share one spot.
	var holder := Control.new()
	holder.custom_minimum_size.y = 62
	feature_bar = UIKit.panel(Color(0.22, 0.08, 0.03, 0.8), 999, MagmaArt.LAVA, 12.0, MagmaArt.LAVA_HOT)
	feature_bar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var fb := HBoxContainer.new()
	fb.add_theme_constant_override("separation", 10)
	fb.add_child(UIKit.label("VAULT LOCK", 26, UIKit.TEXT, 900))
	feature_left = UIKit.label("", 24, MagmaArt.LAVA_HOT, 800)
	fb.add_child(feature_left)
	fb.add_child(UIKit.spacer())
	feature_won = UIKit.label("", 24, UIKit.GOLD, 900)
	fb.add_child(feature_won)
	feature_bar.add_child(fb)
	feature_bar.visible = false
	holder.add_child(feature_bar)
	holder.add_child(_build_board_bar())
	v.add_child(holder)

	var bc := CenterContainer.new()
	board = MagmaBoard.new()
	board.theme_id = GameState.equipped(MACHINE_ID)
	bc.add_child(board)
	v.add_child(bc)

	var win_holder := Control.new()
	win_holder.custom_minimum_size.y = 84
	win_label = WinText.new(60, "gold")
	win_label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	win_holder.add_child(win_label)
	v.add_child(win_holder)
	hint_label = UIKit.label(HINT, 24, UIKit.TEXT_DIM, 600, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(hint_label)

	v.add_child(UIKit.spacer(true, 0, true))

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 22)
	var bet_box := VBoxContainer.new()
	bet_box.alignment = BoxContainer.ALIGNMENT_CENTER
	bet_box.add_child(UIKit.label("BET", 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
	var bet_row := HBoxContainer.new()
	bet_row.add_theme_constant_override("separation", 8)
	bet_minus = IconButton.new("minus", 62, MagmaArt.ORANGE)
	bet_minus.pressed.connect(_change_bet.bind(-1))
	bet_plus = IconButton.new("plus", 62, MagmaArt.ORANGE)
	bet_plus.pressed.connect(_change_bet.bind(1))
	bet_value = UIKit.label("", 36, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER)
	bet_value.custom_minimum_size.x = 96
	bet_row.add_child(bet_minus)
	bet_row.add_child(bet_value)
	bet_row.add_child(bet_plus)
	bet_box.add_child(bet_row)
	mastery_bar = MeterBar.new(10)
	mastery_bar.custom_minimum_size.x = 200
	mastery_bar.color_a = Color(MagmaArt.ORANGE, 0.7)
	mastery_bar.color_b = UIKit.GOLD
	bet_box.add_child(mastery_bar)
	mastery_label = UIKit.label("", 16, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER)
	bet_box.add_child(mastery_label)
	controls.add_child(bet_box)

	spin_btn = SpinButton.new(214)
	spin_btn.pressed.connect(_on_spin_pressed)
	controls.add_child(spin_btn)

	var auto_box := VBoxContainer.new()
	auto_box.alignment = BoxContainer.ALIGNMENT_CENTER
	auto_box.add_child(UIKit.label("AUTO", 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
	auto_btn = UIKit.button("%d×" % AUTO_SPINS, 28, false, MagmaArt.ORANGE)
	auto_btn.custom_minimum_size = Vector2(132, 64)
	auto_btn.pressed.connect(_on_auto_pressed)
	auto_box.add_child(auto_btn)
	controls.add_child(auto_box)
	v.add_child(controls)
	v.add_child(UIKit.spacer(false, 14, true))


func current_bet() -> int:
	return MagmaMath.BETS[bet_index]


# ---------------------------------------------------------------- weekly board strip

func _build_board_bar() -> Control:
	board_bar = UIKit.panel(Color(UIKit.PANEL, 0.8), 999, Color(UIKit.GOLD, 0.45), 10.0)
	board_bar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	board_bar.mouse_filter = MOUSE_FILTER_STOP
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	board_bar.add_child(h)
	h.add_child(Glyph.new("trophy", 30, UIKit.GOLD))
	board_rank = UIKit.label("", 22, UIKit.TEXT, 900)
	h.add_child(board_rank)
	h.add_child(UIKit.spacer())
	board_gain = UIKit.label("", 22, UIKit.MINT, 900)
	h.add_child(board_gain)
	board_points = UIKit.label("", 22, UIKit.GOLD, 900)
	h.add_child(board_points)
	h.add_child(UIKit.label(" ›", 26, UIKit.TEXT_DIM, 900))
	board_bar.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("click")
			LeaderboardView.open(get_tree().root, MACHINE_ID))
	GameState.profile_changed.connect(func() -> void: _update_board_bar(false))
	_update_board_bar.call_deferred(true)
	return board_bar


func _update_board_bar(fetch: bool) -> void:
	if not is_instance_valid(board_bar):
		return
	var boards := GameState.boards()
	if not boards.has(MACHINE_ID):
		board_rank.text = "WEEKLY BOARD"
		var left := Economy.MAX_BOARDS - boards.size()
		board_points.text = ("TAP TO ENTER · %d left" % left) if left > 0 else "2 BOARDS ENTERED"
		return
	board_points.text = "%s pts" % UIKit.fmt(int(boards[MACHINE_ID]))
	if board_rank.text == "" or board_rank.text == "WEEKLY BOARD":
		board_rank.text = "THIS WEEK"
	if fetch:
		var res := await GameState.leaderboard(MACHINE_ID, true)
		if is_instance_valid(board_rank) and res.get("ok", false) and int(res["me"]["rank"]) > 0:
			board_rank.text = "#%d of %d" % [int(res["me"]["rank"]), int(res["total"])]


func _show_points_gain(points: int) -> void:
	if points <= 0:
		return
	board_gain.text = "+%d" % points
	board_gain.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(board_gain, "modulate:a", 0.0, 0.5)
	_spins_since_rank += 1
	_update_board_bar(_spins_since_rank % 10 == 0)


# ---------------------------------------------------------------- mission strip

func _build_mission_strip() -> Control:
	var p := UIKit.panel(Color(UIKit.PANEL, 0.85), 22, Color(MagmaArt.ORANGE, 0.35), 14.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	p.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	mission_text = UIKit.label("", 22, UIKit.TEXT, 700)
	mission_text.size_flags_horizontal = SIZE_EXPAND_FILL
	mission_text.clip_text = true
	top.add_child(mission_text)
	mission_count = UIKit.label("", 22, UIKit.TEXT_DIM, 800)
	top.add_child(mission_count)
	col.add_child(top)
	mission_bar = MeterBar.new(12)
	mission_bar.color_a = MagmaArt.ORANGE
	mission_bar.color_b = UIKit.MINT
	col.add_child(mission_bar)
	row.add_child(col)
	mission_claim = UIKit.button("CLAIM", 22, true, UIKit.MINT)
	mission_claim.add_theme_color_override("font_color", UIKit.BG_DEEP)
	mission_claim.pressed.connect(_on_mission_claim)
	row.add_child(mission_claim)
	return p


func _update_mission_strip() -> void:
	if mission_text == null:
		return
	var best: Dictionary = {}
	var best_score := -1.0
	for m in GameState.missions():
		if m["claimed"]:
			continue
		var t := Economy.mission_template(m["id"])
		var ratio := float(m["progress"]) / float(t["target"])
		var score := 2.0 if ratio >= 1.0 else ratio
		if score > best_score:
			best_score = score
			best = m
	mission_claim.visible = false
	if best.is_empty():
		_mission_id = ""
		mission_text.text = "All missions done · new ones tomorrow"
		mission_count.text = ""
		mission_bar.max_value = 1
		mission_bar.set_value(1, false)
		return
	var tmpl := Economy.mission_template(best["id"])
	_mission_id = best["id"]
	mission_text.text = "MISSION  ·  " + String(tmpl["text"])
	mission_bar.max_value = tmpl["target"]
	mission_bar.set_value(best["progress"], true, 0.4)
	if int(best["progress"]) >= int(tmpl["target"]):
		mission_count.text = ""
		mission_claim.text = "+" + UIKit.fmt_short(tmpl["reward"])
		mission_claim.visible = true
	else:
		mission_count.text = "%d / %d" % [int(best["progress"]), int(tmpl["target"])]


func _on_mission_claim() -> void:
	if _mission_id == "":
		return
	mission_claim.disabled = true
	var res := await GameState.claim_mission(_mission_id)
	mission_claim.disabled = false
	if res.get("ok", false):
		Sfx.play("levelup")
		get_tree().call_group("ui_root", "burst_at", mission_claim.get_global_rect().get_center())
	else:
		_toast(_error_text(res))


func _error_text(res: Dictionary) -> String:
	match String(res.get("error", "")):
		"network":
			return "No connection. Check your internet and try again."
		"not_enough_coins":
			return "Not enough coins for that bet"
		"bet_locked":
			return "That bet isn't unlocked yet"
		"machine_locked":
			return "Magma Vaults opens at level %d" % Economy.machine_level(MACHINE_ID)
		"too_fast":
			return "Slow down a little"
	return "Something went wrong. Please try again."


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_on_spin_pressed()
		get_viewport().set_input_as_handled()


func _on_spin_pressed() -> void:
	if auto_left > 0:
		auto_left = 0
		_refresh()
		if busy:
			board.hurry()
		return
	if busy:
		board.hurry()
		return
	Sfx.play("click", 0.8)
	spin()


func _on_auto_pressed() -> void:
	if auto_left > 0:
		auto_left = 0
		_refresh()
		return
	auto_left = AUTO_SPINS
	_refresh()
	if not busy:
		spin()


func _change_bet(delta: int) -> void:
	if busy:
		Sfx.play("deny")
		return
	var ni := bet_index + delta
	if ni < 0 or ni >= MagmaMath.BETS.size():
		Sfx.play("deny")
		return
	if ni > GameState.max_bet_index(MACHINE_ID):
		Sfx.play("deny")
		_toast(_bet_lock_text(ni))
		return
	bet_index = ni
	GameState.set_bet_index(MACHINE_ID, bet_index)
	board.bet = current_bet()
	_refresh()


func _bet_lock_text(i: int) -> String:
	var need_lv: int = VoltMath.BET_UNLOCK_LEVEL[i]
	var need_m: int = VoltMath.BET_MASTERY[i]
	var spins_needed: int = Economy.MASTERY_SPINS[need_m - 1] - GameState.machine_spins(MACHINE_ID)
	var parts := []
	if GameState.level < need_lv:
		parts.append("reach level %d" % need_lv)
	if GameState.mastery(MACHINE_ID) < need_m:
		parts.append("play %s more spins here" % UIKit.fmt(spins_needed))
	return "%s bet: %s" % [UIKit.fmt_short(MagmaMath.BETS[i]), " and ".join(parts)]


func _on_back() -> void:
	auto_left = 0
	if busy:
		_exit_after_spin = true
		board.hurry()
		return
	exit_requested.emit()


func _on_next_timer() -> void:
	if not busy and auto_left > 0:
		spin()


func _toast(text: String) -> void:
	get_tree().call_group("ui_root", "show_toast", text)


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


# ---------------------------------------------------------------- spin flow

func spin() -> void:
	if busy:
		return
	var bet := current_bet()
	if not GameState.can_afford(bet):
		auto_left = 0
		_refresh()
		_handle_cant_afford()
		return
	busy = true
	board.clear_wins()
	board.lock_mode = false
	win_label.set_text("", false)
	hint_label.text = " "
	var quick := auto_left > 0
	Sfx.play("spin", 0.9, -6.0)
	_refresh()
	board.start_spin()
	var started := Time.get_ticks_msec()
	var res := await GameState.spin(MACHINE_ID, bet_index, bet, [], debug_seed)
	debug_seed = 0
	if not res.get("ok", false):
		var sc := MagmaMath.random_screen(RandomNumberGenerator.new())
		await board.stop_on(sc["grid"], sc["tiers"], sc["values"], true)
		busy = false
		auto_left = 0
		_refresh()
		_toast(_error_text(res))
		return
	var r: Dictionary = res["spin"]
	var waited := (Time.get_ticks_msec() - started) / 1000.0
	if waited < MIN_SPIN_TIME:
		await _wait(MIN_SPIN_TIME - waited)
	await board.stop_on(r["grid"], r["tiers"], r["values"], quick)
	await _present(r, bet)
	GameState.reveal_coins()
	_show_points_gain(int(res.get("points", 0)))
	busy = false
	_refresh()
	if _exit_after_spin:
		_exit_after_spin = false
		_on_back()
		return
	if auto_left > 0:
		auto_left -= 1
		_refresh()
		if auto_left > 0:
			# a feature pauses autoplay for a moment so it can sink in
			_next_timer.start(1.2 if (r["triggered"] or r["erupted"]) else 0.35)


func _present(r: Dictionary, bet: int) -> void:
	var ways: Array = r["ways"]
	var total: int = int(r["total_win"])
	var feature: bool = r["triggered"] or r["erupted"]
	if not ways.is_empty():
		board.show_ways(ways)
		Sfx.play("zap", 0.8)
		GameState.haptic(30, 0.7)
		if feature:
			win_label.set_text("WIN " + UIKit.fmt(int(r["ways_win"])), true)
			await _wait(0.9)
	if r["erupted"]:
		await _eruption(r["eruption"], bet)
	if r["triggered"]:
		await _vault_lock(r, bet)
	if total <= 0:
		hint_label.text = HINT
		return
	var ratio := float(total) / float(bet)
	if ratio >= BIG_WIN_X:
		await _celebrate(total, bet, "%dx your bet" % int(ratio))
		win_label.set_text("WIN " + UIKit.fmt(total), true)
	else:
		await _count_win(total, ratio)
	hint_label.text = HINT


# ---------------------------------------------------------------- Eruption

func _eruption(e: Dictionary, bet: int) -> void:
	board.clear_wins()
	hint_label.text = "ERUPTION!"
	Sfx.play("overload", 0.85)
	_shake(18.0)
	GameState.haptic(120, 1.0)
	await _banner("ERUPTION!", MagmaArt.LAVA_HOT, 0.8)
	for c in e["reels"]:
		board.pour_lava(int(c))
		Sfx.play("charge", 0.7, -2.0)
		_shake(8.0)
		await _wait(0.28)
	await _wait(0.35)
	var grid: Array = e["grid"]
	var tiers: Array = e["tiers"]
	var values: Array = e["values"]
	for i in e["upgraded"]:
		board.set_cell(int(i), MagmaMath.VAULT, int(tiers[i]), int(values[i]), true)
		board.add_float(MagmaMath.TIER_NAMES[int(tiers[i])].to_upper() + "!", board.cell_rect(int(i)).get_center() + Vector2(0, -40), MagmaArt.tier_color(int(tiers[i])), 22)
		Sfx.play("retrigger", 1.1, -4.0)
		await _wait(0.2)
	for i in e["created"]:
		board.set_cell(int(i), MagmaMath.VAULT, int(tiers[i]), int(values[i]), true)
		Sfx.play("wild_land", 0.9 + randf() * 0.2)
		await _wait(0.14)
	await _wait(0.4)
	board.clear_floats()
	await _crack_vaults(grid, tiers, values, bet, "ERUPTION")


## Every Vault pays, one after another, counting up.
func _crack_vaults(_grid: Array, tiers: Array, values: Array, bet: int, what: String) -> void:
	var sum := 0
	var n := 0
	for i in MagmaMath.CELLS:
		if int(tiers[i]) > 0:
			n += 1
	var step := clampf(1.6 / maxf(n, 1), 0.07, 0.22)
	var k := 0
	for i in MagmaMath.CELLS:
		if int(tiers[i]) == 0:
			continue
		var x := int(values[i]) * bet
		sum += x
		board.view(i).celebrate()
		board.add_float("+" + UIKit.fmt_short(x), board.cell_rect(i).get_center(), MagmaArt.tier_color(int(tiers[i])), 24)
		Sfx.play("coin", 0.9 + k * 0.04, -3.0)
		win_label.set_text("%s %s" % [what, UIKit.fmt(sum)], false)
		if feature_bar.visible:
			feature_won.text = UIKit.fmt(sum)
		k += 1
		await _wait(step)
	win_label.punch(1.12)
	Sfx.play("coins")
	await _wait(0.6)


# ---------------------------------------------------------------- Vault Lock

func _vault_lock(r: Dictionary, bet: int) -> void:
	var L: Dictionary = r["lock"]
	board.clear_wins()
	Sfx.play("overload")
	_shake(22.0)
	GameState.haptic(140, 1.0)
	# the Vaults on screen glow, then lock
	for i in MagmaMath.CELLS:
		if int(r["tiers"][i]) > 0:
			board.view(i).celebrate()
	await _wait(0.6)
	var o := WinOverlay.new()
	get_tree().root.add_child.call_deferred(o)
	await o.ready
	await o.run("VAULT LOCK!", -1, "Your Vaults lock in place for %d respins.\nEvery new Vault resets them.\nThree of a tier in a line fuse into a bigger one." % MagmaMath.RESPINS, MagmaArt.LAVA_HOT)
	_set_lock_mode(true)
	board.set_screen(_vault_grid(r["grid"], r["tiers"]), r["tiers"], r["values"])
	_lock_total = 0
	_set_respins(MagmaMath.RESPINS)
	await _wait(0.5)
	for f in L["start_fusions"]:
		await _fusion(f, bet)
	var last_tiers: Array = L["start_tiers"]
	var shown := MagmaMath.RESPINS
	for fr in L["frames"]:
		# a respin is used up; empty spaces flicker like spinning reels, then new Vaults drop in
		shown -= 1
		_set_respins(shown)
		board.flicker_empty(0.7)
		Sfx.play("spin", 1.3, -10.0)
		await _wait(0.75)
		var landed: Array = fr["landed"]
		for l in landed:
			board.set_cell(int(l[0]), MagmaMath.VAULT, int(l[1]), int(l[2]), true)
			Sfx.play("wild_land", 0.85 + randf() * 0.3)
			GameState.haptic(20, 0.6)
			_shake(4.0)
			await _wait(0.18)
		if not landed.is_empty():
			Sfx.play("retrigger", 1.0, -6.0)
		shown = int(fr["respins"])
		_set_respins(shown)
		if int(fr["surge"]) >= 0:
			await _surge(int(fr["surge"]), fr, bet)
		for f in fr["fusions"]:
			await _fusion(f, bet)
		# settle on exactly the frame's state
		board.set_screen(_vault_grid(r["grid"], fr["tiers"]), fr["tiers"], fr["values"])
		last_tiers = fr["tiers"]
		_update_lock_total(fr["values"], bet)
		await _wait(0.35)
	if L["grand"]:
		Sfx.play("megawin")
		_shake(30.0)
		await _banner("GRAND!  %s" % UIKit.fmt(MagmaMath.GRAND_X * bet), UIKit.GOLD, 1.6)
	hint_label.text = "Every Vault pays"
	await _crack_vaults(r["grid"], L["tiers"], L["values"], bet, "VAULT LOCK")
	if L["grand"]:
		win_label.set_text("VAULT LOCK " + UIKit.fmt(int(r["feature_win"])), true)
	_set_lock_mode(false)
	board.set_screen(_mixed_grid(r["grid"], last_tiers), L["tiers"], L["values"])


func _set_lock_mode(on: bool) -> void:
	board.lock_mode = on
	title_label.text = "VAULT LOCK" if on else "MAGMA VAULTS"
	if on:
		feature_bar.visible = true
		feature_bar.modulate.a = 0.0
		create_tween().tween_property(feature_bar, "modulate:a", 1.0, 0.25)
		feature_won.text = "0"
	else:
		feature_bar.visible = false
	board_bar.visible = not feature_bar.visible


func _set_respins(n: int) -> void:
	var dots := ""
	for k in MagmaMath.RESPINS:
		dots += "●" if k < n else "○"
	feature_left.text = " %s  %d RESPIN%s" % [dots, n, "" if n == 1 else "S"]


func _update_lock_total(values: Array, bet: int) -> void:
	var s := 0
	for v in values:
		s += int(v)
	feature_won.text = UIKit.fmt(s * bet)


func _vault_grid(grid: Array, tiers: Array) -> Array:
	var g := []
	for i in MagmaMath.CELLS:
		g.append(MagmaMath.VAULT if int(tiers[i]) > 0 else int(grid[i]))
	return g


## After the feature: the Vaults where they ended, the original symbols everywhere else.
func _mixed_grid(grid: Array, tiers: Array) -> Array:
	return _vault_grid(grid, tiers)


func _fusion(f: Dictionary, bet: int) -> void:
	Sfx.play("charge", 1.2)
	await board.fuse(f["cells"], int(f["into"]), int(f["tier"]), int(f["value"]))
	var tier := int(f["tier"])
	board.add_float("FUSED! " + MagmaMath.TIER_NAMES[tier].to_upper(), board.cell_rect(int(f["into"])).get_center() + Vector2(0, -50), MagmaArt.tier_color(tier), 22)
	Sfx.play("retrigger", 0.9 + tier * 0.1)
	_shake(10.0 + tier * 4.0)
	GameState.haptic(60, 1.0)
	if int(f["jackpot"]) >= 0:
		var jp: Array = MagmaMath.JACKPOTS[int(f["jackpot"])]
		Sfx.play("bigwin")
		get_tree().call_group("ui_root", "burst_at", board.get_global_rect().get_center())
		await _banner("%s JACKPOT  %s" % [jp[0], UIKit.fmt(int(jp[1]) * bet)], UIKit.GOLD, 1.5)
	await _wait(0.35)
	board.clear_floats()


func _surge(col: int, fr: Dictionary, bet: int) -> void:
	hint_label.text = "MAGMA SURGE!"
	board.pour_lava(col)
	Sfx.play("overload", 1.2, -4.0)
	_shake(12.0)
	await _wait(0.45)
	var tiers: Array = fr["tiers"]
	var values: Array = fr["values"]
	for r in MagmaMath.ROWS:
		var i := MagmaMath.idx(col, r)
		var v: MagmaCell = board.view(i)
		if is_instance_valid(v) and v.symbol == MagmaMath.VAULT and v.tier < MagmaMath.T_GOLD:
			# show the upgrade before any fusion uses it (fusions may change it again)
			var t := v.tier + 1
			board.set_cell(i, MagmaMath.VAULT, t, maxi(int(values[i]) if int(tiers[i]) == t else 0, 1), true)
			Sfx.play("retrigger", 1.2, -6.0)
			await _wait(0.12)
	await _wait(0.3)
	hint_label.text = "New Vaults reset the respins"


## A big word across the board for a moment.
func _banner(text: String, col: Color, hold: float) -> void:
	var l := UIKit.glow(UIKit.label(text, 72, col, 900, HORIZONTAL_ALIGNMENT_CENTER), col, 26)
	l.add_theme_font_override("font", UIKit.display_font())
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.01))
	l.add_theme_constant_override("outline_size", 14)
	add_child(l)
	l.size = Vector2(size.x, 140)
	l.position = board.get_global_rect().get_center() - get_global_rect().position - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2(0.3, 0.3)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)
	await tw.finished


# ---------------------------------------------------------------- wins

func _count_win(total: int, ratio: float) -> void:
	Sfx.play("win")
	Sfx.play("coins" if ratio >= 2.0 else "coin", randf_range(0.97, 1.04))
	var dur := clampf(0.35 + ratio * 0.08, 0.35, 1.2)
	win_label.set_text("WIN " + UIKit.fmt(0), true)
	var tw := create_tween()
	tw.tween_method(func(x: float) -> void: win_label.set_text("WIN " + UIKit.fmt(int(x)), false), 0.0, float(total), dur).set_ease(Tween.EASE_OUT)
	var ticks := int(dur / 0.09)
	for k in ticks:
		Sfx.play("coin", randf_range(0.96, 1.05), -7.0)
		await _wait(0.09)
	if tw.is_running():
		await tw.finished
	win_label.punch(1.12)


func _tier_colour(k: int) -> Color:
	return [UIKit.GOLD, MagmaArt.LAVA_HOT, UIKit.PINK, Color.WHITE][clampi(k, 0, 3)]


func _celebrate(total: int, bet: int, sub: String) -> void:
	var ratio := float(total) / float(bet)
	var tiers := []
	for k in range(1, WIN_TIERS.size()):
		if ratio >= WIN_TIERS[k][0]:
			tiers.append([int(WIN_TIERS[k][0] * bet), WIN_TIERS[k][1], _tier_colour(k)])
	Sfx.play("megawin" if ratio >= 100.0 else "bigwin")
	_shake(12.0 + minf(ratio, 200.0) * 0.08)
	var o := WinOverlay.new()
	get_tree().root.add_child.call_deferred(o)
	await o.ready
	await o.run(WIN_TIERS[0][1], total, sub, UIKit.GOLD, clampf(1.6 + ratio / 35.0, 1.8, 6.0), tiers)


func _shake(amount: float) -> void:
	var base := position
	var tw := create_tween()
	for k in 7:
		var f := amount * (1.0 - k / 7.0)
		tw.tween_property(self, "position", base + Vector2(randf_range(-f, f), randf_range(-f, f)), 0.035)
	tw.tween_property(self, "position", base, 0.05)


func _refresh() -> void:
	bet_value.text = UIKit.fmt_short(current_bet())
	bet_minus.disabled = busy or bet_index == 0
	bet_plus.disabled = busy or bet_index >= MagmaMath.BETS.size() - 1
	var ml := GameState.mastery(MACHINE_ID)
	if ml >= Economy.MASTERY_SPINS.size():
		mastery_label.text = "MASTERY %d  ·  MAX" % ml
		mastery_bar.max_value = 1.0
		mastery_bar.set_value(1.0, false)
	else:
		var spins := GameState.machine_spins(MACHINE_ID)
		var from: int = Economy.MASTERY_SPINS[ml - 1] if ml >= 1 else 0
		var to: int = Economy.MASTERY_SPINS[ml]
		mastery_label.text = "MASTERY %d  ·  %d/%d SPINS" % [ml, spins, to]
		mastery_bar.max_value = maxf(to - from, 1.0)
		mastery_bar.set_value(spins - from, true, 0.3)
	if auto_left > 0:
		spin_btn.set_texts("STOP", "AUTO %d" % auto_left, MagmaArt.ORANGE)
	else:
		spin_btn.set_texts("SPIN", UIKit.fmt(current_bet()), MagmaArt.LAVA)
	auto_btn.text = "ON" if auto_left > 0 else "%d×" % AUTO_SPINS


# ---------------------------------------------------------------- out of coins

func _handle_cant_afford() -> void:
	for i in range(bet_index, -1, -1):
		if GameState.can_afford(MagmaMath.BETS[i]):
			bet_index = i
			GameState.set_bet_index(MACHINE_ID, bet_index)
			board.bet = current_bet()
			_refresh()
			_toast("Bet lowered to %s" % UIKit.fmt_short(current_bet()))
			return
	Sfx.play("deny")
	var m := Modal.open(get_tree().root, "Out of coins")
	var left := GameState.topup_seconds_left()
	if left <= 0:
		m.add_text("Here's a free top-up to keep playing.")
		var b := UIKit.button("Collect %s coins" % UIKit.fmt(Economy.TOPUP_AMOUNT), 30, true, UIKit.PINK)
		b.pressed.connect(func() -> void:
			b.disabled = true
			var res := await GameState.claim_topup()
			if res.get("ok", false):
				Sfx.play("levelup")
			else:
				_toast(_error_text(res))
			m.close())
		m.content.add_child(b)
	else:
		m.add_text("Your next free top-up is ready in %s. Your daily reward and missions in the lobby also give coins." % UIKit.fmt_duration(left))
	if Monetization.ads_available() and GameState.ads_left() > 0:
		var ad := UIKit.button("Watch an ad for %s coins" % UIKit.fmt(Economy.AD_REWARD), 26, left > 0, MagmaArt.ORANGE)
		ad.pressed.connect(func() -> void:
			m.close()
			get_tree().get_first_node_in_group("ui_root").watch_ad())
		m.content.add_child(ad)


func _show_rules(tab: int = 0) -> void:
	MagmaGuide.open(get_tree().root, current_bet(), tab)
