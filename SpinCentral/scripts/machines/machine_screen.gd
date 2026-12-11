class_name MachineScreen
extends Control
## What every machine screen shares: the header, the mission / weekly board strip, bet and spin
## controls, win counting and celebrations, screen shake and the out-of-coins offers.
## A machine extends this, builds its own board and feature bar, and runs its own spin flow.

signal exit_requested

const AUTO_SPINS := 25
## Wins from BIG_WIN_X bets get the full-screen celebration; from NICE_WIN_X a short one on the board.
const BIG_WIN_X := 15.0
const NICE_WIN_X := 5.0
## Big win levels, as multiples of the bet. The overlay steps up through them as the count climbs.
const WIN_TIERS := [[15.0, "BIG WIN"], [40.0, "SUPER WIN"], [100.0, "MEGA WIN"], [250.0, "EPIC WIN"], [500.0, "LEGENDARY WIN"]]
## A feature's rules show on its first few triggers; after that just its name.
const RULES_SHOWN := 2
## The strip under the header swaps between today's mission and the weekly board this often.
const STRIP_SEC := 5.0

var machine_id := ""
var accent := UIKit.CYAN
var bet_index := 1
var busy := false
var auto_left := 0

var feature_bar: PanelContainer
var board_bar: PanelContainer
var board_rank: Label
var board_points: Label
var board_gain: Label
var mission_strip: PanelContainer
var mission_text: Label
var mission_count: Label
var mission_bar: MeterBar
var mission_claim: Button
var title_label: Label
var win_label: WinText
var hint_label: Label
var bet_value: Label
var bet_minus: IconButton
var bet_plus: IconButton
var spin_btn: SpinButton
var auto_btn: Button
var token_btn: TokenButton
## Set before opening a machine to start it with its free-spin tokens switched on.
static var tokens_on_for := ""

var _mission_id := ""
var _next_timer: Timer
var _exit_after_spin := false
var _spins_since_rank := 0
var _strip_t := 0.0
var _show_mission := true
var _shake_tw: Tween
var _shake_base := Vector2.ZERO
static var _low_bet_hinted := false


# ---------------------------------------------------------------- hooks for each machine

## The machine's board, built and kept by the machine.
func _make_board() -> Control:
	return Control.new()


## The bar that shows while the machine's feature runs (it takes the strip's place).
func _make_feature_bar() -> PanelContainer:
	return PanelContainer.new()


func _title_text() -> String:
	return ""


func _hint_text() -> String:
	return ""


func _show_rules(_tab: int = 0) -> void:
	pass


## Spins left in a feature the player can see (spin controls lock while above 0).
func _free_left() -> int:
	return 0


## Speeds up the reels when the player taps during a spin.
func _hurry() -> void:
	pass


## The bet changed: reload anything kept per bet.
func _on_bet_changed() -> void:
	pass


func spin() -> void:
	pass


func current_bet() -> int:
	return VoltMath.BETS[bet_index]


func _board_center() -> Vector2:
	return get_global_rect().get_center()


# ---------------------------------------------------------------- set-up

func _ready() -> void:
	bet_index = mini(clampi(GameState.bet_index_for(machine_id, GameState.max_bet_index(machine_id)), 0, VoltMath.BETS.size() - 1), GameState.max_bet_index(machine_id))
	_next_timer = Timer.new()
	_next_timer.one_shot = true
	_next_timer.timeout.connect(_on_next_timer)
	add_child(_next_timer)
	_build()
	GameState.profile_changed.connect(_update_mission_strip)
	GameState.style_changed.connect(func(mid: String, id: String) -> void:
		if mid == machine_id:
			_on_style(id))
	GameState.profile_changed.connect(func() -> void: _update_board_bar(false))
	_update_mission_strip()
	_update_board_bar.call_deferred(true)
	get_viewport().size_changed.connect(_fit_board)
	_fit_board.call_deferred()


func _build() -> void:
	UIKit.glass = false
	_build_layout()
	UIKit.glass = true


