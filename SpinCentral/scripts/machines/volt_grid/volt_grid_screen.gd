class_name VoltGridScreen
extends Control
## Volt Grid machine screen: board, Overload meter, bet controls and the spin flow.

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
var meter: MeterBar
var meter_title: Label
var meter_label: Label
var title_label: Label
var win_label: Label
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
	_sync_meter(false)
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
	title_label = UIKit.glow(UIKit.label("VOLT GRID", 46, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER), UIKit.CYAN, 18)
	head.add_child(title_label)
	head.add_child(UIKit.spacer())
	var info := IconButton.new("info", 64)
	info.pressed.connect(_show_rules)
	head.add_child(info)
	v.add_child(head)

	v.add_child(UIKit.spacer(true, 0, true))
	v.add_child(_build_mission_strip())
	v.add_child(UIKit.spacer(true, 0, true))

	var mtop := HBoxContainer.new()
	mtop.add_child(Glyph.new("bolt", 30, UIKit.PINK))
	meter_title = UIKit.label("  OVERLOAD", 26, UIKit.TEXT, 900)
	mtop.add_child(meter_title)
	mtop.add_child(UIKit.spacer())
	meter_label = UIKit.label("", 24, UIKit.TEXT_DIM, 700)
	mtop.add_child(meter_label)
	v.add_child(mtop)
	meter = MeterBar.new(26)
	meter.max_value = VoltMath.OVERLOAD_TARGET
	v.add_child(meter)
	v.add_child(UIKit.spacer(false, 6, true))

	var bc := CenterContainer.new()
	board = VoltBoard.new()
	bc.add_child(board)
	v.add_child(bc)

	win_label = UIKit.label("", 60, UIKit.GOLD, 900, HORIZONTAL_ALIGNMENT_CENTER)
	UIKit.glow(win_label, UIKit.GOLD, 16)
	win_label.custom_minimum_size.y = 78
	v.add_child(win_label)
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
	controls.add_child(bet_box)

	spin_btn = SpinButton.new(214)
	spin_btn.pressed.connect(_on_spin_pressed)
	controls.add_child(spin_btn)

	var auto_box := VBoxContainer.new()
	auto_box.alignment = BoxContainer.ALIGNMENT_CENTER
	auto_box.add_child(UIKit.label("AUTO", 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
	auto_btn = UIKit.button("%d×" % AUTO_SPINS, 28, false, UIKit.CYAN)
	auto_btn.custom_minimum_size = Vector2(132, 64)
	auto_btn.pressed.connect(_on_auto_pressed)
	auto_box.add_child(auto_btn)
	controls.add_child(auto_box)
	v.add_child(controls)
	v.add_child(UIKit.spacer(false, 18, true))


# ---------------------------------------------------------------- state helpers

func current_bet() -> int:
	return VoltMath.BETS[bet_index]


func _in_free() -> bool:
	return int(state["free_spins"]) > 0


func _max_bet_index() -> int:
	return Economy.unlocked_bet_index(GameState.level)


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


func _change_bet(delta: int) -> void:
	if busy or _in_free():
		Sfx.play("deny")
		return
	var ni := bet_index + delta
	if ni < 0 or ni >= VoltMath.BETS.size():
		Sfx.play("deny")
		return
	if ni > _max_bet_index():
		Sfx.play("deny")
		_toast("Reach level %d to unlock the %s bet" % [VoltMath.BET_UNLOCK_LEVEL[ni], UIKit.fmt_short(VoltMath.BETS[ni])])
		return
	bet_index = ni
	_load_state_for_bet()
	GameState.set_bet_index(MACHINE_ID, bet_index)
	board.set_charges(state["charges"], false)
	_sync_meter(false)
	_refresh()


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
	var bet := current_bet()
	if not free and not GameState.can_afford(bet):
		auto_left = 0
		_refresh()
		_handle_cant_afford()
		return
	busy = true
	board.clear_wins()
	win_label.text = ""
	hint_label.text = " "
	var quick := auto_left > 0 or free
	Sfx.play("spin", 1.0, -6.0)
	_refresh()
	board.start_spin()
	var started := Time.get_ticks_msec()
	var res := await GameState.spin(MACHINE_ID, bet_index, 0 if free else bet, debug_forced_grid)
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
	state = result["state"]
	if free:
		hint_label.text = "Free spin %d of %d" % [int(state["free_total"]) - int(state["free_spins"]), int(state["free_total"])]
		meter_label.text = "%d FREE SPINS LEFT" % int(state["free_spins"])
	_refresh()
	var waited := (Time.get_ticks_msec() - started) / 1000.0
	if waited < MIN_SPIN_TIME:
		await _wait(MIN_SPIN_TIME - waited)
	await board.stop_on(result["grid"], quick)
	await _present(result, bet)
	GameState.reveal_coins()
	busy = false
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
		board.set_charges(result["charges_after"], true)
		Sfx.play("charge", 1.0, -5.0)
		if result["triggered"]:
			meter.set_value(VoltMath.OVERLOAD_TARGET, true)
		else:
			_sync_meter(true)
		var ratio := float(total) / float(bet)
		if ratio >= BIG_WIN_X:
			await _big_win(total, ratio)
			win_label.text = "WIN " + UIKit.fmt(total)
		else:
			await _count_win(total, ratio)
		if not result["was_free"]:
			hint_label.text = "Charged cells boost your next win"
	else:
		board.set_charges(result["charges_after"], true)
		_sync_meter(true)
		if not result["was_free"]:
			hint_label.text = "Link 4+ touching symbols to win"
	if result["triggered"]:
		await _overload_intro()
	if result["overload_finished"]:
		await _overload_outro(int(result["free_win_total"]))


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _count_win(total: int, ratio: float) -> void:
	Sfx.play("win")
	var dur := clampf(0.35 + ratio * 0.08, 0.35, 1.2)
	win_label.pivot_offset = win_label.size / 2.0
	win_label.scale = Vector2(0.7, 0.7)
	var tw := create_tween().set_parallel()
	tw.tween_method(func(x: float) -> void: win_label.text = "WIN " + UIKit.fmt(int(x)), 0.0, float(total), dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(win_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var ticks := int(dur / 0.08)
	for k in ticks:
		Sfx.play("coin", 1.0 + k * 0.015, -9.0)
		await _wait(0.08)
	if tw.is_running():
		await tw.finished


func _big_win(total: int, ratio: float) -> void:
	var title := "BIG WIN"
	var col := UIKit.GOLD
	if ratio >= 100.0:
		title = "MEGA VOLT"
		col = UIKit.CYAN
	elif ratio >= 40.0:
		title = "SURGE WIN"
		col = UIKit.PINK
	Sfx.play("bigwin")
	_shake(14.0)
	var o := WinOverlay.new()
	get_tree().root.add_child.call_deferred(o)
	await o.ready
	await o.run(title, total, "%dx your bet" % int(ratio), col, clampf(1.4 + ratio / 40.0, 1.6, 3.5))


func _overload_intro() -> void:
	Sfx.play("overload")
	_shake(22.0)
	GameState.haptic(120, 1.0)
	var o := WinOverlay.new()
	get_tree().root.add_child.call_deferred(o)
	await o.ready
	await o.run("OVERLOAD!", -1, "%d free spins · charges never fade" % VoltMath.OVERLOAD_SPINS, UIKit.PINK)
	_set_free_mode(true)
	_sync_meter(false)


func _overload_outro(free_total: int) -> void:
	var o := WinOverlay.new()
	get_tree().root.add_child.call_deferred(o)
	await o.ready
	await o.run("OVERLOAD COMPLETE", free_total, "Total won in Overload", UIKit.CYAN, 2.0)
	_set_free_mode(false)
	_sync_meter(false)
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
	meter.pulse_full = on
	title_label.text = "OVERLOAD" if on else "VOLT GRID"
	UIKit.glow(title_label, UIKit.PINK if on else UIKit.CYAN, 18)


func _sync_meter(animate: bool) -> void:
	if _in_free():
		meter.pulse_full = true
		meter_label.text = "%d FREE SPINS LEFT" % int(state["free_spins"])
	else:
		meter.pulse_full = false
		meter.set_value(int(state["meter"]), animate)
		meter_label.text = "%d / %d" % [int(state["meter"]), VoltMath.OVERLOAD_TARGET]


func _refresh() -> void:
	var free := _in_free()
	bet_value.text = UIKit.fmt_short(current_bet())
	bet_minus.disabled = busy or free or bet_index == 0
	bet_plus.disabled = busy or free or bet_index >= VoltMath.BETS.size() - 1
	auto_btn.disabled = free
	if free:
		spin_btn.set_texts("FREE", "%d LEFT" % int(state["free_spins"]), UIKit.PINK)
	elif auto_left > 0:
		spin_btn.set_texts("STOP", "AUTO %d" % auto_left, UIKit.CYAN)
	else:
		spin_btn.set_texts("SPIN", UIKit.fmt(current_bet()), UIKit.PINK)
	auto_btn.text = "ON" if auto_left > 0 else "%d×" % AUTO_SPINS


# ---------------------------------------------------------------- out of coins

func _handle_cant_afford() -> void:
	for i in range(bet_index, -1, -1):
		if GameState.can_afford(VoltMath.BETS[i]):
			bet_index = i
			GameState.set_bet_index(MACHINE_ID, bet_index)
			_load_state_for_bet()
			board.set_charges(state["charges"], false)
			_sync_meter(false)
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

func _show_rules() -> void:
	var m := Modal.open(get_tree().root, "How Volt Grid works", 660)
	m.add_text("Link 4 or more matching symbols that touch side-by-side (not diagonally). Bigger clusters pay more. Volt Core is wild and joins any cluster.")
	m.add_text("CHARGE: every cell in a win becomes charged (x2, then x3, then x5). If a new win lands on charged cells, their values add up into a multiplier. Charges fade from cells that don't win.", 26, UIKit.CYAN)
	m.add_text("OVERLOAD: winning cells fill the meter. Fill it to get %d free spins where charges never fade." % VoltMath.OVERLOAD_SPINS, 26, UIKit.PINK)
	m.add_text("Charges and the meter are saved separately for each bet size.", 22)
	var bet := current_bet()
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	for h in ["", "4", "6", "8", "11+"]:
		grid.add_child(UIKit.label(h, 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_RIGHT))
	for s in range(VoltMath.PAYING.size() - 1, -1, -1):
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(56, 56)
		icon.draw.connect(func() -> void: SymbolArt.draw_symbol(icon, s, Vector2(28, 28), 18.0))
		grid.add_child(icon)
		for n in [4, 6, 8, 11]:
			var amount := int(round(bet * VoltMath.pay_for(s, n)))
			var l := UIKit.label(UIKit.fmt_short(amount), 24, UIKit.TEXT, 800, HORIZONTAL_ALIGNMENT_RIGHT)
			l.custom_minimum_size.x = 96
			grid.add_child(l)
	m.content.add_child(grid)
	m.add_text("Pays shown for your current bet of %s. Outcomes are random. Coins are virtual, have no cash value and can't be withdrawn." % UIKit.fmt(bet), 20)
