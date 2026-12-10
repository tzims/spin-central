class_name VoltGridScreen
extends Control
## Volt Grid machine screen: board, bet controls and the spin flow. There is no Overload meter:
## 4 Volt Cores trigger the feature by surprise; a bar appears only while it runs.

signal exit_requested

const MACHINE_ID := VoltMath.MACHINE_ID
const AUTO_SPINS := 25
const BIG_WIN_X := 15.0

const MIN_SPIN_TIME := 0.35

var rng := RandomNumberGenerator.new()
var bet_index := 1
var state: Dictionary
var busy := false
var auto_left := 0
## Debug only: next spin lands on this grid (see main.gd --force_grid).
var debug_forced_grid: Array = []

var board: VoltBoard
var feature_bar: PanelContainer
var _hold_free := -1
var feature_left: Label
var feature_won: Label
## Weekly board strip (where the Overload bar shows during the feature).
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
var token_btn: TokenButton
var mission_text: Label
var mission_count: Label
var mission_bar: MeterBar
var mission_claim: Button
var _mission_id := ""
var _next_timer: Timer
var _exit_after_spin := false


func _ready() -> void:
	rng.randomize()
	bet_index = mini(clampi(GameState.bet_index_for(MACHINE_ID, 1), 0, VoltMath.BETS.size() - 1), _max_bet_index())
	_load_state_for_bet()
	_next_timer = Timer.new()
	_next_timer.one_shot = true
	_next_timer.timeout.connect(_on_next_timer)
	add_child(_next_timer)
	_build()
	GameState.profile_changed.connect(_update_mission_strip)
	_update_mission_strip()
	var saved := VoltMath.sanitize_grid(GameState.machine_data(MACHINE_ID).get("grid", []))
	board.set_grid(saved if not saved.is_empty() else VoltMath.random_grid(rng))
	board.set_charges(state["charges"], false)
	_set_free_mode(_in_free())
	_sync_feature_bar()
	_refresh()
	if _in_free():
		hint_label.text = "Overload in progress"
		_next_timer.start(0.9)


# ---------------------------------------------------------------- layout

