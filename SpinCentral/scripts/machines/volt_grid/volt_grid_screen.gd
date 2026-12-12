class_name VoltGridScreen
extends MachineScreen
## Volt Grid machine screen: board and the spin flow (the rest comes from MachineScreen). There is
## no Overload meter: 4 Volt Cores trigger the feature by surprise; a bar appears only while it runs.

const MACHINE_ID := VoltMath.MACHINE_ID
const MIN_SPIN_TIME := 0.35
const HINT := "Link 4+ touching symbols to win"

var rng := RandomNumberGenerator.new()
var state: Dictionary
## Debug only: next spin lands on this grid (see main.gd --force_grid).
var debug_forced_grid: Array = []

var board: VoltBoard
var _hold_free := -1
var feature_left: Label
var feature_won: Label
var _welcome := false


## Shared win sounds played by MachineScreen and the win overlay, swapped for Volt Grid's own.
const SOUND_SWAPS := {"win": "volt_win", "bigwin": "volt_bigwin", "megawin": "volt_megawin"}


func _exit_tree() -> void:
	if Sfx.swaps == SOUND_SWAPS:
		Sfx.swaps = {}


func _init() -> void:
	machine_id = MACHINE_ID
	accent = UIKit.CYAN


func _ready() -> void:
	rng.randomize()
	Sfx.swaps = SOUND_SWAPS
	super._ready()
	_load_state_for_bet()
	var saved := VoltMath.sanitize_grid(GameState.machine_data(MACHINE_ID).get("grid", []))
	board.set_grid(saved if not saved.is_empty() else VoltMath.random_grid(rng))
	board.set_charges(state["charges"], false)
	_set_free_mode(_in_free())
	_sync_feature_bar()
	_refresh()
	if _in_free():
		hint_label.text = "Overload in progress"
		_next_timer.start(0.9)


# ---------------------------------------------------------------- MachineScreen hooks

func _title_text() -> String:
	return "VOLT GRID"


func _hint_text() -> String:
	return HINT


func _make_board() -> Control:
	board = VoltBoard.new()
	board.theme_id = GameState.equipped(MACHINE_ID)
	return board


func _make_feature_bar() -> PanelContainer:
	var bar := UIKit.panel(Color(0.1, 0.16, 0.32, 0.85), 22, UIKit.BLUE, 14.0, UIKit.PINK)
	var fb := HBoxContainer.new()
	fb.add_theme_constant_override("separation", 10)
	fb.add_child(Glyph.new("bolt", 30, UIKit.GOLD))
	fb.add_child(UIKit.label("OVERLOAD", 26, UIKit.TEXT, 900))
	feature_left = UIKit.label("", 24, UIKit.CYAN, 800)
	fb.add_child(feature_left)
	fb.add_child(UIKit.spacer())
	feature_won = UIKit.label("", 24, UIKit.GOLD, 900)
	fb.add_child(feature_won)
	bar.add_child(fb)
	return bar


func _on_style(id: String) -> void:
	board.theme_id = id
	super._on_style(id)


func _show_rules(tab: int = 0) -> void:
	VoltGuide.open(get_tree().root, current_bet(), tab)


func _free_left() -> int:
	return _shown_free()


func _hurry() -> void:
	board.hurry()


func _on_bet_changed() -> void:
	_load_state_for_bet()
	board.set_charges(state["charges"], false)
	_sync_feature_bar()


func _board_center() -> Vector2:
	return board.get_global_rect().get_center()


# ---------------------------------------------------------------- state helpers

func _in_free() -> bool:
	return int(state["free_spins"]) > 0


## Free spins the player can see right now (see _hold_free).
func _shown_free() -> int:
	if state.is_empty():
		return 0
	return int(state["free_spins"]) if _hold_free < 0 else _hold_free