func _build_layout() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 14)
	add_child(v)

	# Header: back, the machine's name (tap for how to play) and its style shop.
	var head := HBoxContainer.new()
	var back := IconButton.new("back", 64)
	back.pressed.connect(_on_back)
	head.add_child(back)
	head.add_child(UIKit.spacer())
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 2)
	title_box.mouse_filter = MOUSE_FILTER_STOP
	Tutorial.tag(title_box, "rules")
	title_label = UIKit.glow(UIKit.label(_title_text(), 44, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER), accent, 18)
	title_box.add_child(title_label)
	var pill := PanelContainer.new()
	pill.mouse_filter = MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", UIKit.box(Color(accent, 0.12), 999, Color(accent, 0.6), 2, Color.TRANSPARENT, 0, 6.0))
	pill.add_child(UIKit.label("  HOW TO PLAY ›  ", 18, accent, 800))
	title_box.add_child(pill)
	title_box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("click")
			_show_rules())
	head.add_child(title_box)
	head.add_child(UIKit.spacer())
	var style := IconButton.new("palette", 64, accent)
	Tutorial.tag(style, "style")
	style.pressed.connect(func() -> void: StyleShop.open(get_tree().root, machine_id, _on_style))
	head.add_child(style)
	v.add_child(head)

	# One strip: today's mission and the weekly board take turns; the feature bar covers both.
	var holder := Control.new()
	holder.custom_minimum_size.y = 76
	Tutorial.tag(holder, "missions")
	holder.add_child(_build_mission_strip())
	holder.add_child(_build_board_bar())
	feature_bar = _make_feature_bar()
	feature_bar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	feature_bar.visible = false
	holder.add_child(feature_bar)
	v.add_child(holder)

	var bc := CenterContainer.new()
	bc.size_flags_vertical = SIZE_EXPAND_FILL
	bc.name = "BoardBox"
	var b := _make_board()
	Tutorial.tag(b, "board")
	bc.add_child(b)
	# a bought style also fills the screen behind the machine with its own scene
	var amb := MachineThemes.Ambience.new()
	amb.source = b
	add_child(amb)
	v.add_child(bc)

	var win_holder := Control.new() # fixed height so the layout never jumps when a win shows
	win_holder.custom_minimum_size.y = 88
	win_label = WinText.new(62, "gold")
	win_label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	win_holder.add_child(win_label)
	v.add_child(win_holder)
	hint_label = UIKit.label(_hint_text(), 24, UIKit.TEXT_DIM, 600, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(hint_label)

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 22)
	var bet_box := VBoxContainer.new()
	Tutorial.tag(bet_box, "bet")
	bet_box.alignment = BoxContainer.ALIGNMENT_CENTER
	bet_box.add_child(UIKit.label("BET", 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
	var bet_row := HBoxContainer.new()
	bet_row.add_theme_constant_override("separation", 8)
	bet_minus = IconButton.new("minus", 62, accent)
	bet_minus.pressed.connect(_change_bet.bind(-1))
	bet_plus = IconButton.new("plus", 62, accent)
	bet_plus.pressed.connect(_change_bet.bind(1))
	bet_value = UIKit.label("", 36, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER)
	bet_value.custom_minimum_size.x = 96
	bet_row.add_child(bet_minus)
	bet_row.add_child(bet_value)
	bet_row.add_child(bet_plus)
	bet_box.add_child(bet_row)
	controls.add_child(bet_box)

	spin_btn = SpinButton.new(214)
	Tutorial.tag(spin_btn, "spin")
	spin_btn.theme_id = GameState.equipped(machine_id)
	spin_btn.pressed.connect(_on_spin_pressed)
	controls.add_child(spin_btn)

	var auto_box := VBoxContainer.new()
	Tutorial.tag(auto_box, "auto")
	auto_box.alignment = BoxContainer.ALIGNMENT_CENTER
	auto_box.add_child(UIKit.label("AUTO", 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER))
	auto_btn = UIKit.button("%d×" % AUTO_SPINS, 28, false, accent)
	auto_btn.custom_minimum_size = Vector2(132, 64)
	auto_btn.pressed.connect(_on_auto_pressed)
	auto_box.add_child(auto_btn)
	token_btn = TokenButton.new(machine_id)
	token_btn.changed.connect(_on_tokens_changed)
	auto_box.add_child(token_btn)
	controls.add_child(auto_box)
	v.add_child(controls)
	v.add_child(UIKit.spacer(false, 14, true))


func _on_style(id: String) -> void:
	spin_btn.theme_id = id


## Shrinks the board on short screens so the controls always fit (never grows past full size).
func _fit_board() -> void:
	var bc := find_child("BoardBox", true, false) as Control
	if bc == null or bc.get_child_count() == 0:
		return
	var b := bc.get_child(0) as Control
	var natural := b.get_combined_minimum_size()
	if natural.y <= 0.0:
		return
	var avail := bc.size.y
	if avail <= 1.0:
		return
	var k := clampf(avail / natural.y, 0.72, 1.0)
	b.pivot_offset = natural / 2.0
	b.scale = Vector2(k, k)


func _process(delta: float) -> void:
	# the strip swaps every few seconds; a mission ready to claim stays put
	if mission_strip == null or board_bar == null:
		return
	_strip_t += delta
	var claimable := mission_claim.visible
	if _strip_t >= STRIP_SEC and not claimable:
		_strip_t = 0.0
		_show_mission = not _show_mission
		_show_strip(_show_mission)
	elif claimable and not _show_mission:
		_show_mission = true
		_show_strip(true)


func _show_strip(mission: bool) -> void:
	var a: Control = mission_strip if mission else board_bar
	var b: Control = board_bar if mission else mission_strip
	a.visible = true
	b.visible = false
	a.modulate.a = 0.0
	create_tween().tween_property(a, "modulate:a", 1.0, 0.25)


## Shows or hides the feature bar over the strip.
func _set_feature_bar(on: bool) -> void:
	if on and not feature_bar.visible:
		feature_bar.visible = true
		feature_bar.modulate.a = 0.0
		create_tween().tween_property(feature_bar, "modulate:a", 1.0, 0.25)
	elif not on:
		feature_bar.visible = false
	mission_strip.modulate.a = 0.0 if feature_bar.visible else 1.0
	board_bar.modulate.a = 0.0 if feature_bar.visible else 1.0


# ---------------------------------------------------------------- weekly board strip

func _build_board_bar() -> Control:
	board_bar = UIKit.panel(Color(UIKit.PANEL, 0.85), 22, Color(UIKit.GOLD, 0.45), 14.0)
	board_bar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	board_bar.mouse_filter = MOUSE_FILTER_STOP
	board_bar.visible = false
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
			LeaderboardView.open(get_tree().root, machine_id))
	return board_bar


func _update_board_bar(fetch: bool) -> void:
	if not is_instance_valid(board_bar):
		return
	var boards := GameState.boards()
	if not boards.has(machine_id):
		board_rank.text = "WEEKLY BOARD"
		var left := Economy.MAX_BOARDS - boards.size()
		board_points.text = ("TAP TO ENTER · %d left" % left) if left > 0 else "2 BOARDS ENTERED"
		return
	board_points.text = "%s pts" % UIKit.fmt(int(boards[machine_id]))
	if board_rank.text == "" or board_rank.text == "WEEKLY BOARD":
		board_rank.text = "THIS WEEK"
	if fetch:
		var res := await GameState.leaderboard(machine_id, true)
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
	_update_board_bar(_spins_since_rank % 10 == 0) # look up the rank now and then, not every spin


# ---------------------------------------------------------------- mission strip

func _build_mission_strip() -> Control:
	mission_strip = UIKit.panel(Color(UIKit.PANEL, 0.85), 22, Color(accent, 0.35), 14.0)
	mission_strip.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	mission_strip.add_child(row)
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
	mission_bar.color_a = accent
	mission_bar.color_b = UIKit.MINT
	col.add_child(mission_bar)
	row.add_child(col)
	mission_claim = UIKit.button("CLAIM", 22, true, UIKit.MINT)
	mission_claim.add_theme_color_override("font_color", UIKit.BG_DEEP)
	mission_claim.pressed.connect(_on_mission_claim)
	row.add_child(mission_claim)
	return mission_strip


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
		# a mission for another machine ranks below one that can move here
		if t.has("machine") and String(t["machine"]) != machine_id and ratio < 1.0:
			score -= 1.0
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
		mission_claim.text = "+" + UIKit.fmt_short(Economy.mission_reward(GameState.level, tmpl))
		mission_claim.visible = true
	else:
		mission_count.text = "%d / %d" % [int(best["progress"]), int(tmpl["target"])]


func _on_mission_claim() -> void:
	if _mission_id == "":
		return
	mission_claim.disabled = true
	var res := await GameState.claim_mission(_mission_id)
	if not is_instance_valid(mission_claim):
		return
	mission_claim.disabled = false
	if res.get("ok", false):
		Sfx.play("levelup")
		get_tree().call_group("ui_root", "burst_at", mission_claim.get_global_rect().get_center())
	else:
		_toast(_error_text(res))


# ---------------------------------------------------------------- input and bets

func _error_text(res: Dictionary) -> String:
	match String(res.get("error", "")):
		"network":
			return "No connection. Check your internet and try again."
		"not_enough_coins":
			return "Not enough coins for that bet"
		"bet_locked":
			return "That bet isn't unlocked yet"
		"machine_locked":
			return "%s opens at level %d" % [_title_text().capitalize(), Economy.machine_level(machine_id)]
		"too_fast":
			return "Slow down a little"
	return "Something went wrong. Please try again."


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_on_spin_pressed()
		get_viewport().set_input_as_handled()


func _on_spin_pressed() -> void:
	if auto_left > 0:
		auto_left = 0
		_refresh()
		if busy:
			_hurry()
		return
	if busy:
		_hurry()
		return
	if _free_left() > 0:
		return
	Sfx.play("click", 0.8)
	spin()


func _on_auto_pressed() -> void:
	if _free_left() > 0:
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
	if token_btn.active() and bet_index > Economy.TOKEN_MAX_BET_INDEX and not busy and _free_left() == 0:
		_set_bet(Economy.TOKEN_MAX_BET_INDEX)
		_toast("Free-spin tokens play at bets up to %s" % UIKit.fmt_short(current_bet()))
	_refresh()


func _change_bet(delta: int) -> void:
	if busy or _free_left() > 0:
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
	if ni > GameState.max_bet_index(machine_id):
		Sfx.play("deny")
		_toast(_bet_lock_text(ni))
		return
	_set_bet(ni)
	_refresh()


func _set_bet(i: int) -> void:
	bet_index = i
	GameState.set_bet_index(machine_id, bet_index)
	_on_bet_changed()


## Why a bet is locked: player level, machine mastery, or both.
func _bet_lock_text(i: int) -> String:
	var need_lv: int = VoltMath.BET_UNLOCK_LEVEL[i]
	var need_m: int = VoltMath.BET_MASTERY[i]
	var spins_needed: int = Economy.MASTERY_SPINS[need_m - 1] - GameState.machine_spins(machine_id)
	var parts := []
	if GameState.level < need_lv:
		parts.append("reach level %d" % need_lv)
	if GameState.mastery(machine_id) < need_m:
		parts.append("play %s more spins here" % UIKit.fmt(spins_needed))
	return "%s bet: %s" % [UIKit.fmt_short(VoltMath.BETS[i]), " and ".join(parts)]


func _on_back() -> void:
	auto_left = 0
	if busy:
		_exit_after_spin = true
		_hurry()
		return
	exit_requested.emit()


func _on_next_timer() -> void:
	if busy:
		return
	if _free_left() > 0 or auto_left > 0:
		spin()


func _toast(text: String) -> void:
	get_tree().call_group("ui_root", "show_toast", text)


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


## After every spin: board points, and (once a session) why a tiny bet earned no progress.
func _after_spin(res: Dictionary) -> void:
	_show_points_gain(int(res.get("points", 0)))
	_maybe_machine_tour()
	if not res.get("counts", true) and not res.get("token", false) and not _low_bet_hinted:
		_low_bet_hinted = true
		_toast("Small bets don't count for missions, boards or mastery. Raise your bet to count.")


## The middle part of the tour (bet, autospin, rules, styles, missions), after a new player's
## third spin, once the machine is quiet.
func _maybe_machine_tour() -> void:
	if Tutorial.seen("machine") or not Tutorial.seen("first") or Tutorial.is_active():
		return
	if int(GameState.profile.get("stats", {}).get("spins", 0)) < 3:
		return
	await get_tree().create_timer(1.6).timeout
	if is_inside_tree() and not busy and auto_left == 0 and _free_left() == 0 and not Tutorial.is_active():
		Tutorial.start(get_tree().get_first_node_in_group("ui_root") as Control, "machine")


func _refresh() -> void:
	var free := _free_left() > 0
	bet_value.text = UIKit.fmt_short(current_bet())
	bet_minus.disabled = busy or free or bet_index == 0
	bet_plus.disabled = busy or free or bet_index >= VoltMath.BETS.size() - 1 or (token_btn.active() and bet_index >= Economy.TOKEN_MAX_BET_INDEX)
	auto_btn.disabled = free
	token_btn.disabled = free
	if free:
		spin_btn.set_texts("FREE", "%d LEFT" % _free_left(), UIKit.PINK)
	elif auto_left > 0:
		spin_btn.set_texts("STOP", "AUTO %d" % auto_left, accent)
	elif token_btn.active():
		spin_btn.set_texts("FREE", "%d FREE SPINS" % GameState.tokens(machine_id), UIKit.MINT)
	else:
		spin_btn.set_texts("SPIN", UIKit.fmt(current_bet()), _spin_colour())
	auto_btn.text = "ON" if auto_left > 0 else "%d×" % AUTO_SPINS


func _spin_colour() -> Color:
	return UIKit.PINK


# ---------------------------------------------------------------- wins

## Wins under a big win. Under 1x: a quiet "+N". From NICE_WIN_X: "NICE WIN" and coins
## bursting from the board. Otherwise the amount counts up in gold.
func _count_win(total: int, ratio: float) -> void:
	if ratio < 1.0:
		Sfx.play("coin", randf_range(0.97, 1.04), -6.0)
		win_label.set_text("+" + UIKit.fmt(total), true)
		return
	var nice := ratio >= NICE_WIN_X
	Sfx.play("bigwin" if nice else "win")
	Sfx.play("coins" if ratio >= 2.0 else "coin", randf_range(0.97, 1.04))
	var dur := clampf(1.5 + (ratio - NICE_WIN_X) * 0.1, 1.5, 2.5) if nice else clampf(0.35 + ratio * 0.08, 0.35, 0.9)
	var word := "NICE WIN " if nice else "WIN "
	if nice:
		_shake(6.0)
		get_tree().call_group("ui_root", "burst_at", _board_center())
	win_label.set_text(word + UIKit.fmt(0), true)
	var tw := create_tween()
	tw.tween_method(func(x: float) -> void: win_label.set_text(word + UIKit.fmt(int(x)), false), 0.0, float(total), dur).set_ease(Tween.EASE_OUT)
	var ticks := int(dur / 0.09)
	for k in ticks:
		Sfx.play("coin", randf_range(0.96, 1.05), -7.0)
		await _wait(0.09)
		if nice and k % 6 == 5 and is_inside_tree():
			get_tree().call_group("ui_root", "burst_at", _board_center())
	if tw.is_running():
		await tw.finished
	win_label.punch(1.18 if nice else 1.12)


func _tier_colour(k: int) -> Color:
	return [UIKit.GOLD, accent, UIKit.PINK, Color.WHITE, UIKit.GOLD][clampi(k, 0, 4)]


## The full-screen celebration. Longer for bigger wins; LEGENDARY (500x+) gets the longest.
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
	# each tier passed adds time, so every step up gets a moment
	var count_time := 1.8 + 1.1 * tiers.size() + (2.0 if ratio >= 500.0 else 0.0)
	await o.run(title, total, sub, UIKit.GOLD, count_time, tiers)


func _big_win(total: int, bet: int) -> void:
	await _celebrate(total, bet, "%dx your bet" % int(float(total) / float(bet)))


## A feature's announcement: the rules show the first RULES_SHOWN times, then just the title.
func _feature_overlay(key: String, title: String, rules: String, colour: Color, short: String = "") -> void:
	var seen := _seen_count(key)
	_bump_seen(key)
	var o := WinOverlay.new()
	get_tree().root.add_child.call_deferred(o)
	await o.ready
	await o.run(title, -1, rules if seen < RULES_SHOWN else short, colour, 0.9 if seen < RULES_SHOWN else 0.2)


static func _seen_count(key: String) -> int:
	var cf := ConfigFile.new()
	cf.load("user://seen.cfg")
	return int(cf.get_value("features", key, 0))


static func _bump_seen(key: String) -> void:
	var cf := ConfigFile.new()
	cf.load("user://seen.cfg")
	cf.set_value("features", key, int(cf.get_value("features", key, 0)) + 1)
	cf.save("user://seen.cfg")


## Shakes the screen. Overlapping shakes restart from the true resting place, so the screen
## never drifts.
func _shake(amount: float) -> void:
	if GameState.reduce_motion():
		amount *= 0.25
	if _shake_tw != null and _shake_tw.is_valid():
		_shake_tw.kill()
	else:
		_shake_base = position
	position = _shake_base
	_shake_tw = create_tween()
	for k in 7:
		var f := amount * (1.0 - k / 7.0)
		_shake_tw.tween_property(self, "position", _shake_base + Vector2(randf_range(-f, f), randf_range(-f, f)), 0.035)
	_shake_tw.tween_property(self, "position", _shake_base, 0.05)


# ---------------------------------------------------------------- out of coins

## Drops to the biggest bet the player can afford, or offers ways to get more coins.
func _handle_cant_afford() -> void:
	for i in range(bet_index, -1, -1):
		if GameState.can_afford(VoltMath.BETS[i]):
			_set_bet(i)
			_refresh()
			_toast("Bet lowered to %s" % UIKit.fmt_short(current_bet()))
			return
	Sfx.play("deny")
	var m := Modal.open(get_tree().root, "Out of coins")
	var left := GameState.topup_seconds_left()
	if left <= 0:
		m.add_text("Here's a free top-up to keep playing.")
		var b := UIKit.button("Collect %s coins" % UIKit.fmt(Economy.topup_amount(GameState.level)), 30, true, UIKit.PINK)
		b.pressed.connect(func() -> void:
			b.disabled = true
			var res := await GameState.claim_topup()
			if res.get("ok", false):
				Sfx.play("levelup")
			elif is_instance_valid(self):
				_toast(_error_text(res))
			m.close())
		m.content.add_child(b)
	else:
		m.add_text("Next free top-up in %s. Your daily reward and missions also give coins." % UIKit.fmt_duration(left))
	if Monetization.ads_available() and GameState.ads_left() > 0:
		var ad := UIKit.button("Watch an ad for %s coins" % UIKit.fmt(Economy.ad_reward(GameState.level)), 26, left > 0, accent)
		ad.pressed.connect(func() -> void:
			m.close()
			get_tree().get_first_node_in_group("ui_root").watch_ad())
		m.content.add_child(ad)
	# the one-time starter pack, offered only here
	var sp := Monetization.starter_product() if Monetization.store_available() else {}
	if not sp.is_empty():
		var st := UIKit.button("Starter pack: %s coins + %d free spins · %s" % [UIKit.fmt_short(int(sp["coins"])), Economy.STARTER_TOKENS, String(sp["price"])], 22, false, UIKit.GOLD)
		st.pressed.connect(func() -> void:
			m.close()
			get_tree().get_first_node_in_group("ui_root").buy_pack(String(sp["id"])))
		m.content.add_child(st)
		m.add_text("One time only. Coins are virtual and have no cash value.", 18)
