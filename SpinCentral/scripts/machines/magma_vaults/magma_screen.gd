class_name MagmaScreen
extends MachineScreen
## Magma Vaults machine screen. Each spin is settled in one go on the server (features
## included); this screen plays it back: reels, payline wins, the Magma Wheel, then Vault Lock.
## The header, strip, controls and win celebrations come from MachineScreen.

const MACHINE_ID := MagmaMath.MACHINE_ID
const MIN_SPIN_TIME := 0.7
const HINT := "6 Vaults lock them in · 3 Wilds spin the wheel"

## Debug only: the next spin uses this seed (see main.gd).
var debug_seed := 0
## Debug only: the Magma Wheel spins by itself straight away.
var debug_auto_wheel := false

var board: MagmaBoard
var feature_left: Label
var feature_title: Label
var feature_won: Label
var _lock_total := 0


func _init() -> void:
	machine_id = MACHINE_ID
	accent = MagmaArt.ORANGE


func _ready() -> void:
	super._ready()
	board.bet = current_bet()
	spin_btn.core = MagmaArt.LAVA_HOT
	var seed := int(GameState.machine_data(MACHINE_ID).get("seed", 0))
	if seed > 0:
		# the screen the player last saw (before any feature), rebuilt from that spin's seed
		var sc := MagmaMath.roll_screen(MagmaMath._seed(seed))
		board.set_screen(sc["grid"], sc["tiers"], sc["values"])
	_refresh()


# ---------------------------------------------------------------- MachineScreen hooks

func _title_text() -> String:
	return "MAGMA VAULTS"


func _hint_text() -> String:
	return HINT


func _make_board() -> Control:
	board = MagmaBoard.new()
	board.theme_id = GameState.equipped(MACHINE_ID)
	return board


func _make_feature_bar() -> PanelContainer:
	var bar := UIKit.panel(Color(0.22, 0.08, 0.03, 0.85), 22, MagmaArt.LAVA, 14.0, MagmaArt.LAVA_HOT)
	var fb := HBoxContainer.new()
	fb.add_theme_constant_override("separation", 10)
	feature_title = UIKit.label("VAULT LOCK", 26, UIKit.TEXT, 900)
	fb.add_child(feature_title)
	feature_left = UIKit.label("", 24, MagmaArt.LAVA_HOT, 800)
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
	MagmaGuide.open(get_tree().root, current_bet(), tab)


func _hurry() -> void:
	board.hurry()


func _on_bet_changed() -> void:
	board.bet = current_bet()


func _board_center() -> Vector2:
	return board.get_global_rect().get_center()


func _spin_colour() -> Color:
	return MagmaArt.LAVA


func _tier_colour(k: int) -> Color:
	return [UIKit.GOLD, MagmaArt.LAVA_HOT, UIKit.PINK, Color.WHITE, UIKit.GOLD][clampi(k, 0, 4)]


# ---------------------------------------------------------------- spin flow

func spin() -> void:
	if busy:
		return
	var tok := token_btn.active()
	if tok and bet_index > Economy.TOKEN_MAX_BET_INDEX:
		_on_tokens_changed()
	var bet := current_bet()
	if not tok and not GameState.can_afford(bet):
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
	var res := await GameState.spin(MACHINE_ID, bet_index, 0 if tok else bet, [], debug_seed, tok)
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
	_after_spin(res)
	busy = false
	token_btn.sync()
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
			_next_timer.start(1.2 if (r["triggered"] or not r["wheel"].is_empty()) else (1.1 if not (r["lines"] as Array).is_empty() else 0.4))


func _present(r: Dictionary, bet: int) -> void:
	var lines: Array = r["lines"]
	var total: int = int(r["total_win"])
	var has_wheel: bool = not r["wheel"].is_empty()
	var feature: bool = r["triggered"] or has_wheel
	if not lines.is_empty():
		board.show_lines(lines)
		Sfx.play("zap", 0.8)
		GameState.haptic(30, 0.7)
		if feature:
			win_label.set_text("WIN " + UIKit.fmt(int(r["line_win"])), true)
			await _wait(0.6)
	if has_wheel:
		await _magma_wheel(r, bet)
	if r["triggered"]:
		await _vault_lock(r, bet)
	if total <= 0:
		hint_label.text = HINT
		return
	var ratio := float(total) / float(bet)
	if ratio >= BIG_WIN_X:
		await _big_win(total, bet)
		win_label.set_text("WIN " + UIKit.fmt(total), true)
	elif feature and ratio >= 1.0:
		# the wheel or the Vaults already counted their coins: show the total, don't count it again
		Sfx.play("win")
		win_label.set_text("WIN " + UIKit.fmt(total), true)
		win_label.punch(1.18)
	else:
		await _count_win(total, ratio)
	hint_label.text = HINT

# ---------------------------------------------------------------- Magma Wheel

## 3+ Lava Wilds: the wilds flare, lava pours down from the top of the screen over their reels,
## then the wheel spins to the prize the server picked.
func _magma_wheel(r: Dictionary, bet: int) -> void:
	board.clear_wins()
	var cols := []
	for i in MagmaMath.CELLS:
		if int(r["grid"][i]) == MagmaMath.WILD:
			board.view(i).celebrate()
			if not cols.has(MagmaMath.col_of(i)):
				cols.append(MagmaMath.col_of(i))
	hint_label.text = "%d LAVA WILDS!" % int(r["wild_count"])
	Sfx.play("charge", 0.7)
	await _wait(0.25)
	board.pour_lava(cols)
	Sfx.play("lava")
	_shake(14.0)
	GameState.haptic(160, 1.0)
	await _wait(MagmaBoard.LAVA_FILL)
	_shake(20.0)
	# the banner is still fading as the wheel arrives: lava and banner take under a second
	_banner("MAGMA WHEEL!", MagmaArt.LAVA_HOT, 0.1)
	await _wait(0.4)
	var wheel := MagmaWheel.new()
	get_tree().root.add_child(wheel)
	board.cool_lava()
	await wheel.run(int(r["wheel"]["segment"]), bet, auto_left > 0 or debug_auto_wheel)
	var kind := String(r["wheel"]["kind"])
	if kind == "coins" or kind == "jackpot":
		Sfx.play("coins")
		win_label.set_text("WHEEL " + UIKit.fmt(int(r["wheel_win"])), true)
		win_label.punch(1.15)
		await _wait(0.8)
	hint_label.text = HINT