func _load_state_for_bet() -> void:
	var bets: Variant = GameState.machine_data(MACHINE_ID).get("bets", {})
	state = VoltMath.sanitize_state(bets.get(str(current_bet())) if typeof(bets) == TYPE_DICTIONARY else null)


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
	Sfx.play("volt_spin", 1.0, -4.0)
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
	_welcome = res.get("welcome", false)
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
	_after_spin(res)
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
		Sfx.play("volt_link")
		GameState.haptic(30, 0.7)
		await _wait(0.3)
		if not result["triggered"]:
			board.set_charges(result["charges_after"], true)
		Sfx.play("volt_charge")
		var ratio := float(total) / float(bet)
		# during Overload wins stay on the board; the total is celebrated at the end
		if ratio >= BIG_WIN_X and not result["was_free"]:
			await _big_win(total, bet)
			win_label.set_text("WIN " + UIKit.fmt(total), true)
		else:
			await _count_win(total, ratio)
		if not result["was_free"]:
			hint_label.text = "Charged cells boost your next win"
	else:
		if not result["triggered"]:
			board.set_charges(result["charges_after"], true)
		if not result["was_free"]:
			hint_label.text = HINT
	if result["was_free"] and not result["retriggered"]:
		_sync_feature_bar()
	if result["retriggered"]:
		_hold_free = -1
		_refresh()
		await _retrigger(int(result["added_spins"]))
	if result["triggered"]:
		await _overload_intro(result["charges_after"])
	if result["overload_finished"]:
		await _overload_outro(int(result["free_win_total"]), bet)


## 4 Volt Cores: the grid charges up cell by cell, then the feature starts.
func _overload_intro(charges: Array) -> void:
	Sfx.play("volt_overload")
	_shake(22.0)
	GameState.haptic(120, 1.0)
	_set_free_mode(true)
	_hold_free = -1
	_refresh()
	var order := range(VoltMath.CELLS)
	order.shuffle()
	var arr: Array = board.charges()
	for i in order:
		arr[i] = charges[i]
		board.set_charges(arr.duplicate(), true)
		Sfx.play("volt_cell", 0.9 + randf() * 0.5)
		await _wait(0.045)
	board.set_charges(charges, false)
	var rules := "%d FREE SPINS\nThe whole grid is charged and charges never fade.\nLand %d Volt Cores for +%d spins." % [VoltMath.OVERLOAD_SPINS, VoltMath.RETRIGGER_WILDS, VoltMath.RETRIGGER_SPINS]
	if _welcome:
		_welcome = false
		await _feature_overlay("overload", "WELCOME BONUS!", "Your first Overload is on us.\n" + rules, UIKit.GOLD, "%d FREE SPINS" % VoltMath.OVERLOAD_SPINS)
	else:
		await _feature_overlay("overload", "OVERLOAD!", rules, UIKit.PINK, "%d FREE SPINS" % VoltMath.OVERLOAD_SPINS)
	_sync_feature_bar()


func _retrigger(added: int) -> void:
	Sfx.play("volt_retrigger")
	GameState.haptic(60, 1.0)
	_shake(10.0)
	get_tree().call_group("ui_root", "burst_at", _board_center())
	var l := UIKit.glow(UIKit.label("+%d SPINS" % added, 96, UIKit.GOLD, 900, HORIZONTAL_ALIGNMENT_CENTER), UIKit.GOLD, 26)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07))
	l.add_theme_constant_override("outline_size", 14)
	add_child(l)
	l.size = Vector2(size.x, 140)
	l.position = _board_center() - get_global_rect().position - l.size / 2.0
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
	if free_total >= bet * BIG_WIN_X:
		await _celebrate(free_total, bet, "Total won in Overload", "OVERLOAD WIN")
	else:
		var o := WinOverlay.new()
		get_tree().root.add_child.call_deferred(o)
		await o.ready
		await o.run("OVERLOAD COMPLETE", free_total, "Total won in Overload", UIKit.CYAN, 2.0)
	_set_free_mode(false)
	_sync_feature_bar()
	hint_label.text = HINT


func _set_free_mode(on: bool) -> void:
	board.free_mode = on
	title_label.text = "OVERLOAD" if on else "VOLT GRID"
	UIKit.glow(title_label, UIKit.PINK if on else UIKit.CYAN, 18)


func _sync_feature_bar() -> void:
	_set_feature_bar(_in_free())
	var left := int(state["free_spins"])
	feature_left.text = "· %d SPIN%s LEFT" % [left, "" if left == 1 else "S"]
	feature_won.text = UIKit.fmt(int(state["free_win"]))