func _build() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 16)
	add_child(v)

	var head := HBoxContainer.new()
	var back := IconButton.new("back", 64)
	back.pressed.connect(_on_back)
	head.add_child(back)
	head.add_child(UIKit.spacer())
	# Title and a "How to play" pill: tapping either opens the game guide.
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 2)
	title_box.mouse_filter = MOUSE_FILTER_STOP
	title_label = UIKit.glow(UIKit.label("VOLT GRID", 46, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER), UIKit.CYAN, 18)
	title_box.add_child(title_label)
	var pill := PanelContainer.new()
	pill.mouse_filter = MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.CYAN, 0.12), 999, Color(UIKit.CYAN, 0.55), 2, Color.TRANSPARENT, 0, 6.0))
	pill.add_child(UIKit.label("  HOW TO PLAY ›  ", 18, UIKit.CYAN, 800))
	title_box.add_child(pill)
	title_box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("click")
			_show_rules())
	head.add_child(title_box)
	head.add_child(UIKit.spacer())
	var style := IconButton.new("palette", 64, UIKit.CYAN)
	style.pressed.connect(func() -> void: StyleShop.open(get_tree().root, MACHINE_ID, func(id: String) -> void:
		board.theme_id = id
		spin_btn.theme_id = id))
	head.add_child(style)
	var info := IconButton.new("info", 64)
	info.pressed.connect(_show_rules)
	head.add_child(info)
	v.add_child(head)

	v.add_child(UIKit.spacer(true, 0, true))
	v.add_child(_build_mission_strip())
	v.add_child(UIKit.spacer(true, 0, true))

	# Only visible during Overload. Keeps its height so the board never jumps.
	var holder := Control.new()
	holder.custom_minimum_size.y = 62
	feature_bar = UIKit.panel(Color(0.1, 0.16, 0.32, 0.7), 999, UIKit.BLUE, 12.0, UIKit.PINK)
	feature_bar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var fb := HBoxContainer.new()
	fb.add_theme_constant_override("separation", 10)
	fb.add_child(Glyph.new("bolt", 30, UIKit.GOLD))
	fb.add_child(UIKit.label("OVERLOAD", 26, UIKit.TEXT, 900))
	feature_left = UIKit.label("", 24, UIKit.CYAN, 800)
	fb.add_child(feature_left)
	fb.add_child(UIKit.spacer())
	feature_won = UIKit.label("", 24, UIKit.GOLD, 900)
	fb.add_child(feature_won)
	feature_bar.add_child(fb)
	holder.add_child(feature_bar)
	holder.add_child(_build_board_bar())
	v.add_child(holder)

	var bc := CenterContainer.new()
	board = VoltBoard.new()
	board.theme_id = GameState.equipped(MACHINE_ID)
	bc.add_child(board)
	# a bought style also fills the screen behind the machine with its own scene
	var amb := MachineThemes.Ambience.new()
	amb.source = board
	add_child(amb)
	v.add_child(bc)

	var win_holder := Control.new() # fixed height so the layout never jumps when a win shows
	win_holder.custom_minimum_size.y = 96
	win_label = WinText.new(64, "gold")
	win_label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	win_holder.add_child(win_label)
	v.add_child(win_holder)
	hint_label = UIKit.label("Link 4+ touching symbols to win", 24, UIKit.TEXT_DIM, 600, HORIZONTAL_ALIGNMENT_CENTER)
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
	bet_minus = IconButton.new("minus", 62, UIKit.CYAN)
	bet_minus.pressed.connect(_change_bet.bind(-1))
	bet_plus = IconButton.new("plus", 62, UIKit.CYAN)
	bet_plus.pressed.connect(_change_bet.bind(1))
	bet_value = UIKit.label("", 36, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER)
	bet_value.custom_minimum_size.x = 96
	bet_row.add_child(bet_minus)
	bet_row.add_child(bet_value)
	bet_row.add_child(bet_plus)
	bet_box.add_child(bet_row)
	mastery_bar = MeterBar.new(10)
	mastery_bar.custom_minimum_size.x = 200
	mastery_bar.color_a = Color(UIKit.CYAN, 0.7)
	mastery_bar.color_b = UIKit.GOLD
	bet_box.add_child(mastery_bar)
	mastery_label = UIKit.label("", 16, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER)
	bet_box.add_child(mastery_label)
	controls.add_child(bet_box)

	spin_btn = SpinButton.new(214)
	spin_btn.theme_id = GameState.equipped(MACHINE_ID)
	spin_btn.pressed.connect(_on_spin_pressed)
	controls.add_child(spin_btn)

	var auto_box := VBoxContainer.new()
	auto_box.alignment = BoxContainer.ALIGNMENT_CENTER
	auto_box.add_child(UIKit.label("AUTO", 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
	auto_btn = UIKit.button("%d×" % AUTO_SPINS, 28, false, UIKit.CYAN)
	auto_btn.custom_minimum_size = Vector2(132, 64)
	auto_btn.pressed.connect(_on_auto_pressed)
	auto_box.add_child(auto_btn)
	token_btn = TokenButton.new(MACHINE_ID)
	token_btn.changed.connect(_on_tokens_changed)
	auto_box.add_child(token_btn)
	controls.add_child(auto_box)
	v.add_child(controls)
	v.add_child(UIKit.spacer(false, 18, true))


# ---------------------------------------------------------------- state helpers

func current_bet() -> int:
	return VoltMath.BETS[bet_index]


func _in_free() -> bool:
	return int(state["free_spins"]) > 0


## Free spins the player can see right now (see _hold_free).
func _shown_free() -> int:
	return int(state["free_spins"]) if _hold_free < 0 else _hold_free


func _max_bet_index() -> int:
	return GameState.max_bet_index(MACHINE_ID)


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


## Shows this machine's weekly place, or an invitation to enter the board.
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


var _spins_since_rank := 0


func _show_points_gain(points: int) -> void:
	if points <= 0:
		return
	board_gain.text = "+%d" % points
	board_gain.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(board_gain, "modulate:a", 0.0, 0.5)
	_spins_since_rank += 1
	_update_board_bar(_spins_since_rank % 10 == 0) # look up the rank now and then, not every spin


func _load_state_for_bet() -> void:
	var bets: Variant = GameState.machine_data(MACHINE_ID).get("bets", {})
	state = VoltMath.sanitize_state(bets.get(str(current_bet())) if typeof(bets) == TYPE_DICTIONARY else null)


# ---------------------------------------------------------------- mission strip

func _build_mission_strip() -> Control:
	var p := UIKit.panel(Color(UIKit.PANEL, 0.85), 22, Color(UIKit.CYAN, 0.35), 14.0)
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
	mission_bar.color_a = UIKit.CYAN
	mission_bar.color_b = UIKit.MINT
	col.add_child(mission_bar)
	row.add_child(col)
	mission_claim = UIKit.button("CLAIM", 22, true, UIKit.MINT)
	mission_claim.add_theme_color_override("font_color", UIKit.BG_DEEP)
	mission_claim.pressed.connect(_on_mission_claim)
	row.add_child(mission_claim)
	return p


## Shows a claimable mission first, otherwise the unfinished one closest to done.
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
	if _in_free():
		return
	Sfx.play("click", 0.8)
	spin()


func _on_auto_pressed() -> void:
	if _in_free():
		return
	if auto_left > 0:
		auto_left = 0
		_refresh()
		return
	auto_left = AUTO_SPINS
	_refresh()
	if not busy:
		spin()


## Token spins play at a bet no higher than Economy.TOKEN_MAX_BET_INDEX.
func _on_tokens_changed() -> void:
	if token_btn.active() and bet_index > Economy.TOKEN_MAX_BET_INDEX and not busy and not _in_free():
		bet_index = Economy.TOKEN_MAX_BET_INDEX
		_load_state_for_bet()
		board.set_charges(state["charges"], false)
		_sync_feature_bar()
		_toast("Free-spin tokens play at bets up to %s" % UIKit.fmt_short(VoltMath.BETS[bet_index]))
	_refresh()


func _change_bet(delta: int) -> void:
	if busy or _in_free():
		Sfx.play("deny")
		return
	var ni := bet_index + delta
	if ni < 0 or ni >= VoltMath.BETS.size():
		Sfx.play("deny")
		return
	if token_btn.active() and ni > Economy.TOKEN_MAX_BET_INDEX:
		Sfx.play("deny")
		_toast("Free-spin tokens play at bets up to %s" % UIKit.fmt_short(VoltMath.BETS[Economy.TOKEN_MAX_BET_INDEX]))
		return
	if ni > _max_bet_index():
		Sfx.play("deny")
		_toast(_bet_lock_text(ni))
		return
	bet_index = ni
	_load_state_for_bet()
	GameState.set_bet_index(MACHINE_ID, bet_index)
	board.set_charges(state["charges"], false)
	_sync_feature_bar()
	_refresh()


## Why a bet is locked: player level, machine mastery, or both.
func _bet_lock_text(i: int) -> String:
	var need_lv: int = VoltMath.BET_UNLOCK_LEVEL[i]
	var need_m: int = VoltMath.BET_MASTERY[i]
	var spins_needed: int = Economy.MASTERY_SPINS[need_m - 1] - GameState.machine_spins(MACHINE_ID)
	var parts := []
	if GameState.level < need_lv:
		parts.append("reach level %d" % need_lv)
	if GameState.mastery(MACHINE_ID) < need_m:
		parts.append("play %s more spins here" % UIKit.fmt(spins_needed))
	return "%s bet: %s" % [UIKit.fmt_short(VoltMath.BETS[i]), " and ".join(parts)]


func _on_back() -> void:
	auto_left = 0
	if busy:
		_exit_after_spin = true
		board.hurry()
		return
	exit_requested.emit()


func _on_next_timer() -> void:
	if busy:
		return
	if _in_free() or auto_left > 0:
		spin()


func _toast(text: String) -> void:
	get_tree().call_group("ui_root", "show_toast", text)


# ---------------------------------------------------------------- spin flow

func spin() -> void:
	if busy:
		return
	var free := _in_free()
	var tok := not free and token_btn.active()
	if tok and bet_index > Economy.TOKEN_MAX_BET_INDEX:
		_on_tokens_changed()
	var bet := current_bet()
	if not free and not tok and not GameState.can_afford(bet):
		auto_left = 0
		_refresh()
		_handle_cant_afford()
		return
	busy = true
	board.clear_wins()
	win_label.set_text("", false)
	hint_label.text = " "
	var quick := auto_left > 0 or free
	Sfx.play("spin", 1.0, -6.0)
	_refresh()
	board.start_spin()
	var started := Time.get_ticks_msec()
	var res := await GameState.spin(MACHINE_ID, bet_index, 0 if (free or tok) else bet, debug_forced_grid, 0, tok)
	debug_forced_grid = []
	if not res.get("ok", false):
		await board.stop_on(board.current_grid(), true)
		busy = false
		auto_left = 0
		_load_state_for_bet()
		_refresh()
		_toast(_error_text(res))
		return
	var result: Dictionary = res["spin"]
	# Keep showing the old free-spin count until the reels have stopped, so the button
	# never gives away an Overload trigger or extra spins early.
	_hold_free = int(state["free_spins"])
	state = result["state"]
	if free:
		hint_label.text = "Free spin %d of %d" % [int(state["free_total"]) - int(state["free_spins"]) - int(result["added_spins"]), int(state["free_total"]) - int(result["added_spins"])]
	_refresh()
	var waited := (Time.get_ticks_msec() - started) / 1000.0
	if waited < MIN_SPIN_TIME:
		await _wait(MIN_SPIN_TIME - waited)
	await board.stop_on(result["grid"], quick)
	await _present(result, bet)
	_hold_free = -1
	GameState.reveal_coins()
	_show_points_gain(int(res.get("points", 0)))
	busy = false
	token_btn.sync()
	_refresh()
	if _exit_after_spin:
		_exit_after_spin = false
		_on_back()
		return
	if _in_free():
		_next_timer.start(0.6)
	elif auto_left > 0:
		auto_left -= 1
		_refresh()
		if auto_left > 0:
			_next_timer.start(0.35)


func _present(result: Dictionary, bet: int) -> void:
	var clusters: Array = result["clusters"]
	var total: int = result["total_win"]
	if not clusters.is_empty():
		board.show_clusters(clusters)
		Sfx.play("zap")
		GameState.haptic(30, 0.7)
		await _wait(0.3)
		if not result["triggered"]:
			board.set_charges(result["charges_after"], true)
		Sfx.play("charge", 1.0, -5.0)
		var ratio := float(total) / float(bet)
		if ratio >= BIG_WIN_X:
			await _big_win(total, ratio, bet)
			win_label.set_text("WIN " + UIKit.fmt(total), true)
		else:
			await _count_win(total, ratio)
		if not result["was_free"]:
			hint_label.text = "Charged cells boost your next win"
	else:
		if not result["triggered"]:
			board.set_charges(result["charges_after"], true)
		if not result["was_free"]:
			hint_label.text = "Link 4+ touching symbols to win"
	if result["was_free"] and not result["retriggered"]:
		_sync_feature_bar()
	if result["retriggered"]:
		_hold_free = -1
		_refresh()
	if result["retriggered"]:
		await _retrigger(int(result["added_spins"]))
	if result["triggered"]:
		await _overload_intro(result["charges_after"])
	if result["overload_finished"]:
		await _overload_outro(int(result["free_win_total"]), bet)


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


## Small and medium wins: the amount counts up in gold lettering while coins drop.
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


## Win levels, as multiples of the bet. The overlay steps up through them as the count climbs.
const WIN_TIERS := [[15.0, "BIG WIN"], [40.0, "SUPER WIN"], [100.0, "MEGA WIN"], [250.0, "EPIC WIN"]]


func _tier_colour(k: int) -> Color:
	return [UIKit.GOLD, UIKit.CYAN, UIKit.PINK, Color.WHITE][clampi(k, 0, 3)]


func _celebrate(total: int, bet: int, sub: String, first_title: String = "") -> void:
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
	var title := first_title if first_title != "" else WIN_TIERS[0][1]
	await o.run(title, total, sub, UIKit.GOLD, clampf(1.6 + ratio / 35.0, 1.8, 6.0), tiers)


func _big_win(total: int, ratio: float, bet: int) -> void:
	await _celebrate(total, bet, "%dx your bet" % int(ratio))


## 4 Volt Cores: the grid charges up cell by cell, then the feature starts.
func _overload_intro(charges: Array) -> void:
	Sfx.play("overload")
	_shake(22.0)
	GameState.haptic(120, 1.0)
	_set_free_mode(true)
	_hold_free = -1
	_refresh()
	var order := range(VoltMath.CELLS)
	order.shuffle()
	for i in order:
		var arr: Array = board._charges.charges.duplicate()
		arr[i] = charges[i]
		board.set_charges(arr, true)
		Sfx.play("charge", 1.2 + randf() * 0.4, -8.0)
		await _wait(0.045)
	board.set_charges(charges, false)
	var o := WinOverlay.new()
	get_tree().root.add_child.call_deferred(o)
	await o.ready
	await o.run("OVERLOAD!", -1, "%d FREE SPINS\nThe whole grid is charged and charges never fade.\nLand %d Volt Cores for +%d spins." % [VoltMath.OVERLOAD_SPINS, VoltMath.RETRIGGER_WILDS, VoltMath.RETRIGGER_SPINS], UIKit.PINK)
	_sync_feature_bar()


func _retrigger(added: int) -> void:
	Sfx.play("retrigger")
	GameState.haptic(60, 1.0)
	_shake(10.0)
	get_tree().call_group("ui_root", "burst_at", board.get_global_rect().get_center())
	var l := UIKit.glow(UIKit.label("+%d SPINS" % added, 96, UIKit.GOLD, 900, HORIZONTAL_ALIGNMENT_CENTER), UIKit.GOLD, 26)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07))
	l.add_theme_constant_override("outline_size", 14)
	add_child(l)
	l.size = Vector2(size.x, 140)
	l.position = board.get_global_rect().get_center() - get_global_rect().position - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2(0.3, 0.3)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)
	_sync_feature_bar()
	await tw.finished