# ---------------------------------------------------------------- Vault Lock

## Every Vault pays, one after another, counting up.
func _crack_vaults(tiers: Array, values: Array, bet: int, what: String) -> void:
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


func _vault_lock(r: Dictionary, bet: int) -> void:
	var L: Dictionary = r["lock"]
	var gold: bool = L["gold"]
	var name := "GOLD VAULTS" if gold else "VAULT LOCK"
	board.clear_wins()
	Sfx.play("overload")
	_shake(22.0)
	GameState.haptic(140, 1.0)
	# the Vaults on screen glow, then lock
	for i in MagmaMath.CELLS:
		if int(r["tiers"][i]) > 0:
			board.view(i).celebrate()
	await _wait(0.4)
	var how := "Your Vaults lock in place for %d respins.\nEvery new Vault resets them.\nThree of a tier in a line fuse into a bigger one." % MagmaMath.RESPINS
	if gold:
		how = "Every Vault is Gold!\n%d respins, and each new Vault resets them.\nThree Golds in a line fuse into a Crown and a jackpot." % MagmaMath.RESPINS
	await _feature_overlay("gold" if gold else "vault_lock", name + "!", how, UIKit.GOLD if gold else MagmaArt.LAVA_HOT, "%d RESPINS" % MagmaMath.RESPINS)
	_set_lock_mode(true, name)
	board.set_screen(_vault_grid(r["grid"], r["tiers"]), r["tiers"], r["values"])
	_set_respins(MagmaMath.RESPINS)
	await _wait(0.4)
	# Gold Vaults: the Vaults already showing turn Gold
	if gold and not (L["goldened"] as Array).is_empty():
		hint_label.text = "Every Vault turns Gold"
		for g in L["goldened"]:
			board.set_cell(int(g[0]), MagmaMath.VAULT, MagmaMath.T_GOLD, int(g[1]), true)
			Sfx.play("retrigger", 1.2, -4.0)
			await _wait(0.16)
	# a wheel Vault Lock drops Vaults in until there are six
	if not (L["added"] as Array).is_empty():
		hint_label.text = "Vaults drop in"
		for l in L["added"]:
			await board.drop_vault(int(l[0]), int(l[1]), int(l[2]))
			await _wait(0.12)
	hint_label.text = "New Vaults reset the respins"
	for f in L["start_fusions"]:
		await _fusion(f, bet)
	board.set_screen(_vault_grid(r["grid"], L["start_tiers"]), L["start_tiers"], L["start_values"])
	_update_lock_total(L["start_values"], bet)
	var last_tiers: Array = L["start_tiers"]
	var shown := MagmaMath.RESPINS
	for fr in L["frames"]:
		# a respin is used up; every empty space spins with Vaults rolling past, then they land
		shown -= 1
		_set_respins(shown)
		var landed: Array = fr["landed"]
		await board.respin(landed)
		if not landed.is_empty():
			Sfx.play("retrigger", 1.0, -6.0)
		shown = int(fr["respins"])
		_set_respins(shown)
		for f in fr["fusions"]:
			await _fusion(f, bet)
		# settle on exactly the frame's state
		board.set_screen(_vault_grid(r["grid"], fr["tiers"]), fr["tiers"], fr["values"])
		last_tiers = fr["tiers"]
		_update_lock_total(fr["values"], bet)
		await _wait(0.2)
	if L["grand"]:
		Sfx.play("megawin")
		_shake(30.0)
		await _banner("GRAND!  %s" % UIKit.fmt(MagmaMath.GRAND_X * bet), UIKit.GOLD, 1.6)
	hint_label.text = "Every Vault pays"
	await _crack_vaults(L["tiers"], L["values"], bet, name)
	if L["grand"]:
		win_label.set_text(name + " " + UIKit.fmt(int(L["win_x"]) * bet), true)
	_set_lock_mode(false)
	board.set_screen(_vault_grid(r["grid"], last_tiers), L["tiers"], L["values"])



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


## Vaults where they are, the spin's symbols everywhere else.
func _vault_grid(grid: Array, tiers: Array) -> Array:
	var g := []
	for i in MagmaMath.CELLS:
		g.append(MagmaMath.VAULT if int(tiers[i]) > 0 else int(grid[i]))
	return g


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


## A big word across the board for a moment.
func _banner(text: String, col: Color, hold: float) -> void:
	var l := UIKit.glow(UIKit.label(text, clampi(int(1150.0 / maxf(text.length(), 1.0)), 40, 72), col, 900, HORIZONTAL_ALIGNMENT_CENTER), col, 26)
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


# ---------------------------------------------------------------- feature bar

func _set_lock_mode(on: bool, name: String = "VAULT LOCK") -> void:
	board.lock_mode = on
	title_label.text = name if on else "MAGMA VAULTS"
	if on:
		feature_title.text = name
		feature_won.text = "0"
	_set_feature_bar(on)