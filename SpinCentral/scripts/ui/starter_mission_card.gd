class_name StarterMissionCard
extends PanelContainer
## A new player's first goal: spin and reach level 5. Shows the XP bar from level 1 to 5 and the
## reward; at level 5 it turns into a COLLECT button, and once collected it's gone for good.

var _bar: MeterBar
var _left: Label
var _btn: Button
var _collecting := false


static func progress() -> Array:
	var total := 0
	var done := 0
	for lv in range(1, Economy.STARTER_MISSION_LEVEL):
		total += Economy.xp_needed(lv)
		if lv < GameState.level:
			done += Economy.xp_needed(lv)
	if GameState.level < Economy.STARTER_MISSION_LEVEL:
		done += GameState.xp
	return [mini(done, total), total]


func _ready() -> void:
	add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.GOLD, 0.1), 26, Color(UIKit.GOLD, 0.8), 3, Color(UIKit.GOLD, 0.2), 14, 18.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UIKit.label("STARTER MISSION", 26, UIKit.GOLD, 900))
	head.add_child(UIKit.spacer())
	head.add_child(UIKit.label("LV %d" % Economy.STARTER_MISSION_LEVEL, 24, UIKit.GOLD, 900))
	v.add_child(head)
	v.add_child(UIKit.label("Spin and reach level %d" % Economy.STARTER_MISSION_LEVEL, 25, UIKit.TEXT, 900))
	var reward := UIKit.label("Reward: %s coins + %d free spins on Magma Vaults. Clubs open too!" % [UIKit.fmt(Economy.STARTER_MISSION_COINS), Economy.STARTER_MISSION_TOKENS], 19, UIKit.TEXT_DIM, 700)
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(reward)
	_bar = MeterBar.new(16)
	_bar.color_a = Color(UIKit.GOLD, 0.7)
	_bar.color_b = UIKit.GOLD
	v.add_child(_bar)
	_left = UIKit.label("", 18, UIKit.TEXT_DIM, 800)
	v.add_child(_left)
	_btn = UIKit.button("COLLECT REWARD", 28, true, UIKit.GOLD)
	_btn.add_theme_color_override("font_color", UIKit.BG_DEEP)
	_btn.custom_minimum_size.y = 80
	_btn.pressed.connect(_collect)
	v.add_child(_btn)
	GameState.xp_changed.connect(func(_l: int, _x: int, _n: int) -> void: _refresh())
	GameState.profile_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	if not GameState.starter_mission_open():
		if not _collecting: # while collecting, the fade-out below removes the card
			queue_free()
		return
	var p := progress()
	_bar.max_value = maxf(float(p[1]), 1.0)
	_bar.set_value(float(p[0]), false)
	var ready := GameState.level >= Economy.STARTER_MISSION_LEVEL
	_btn.visible = ready
	_left.text = "Complete! Collect your reward." if ready else "%s XP to go · every spin earns XP" % UIKit.fmt(int(p[1]) - int(p[0]))


func _collect() -> void:
	_btn.disabled = true
	_collecting = true
	var res := await GameState.claim_starter_mission()
	if res.get("ok", false):
		Sfx.play("bigwin")
		GameState.haptic(80, 1.0)
		GameState.reveal_coins()
		get_tree().call_group("ui_root", "burst_at", get_global_rect().get_center())
		get_tree().call_group("ui_root", "show_toast", "Starter Mission complete! +%s coins, +%d Magma free spins" % [UIKit.fmt(int(res["reward"])), int(res["tokens"])])
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.4)
		tw.tween_callback(queue_free)
	else:
		_collecting = false
		_btn.disabled = false
		get_tree().call_group("ui_root", "show_toast", "Couldn't collect that right now.")


## The pop-up when a player reaches level 5 (wherever they are): COLLECT, the coins counting up,
## then straight to Magma Vaults with the free spins switched on.
static func show_complete(host: Control) -> void:
	var m := Modal.open(host, "Starter Mission complete!", 620)
	m.add_to_group("starter_popup")
	var top := m.add_text("You reached level %d. Clubs are open too!" % Economy.STARTER_MISSION_LEVEL, 23, UIKit.TEXT)
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var amount := UIKit.label(UIKit.fmt(Economy.STARTER_MISSION_COINS), 64, UIKit.GOLD, 900, HORIZONTAL_ALIGNMENT_CENTER)
	m.content.add_child(UIKit.glow(amount, UIKit.GOLD, 16))
	var sub := m.add_text("COINS  +  %d MAGMA VAULTS FREE SPINS" % Economy.STARTER_MISSION_TOKENS, 22, UIKit.TEXT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn := UIKit.button("COLLECT", 34, true, UIKit.GOLD)
	btn.add_theme_color_override("font_color", UIKit.BG_DEEP)
	btn.custom_minimum_size.y = 96
	m.content.add_child(btn)
	var later := m.add_text("", 21)
	later.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var collected := [false]
	btn.pressed.connect(func() -> void:
		if collected[0]:
			m.close()
			MachineScreen.tokens_on_for = MagmaMath.MACHINE_ID
			host.get_tree().call_group("ui_root", "open_machine", MagmaMath.MACHINE_ID)
			return
		btn.disabled = true
		var res := await GameState.claim_starter_mission()
		if not is_instance_valid(btn):
			return
		btn.disabled = false
		if not res.get("ok", false):
			later.text = "Couldn't collect that right now. Try again from the lobby."
			return
		collected[0] = true
		Sfx.play("bigwin")
		GameState.haptic(80, 1.0)
		GameState.reveal_coins()
		host.get_tree().call_group("ui_root", "burst_at", amount.get_global_rect().get_center())
		var tw := amount.create_tween()
		tw.tween_method(func(v: float) -> void: amount.text = UIKit.fmt(int(v)), 0.0, float(res["reward"]), 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		btn.text = "PLAY MAGMA VAULTS"
		btn.add_theme_font_size_override("font_size", 30)
		later.text = "or tap outside to keep playing here")
