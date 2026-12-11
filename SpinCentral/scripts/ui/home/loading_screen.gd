class_name LoadingScreen
extends Control
## The first thing the app shows: the logo, a progress bar that fills as the game signs in and gets
## its sounds and reels ready, and tips that explain what the game is about while it loads.

signal done

const TIPS := [
	"Spin to earn XP. Every level pays coins and opens something new.",
	"Level up to unlock new machines. Magma Vaults opens at level 5.",
	"Every machine has a hidden bonus feature. Find out how to trigger it in its guide.",
	"Collect your daily reward on the Rewards page. The streak grows every day.",
	"Earn badges, frames and titles, then show them off on your banner in Customise.",
	"Join a club at level %d and win the weekly Club Spinoff together." % Economy.CLUB_LEVEL,
	"Swipe left and right, or use the bar at the bottom, to move between pages.",
]
const STEPS := [
	["Signing in", "signed"],
	["Tuning the sounds", "sounds"],
	["Polishing the reels", "reels"],
]

var signed_in := false
var min_time := 2.2 ## seconds: long enough to read the first tip
var _t := 0.0
var _shown := 0.0
var _bar: MeterBar
var _status: Label
var _tip: Label
var _tip_i := 0
var _tip_t := 0.0
var _art: Control
var _finished := false
var _failed: Control


func _ready() -> void:
	_tip_i = randi() % TIPS.size()
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 26)
	add_child(col)
	_art = Control.new()
	_art.custom_minimum_size = Vector2(0, 360)
	_art.draw.connect(_draw_art)
	col.add_child(_art)
	col.add_child(UIKit.glow(UIKit.label("SPIN CENTRAL", 72, UIKit.TEXT, 900, HORIZONTAL_ALIGNMENT_CENTER), UIKit.PURPLE, 24))
	col.add_child(UIKit.label("Spin. Level up. Unlock it all.", 26, UIKit.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UIKit.spacer(false, 40, true))
	_bar = MeterBar.new(22)
	_bar.color_a = UIKit.PINK
	_bar.color_b = UIKit.GOLD
	_bar.max_value = 1000
	_bar.custom_minimum_size = Vector2(520, 22)
	_bar.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(_bar)
	_status = UIKit.label("", 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_status)
	col.add_child(UIKit.spacer(false, 40, true))
	var card := UIKit.panel(UIKit.PANEL, 26, Color(UIKit.CYAN, 0.35), 20.0)
	card.custom_minimum_size.x = 600
	card.size_flags_horizontal = SIZE_SHRINK_CENTER
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	cv.add_child(UIKit.label("TIP", 18, UIKit.CYAN, 900, HORIZONTAL_ALIGNMENT_CENTER))
	_tip = UIKit.label(TIPS[_tip_i], 25, UIKit.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(540, 96)
	cv.add_child(_tip)
	card.add_child(cv)
	col.add_child(card)


func _ready_steps() -> Dictionary:
	return {"signed": signed_in, "sounds": Sfx.is_ready(), "reels": SymbolBake.is_ready()}


func _process(delta: float) -> void:
	_t += delta
	_art.queue_redraw()
	if _failed:
		return
	var st := _ready_steps()
	var have := 0
	var doing := ""
	for s in STEPS:
		if st[s[1]]:
			have += 1
		elif doing == "":
			doing = s[0]
	# the bar moves with time too (so it never sits still), but only fills once everything's ready
	var tf := clampf(_t / maxf(min_time, 0.01), 0.0, 1.0)
	var target := tf if have == STEPS.size() else minf(tf, (have + 0.8) / STEPS.size())
	_shown = move_toward(_shown, target, delta * 1.4)
	_bar.set_value(int(_shown * 1000), false)
	_status.text = (doing + "…") if doing != "" else "Ready!"
	_tip_t += delta
	if _tip_t > 3.2:
		_tip_t = 0.0
		_next_tip()
	if not _finished and have == STEPS.size() and _shown >= 0.999:
		_finished = true
		Sfx.play("reward")
		done.emit()


func _next_tip() -> void:
	var tw := create_tween()
	tw.tween_property(_tip, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void:
		_tip_i = (_tip_i + 1) % TIPS.size()
		_tip.text = TIPS[_tip_i])
	tw.tween_property(_tip, "modulate:a", 1.0, 0.25)


## Couldn't reach the server: say so and offer to try again.
func show_failed(retry: Callable) -> void:
	if _failed:
		return
	_status.text = "Can't connect right now."
	_failed = UIKit.button("Try again", 30, true, UIKit.PINK)
	(_failed as Button).size_flags_horizontal = SIZE_SHRINK_CENTER
	(_failed as Button).pressed.connect(func() -> void:
		_failed.queue_free()
		_failed = null
		retry.call())
	_status.get_parent().add_child(_failed)
	_status.get_parent().move_child(_failed, _status.get_index() + 1)


## The logo art: a little slot machine whose three reels spin, under slowly turning light.
func _draw_art() -> void:
	var c := _art.size / 2.0
	for k in 14:
		var a := k * TAU / 14.0 + _t * 0.25
		UIKit.poly(_art, PackedVector2Array([c, c + Vector2(cos(a - 0.08), sin(a - 0.08)) * 420.0, c + Vector2(cos(a + 0.08), sin(a + 0.08)) * 420.0]), Color(UIKit.PURPLE, 0.07))
	UIKit.disc(_art, c, 150.0, Color(UIKit.PURPLE, 0.12))
	var bob := sin(_t * 2.2) * 6.0
	var body := Rect2(c + Vector2(-170, -120 + bob), Vector2(340, 240))
	UIKit.draw_box(_art, body, Color("2a1f4f"), 40, UIKit.GOLD, 6, Color(UIKit.GOLD, 0.35), 24)
	var syms := ["7", "star", "gem", "7", "heart", "bolt"]
	var cols := [UIKit.GOLD, UIKit.CYAN, UIKit.PINK]
	for k in 3:
		var win := Rect2(Vector2(body.position.x + 24 + k * 102, body.position.y + 30), Vector2(88, 180))
		UIKit.draw_box(_art, win, Color(0.04, 0.05, 0.08), 16)
		# each reel scrolls at its own speed; the symbol in the middle is the one "landing"
		var speed := 3.0 + k * 1.1
		var pos := _t * speed
		for j in range(-1, 2):
			var idx := int(floor(pos)) + j
			var y := win.get_center().y + (j - fposmod(pos, 1.0)) * 70.0
			if absf(y - win.get_center().y) > 80.0:
				continue
			var a := 1.0 - absf(y - win.get_center().y) / 90.0
			var sym := String(syms[posmod(idx + k * 2, syms.size())])
			var sc := Color(cols[posmod(idx + k, 3)], a)
			if sym == "7":
				UIKit.draw_text_centered(_art, "7", Vector2(win.get_center().x, y), 60, sc, 900)
			else:
				BadgeArt.draw_icon(_art, sym, Vector2(win.get_center().x, y), 26.0, sc)
	# the lever
	var lx := body.end.x + 22.0
	_art.draw_line(Vector2(lx, body.position.y + 60), Vector2(lx, body.get_center().y + 30), UIKit.GOLD, 10.0, true)
	UIKit.disc(_art, Vector2(lx, body.position.y + 48 + sin(_t * 2.2) * 4.0), 20.0, UIKit.PINK)