func _overload_outro(free_total: int, bet: int) -> void:
	if free_total >= bet * WIN_TIERS[0][0]:
		await _celebrate(free_total, bet, "Total won in Overload", "OVERLOAD WIN")
	else:
		var o := WinOverlay.new()
		get_tree().root.add_child.call_deferred(o)
		await o.ready
		await o.run("OVERLOAD COMPLETE", free_total, "Total won in Overload", UIKit.CYAN, 2.0)
	_set_free_mode(false)
	_sync_feature_bar()
	hint_label.text = "Link 4+ touching symbols to win"


func _shake(amount: float) -> void:
	var base := position
	var tw := create_tween()
	for k in 7:
		var f := amount * (1.0 - k / 7.0)
		tw.tween_property(self, "position", base + Vector2(randf_range(-f, f), randf_range(-f, f)), 0.035)
	tw.tween_property(self, "position", base, 0.05)


func _set_free_mode(on: bool) -> void:
	board.free_mode = on
	title_label.text = "OVERLOAD" if on else "VOLT GRID"
	UIKit.glow(title_label, UIKit.PINK if on else UIKit.CYAN, 18)


func _sync_feature_bar() -> void:
	var on := _in_free()
	if on and not feature_bar.visible:
		feature_bar.visible = true
		feature_bar.modulate.a = 0.0
		create_tween().tween_property(feature_bar, "modulate:a", 1.0, 0.25)
	elif not on:
		feature_bar.visible = false
	board_bar.visible = not feature_bar.visible
	var left := int(state["free_spins"])
	feature_left.text = "· %d SPIN%s LEFT" % [left, "" if left == 1 else "S"]
	feature_won.text = UIKit.fmt(int(state["free_win"]))


func _refresh() -> void:
	var free := _shown_free() > 0
	bet_value.text = UIKit.fmt_short(current_bet())
	bet_minus.disabled = busy or free or bet_index == 0
	bet_plus.disabled = busy or free or bet_index >= VoltMath.BETS.size() - 1 or (token_btn.active() and bet_index >= Economy.TOKEN_MAX_BET_INDEX)
	var ml := GameState.mastery(MACHINE_ID)
	if ml >= Economy.MASTERY_SPINS.size():
		mastery_label.text = "MASTERY %d  ·  MAX" % ml
		mastery_bar.max_value = 1.0
		mastery_bar.set_value(1.0, false)
	else:
		# the bar fills from this mastery level's start to the next one
		var spins := GameState.machine_spins(MACHINE_ID)
		var from: int = Economy.MASTERY_SPINS[ml - 1] if ml >= 1 else 0
		var to: int = Economy.MASTERY_SPINS[ml]
		mastery_label.text = "MASTERY %d  ·  %d/%d SPINS" % [ml, spins, to]
		mastery_bar.max_value = maxf(to - from, 1.0)
		mastery_bar.set_value(spins - from, true, 0.3)
	auto_btn.disabled = free
	if free:
		spin_btn.set_texts("FREE", "%d LEFT" % _shown_free(), UIKit.PINK)
	elif auto_left > 0:
		spin_btn.set_texts("STOP", "AUTO %d" % auto_left, UIKit.CYAN)
	elif token_btn.active():
		spin_btn.set_texts("FREE", "%d TOKENS" % GameState.tokens(MACHINE_ID), UIKit.MINT)
	else:
		spin_btn.set_texts("SPIN", UIKit.fmt(current_bet()), UIKit.PINK)
	token_btn.disabled = free
	auto_btn.text = "ON" if auto_left > 0 else "%d×" % AUTO_SPINS


# ---------------------------------------------------------------- out of coins

func _handle_cant_afford() -> void:
	for i in range(bet_index, -1, -1):
		if GameState.can_afford(VoltMath.BETS[i]):
			bet_index = i
			GameState.set_bet_index(MACHINE_ID, bet_index)
			_load_state_for_bet()
			board.set_charges(state["charges"], false)
			_sync_feature_bar()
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
		var ad := UIKit.button("Watch an ad for %s coins" % UIKit.fmt(Economy.AD_REWARD), 26, left > 0, UIKit.CYAN)
		ad.pressed.connect(func() -> void:
			m.close()
			get_tree().get_first_node_in_group("ui_root").watch_ad())
		m.content.add_child(ad)


# ---------------------------------------------------------------- rules

func _show_rules(tab: int = 0) -> void:
	VoltGuide.open(get_tree().root, current_bet(), tab)
