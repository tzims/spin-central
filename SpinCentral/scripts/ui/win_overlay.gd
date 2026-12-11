class_name WinOverlay
extends Control
## Full-screen celebration for big wins and the Overload bonus. Tap to skip.

signal finished

var _title: WinText
var _amount: WinText
var _amount_value := 0.0
var _pile_acc := 0.0
var _sub: Label
var _burst: Burst
var _counting := false
var _done := false
var _target := 0
var _count_tween: Tween
var _emit_acc := 0.0
var _colors: Array = []
var _armed := false ## taps count only once the overlay is fully up, so a quick tap can't close it early
var _center: Control
## Each tier the count passes (BIG -> SUPER -> MEGA -> EPIC) makes the celebration bigger:
## a denser coin shower, a harder shake and, at MEGA and EPIC, coin fountains from the corners.
var _level := 0
var _trauma := 0.0 ## shake amount, 0..1; the shake is trauma squared so small hits stay subtle
var _shake_t := 0.0
var _last_flash := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.035, 0.8)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)
	_burst = Burst.new()
	_burst.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_burst)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	_center = center
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)
	_title = WinText.new(104, "gold")
	v.add_child(_title)
	_amount = WinText.new(84, "white")
	_amount.wave = false
	v.add_child(_amount)
	_sub = UIKit.label("", 30, UIKit.TEXT, 600, HORIZONTAL_ALIGNMENT_CENTER)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.custom_minimum_size.x = 620
	v.add_child(_sub)
	var hint := UIKit.label("Tap to continue", 22, Color(UIKit.TEXT_DIM, 0.6), 600, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(UIKit.spacer(false, 30, true))
	v.add_child(hint)


## Shows the overlay and returns when the player taps or it times out.
## amount < 0 hides the counter (used for the Overload intro).
## tiers: pass a list of [threshold, title, colour]; the title steps up as the count passes
## each threshold (BIG WIN -> SUPER -> MEGA ...), with a flash and a hit each time.
func run(title: String, amount: int, sub: String, color: Color, count_time: float = 2.2, tiers: Array = []) -> void:
	_colors = [color, UIKit.GOLD, UIKit.CYAN, UIKit.PINK, Color.WHITE]
	_tiers = tiers
	_set_title(title, color)
	_sub.text = sub
	_target = amount
	_amount.visible = amount >= 0
	Sfx.duck_music(count_time + 2.5)
	await get_tree().process_frame
	_pop_title()
	_burst.emit(size / 2.0, 110, _colors, 1200.0)
	_flash_screen(color)
	GameState.haptic(60, 1.0)
	if amount >= 0:
		_counting = true
		# the count spends equal time between tiers, so every step up gets its own moment
		_stops = [0.0]
		for t in tiers:
			if float(t[0]) < float(amount):
				_stops.append(float(t[0]))
		_stops.append(float(amount))
		_count_tween = create_tween()
		_count_tween.tween_method(_show_progress, 0.0, 1.0, count_time)
		Sfx.play("coin_pile")
		_count_tween.finished.connect(func() -> void:
			_counting = false
			_amount.punch()
			Sfx.play("coins"))
	get_tree().create_timer(count_time + 1.8).timeout.connect(_finish)
	_armed = true
	if _done:
		return
	await finished


var _tiers: Array = []
var _tier_shown := 0
var _stops: Array = [] ## the amounts the count passes through: 0, each tier, the total


## p runs 0..1 over the count; each stretch between two stops gets the same share of time.
func _show_progress(p: float) -> void:
	var n := _stops.size() - 1
	if n <= 0:
		return
	var seg := mini(int(p * n), n - 1)
	var local := p * n - seg
	# ease out within each stretch, and only the last stretch slows right down
	var e := 1.0 - pow(1.0 - local, 3.0 if seg == n - 1 else 1.6)
	_show_amount(lerpf(float(_stops[seg]), float(_stops[seg + 1]), e))


## Lettering style for each celebration colour.
static func style_for(color: Color) -> String:
	if color == UIKit.CYAN:
		return "electric"
	if color == UIKit.PINK:
		return "fire"
	if color == Color.WHITE:
		return "platinum"
	return "gold"


func _set_title(t: String, color: Color) -> void:
	_title.style = style_for(color)
	_title._base_size = 104 if t.length() <= 9 else 84
	_title.set_text(t, true)


func _pop_title() -> void:
	_title.punch(1.15)


func _flash_screen(color: Color) -> void:
	# At most about three bright flashes a second (photosensitivity guidance); softer with Reduce motion.
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_flash < 0.34:
		return
	_last_flash = now
	var f := ColorRect.new()
	f.color = Color(color.lerp(Color.WHITE, 0.6), 0.2 if GameState.reduce_motion() else 0.55)
	f.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	f.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(f)
	var tw := create_tween()
	tw.tween_property(f, "color:a", 0.0, 0.35)
	tw.tween_callback(f.queue_free)


func _show_amount(v: float) -> void:
	_amount_value = v
	var s := UIKit.fmt(int(v))
	if s != _amount.text:
		_amount.set_text(s, _amount.text == "") # letters pop in once, then just update
	# Step the title up through the win tiers as the count climbs.
	while _tier_shown < _tiers.size() and v >= float(_tiers[_tier_shown][0]):
		var t: Array = _tiers[_tier_shown]
		_tier_shown += 1
		_level = _tier_shown
		_set_title(t[1], t[2])
		_pop_title()
		_flash_screen(t[2])
		_burst.emit(size / 2.0, 70 + 30 * _level, [t[2], UIKit.GOLD, Color.WHITE], 1100.0 + 100.0 * _level)
		_trauma = minf(1.0, _trauma + 0.3 + 0.12 * _level)
		Sfx.play("megawin" if _tier_shown >= 2 else "bigwin")
		GameState.haptic(80, 1.0)


func _process(delta: float) -> void:
	_emit_acc += delta
	if not _done and _emit_acc > 0.07:
		_emit_acc = 0.0
		# coin shower from the top (denser with every tier), plus sparks from the middle
		for k in 1 + _level:
			_burst.emit(Vector2(randf_range(0.05, 0.95) * size.x, -20.0), 3, [UIKit.GOLD, UIKit.GOLD, Color.WHITE], 380.0, -0.6)
		_burst.emit(Vector2(randf_range(0.2, 0.8) * size.x, size.y * 0.45), 3, _colors, 650.0)
		if _level >= 3: # MEGA and EPIC: coin fountains from both bottom corners
			for x in [0.04, 0.96]:
				_burst.emit(Vector2(x * size.x, size.y + 10.0), 2 + (_level - 3) * 2, [UIKit.GOLD, UIKit.GOLD, Color.WHITE], 900.0, 1.1)
		if _counting:
			# coins keep landing while the amount climbs, getting busier towards the end
			Sfx.play("coin", randf_range(0.96, 1.06), -8.0 + _amount_progress() * 4.0)
	# Shake the celebration (not the game) from a decaying trauma value, using smooth sines.
	if _trauma > 0.0:
		_trauma = maxf(0.0, _trauma - delta * 1.4)
		_shake_t += delta * 30.0
		var s := _trauma * _trauma * (0.0 if GameState.reduce_motion() else 1.0)
		_center.position = Vector2(14.0 * s * sin(_shake_t * 1.7), 9.0 * s * sin(_shake_t * 2.3))
		_center.rotation = 0.02 * s * sin(_shake_t * 1.1)
		if _trauma == 0.0:
			_center.position = Vector2.ZERO
			_center.rotation = 0.0
	if _counting:
		_pile_acc += delta
		if _pile_acc > 1.3:
			_pile_acc = 0.0
			Sfx.play("coin_pile", randf_range(0.97, 1.04))


func _amount_progress() -> float:
	if _target <= 0:
		return 0.0
	return clampf(_amount_value / float(_target), 0.0, 1.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if not _armed:
			return
		if _counting:
			# skipping jumps straight to the top tier: one flash, not one per tier
			_count_tween.kill()
			_counting = false
			var top := -1
			for k in _tiers.size():
				if float(_target) >= float(_tiers[k][0]):
					top = k
			if top >= _tier_shown:
				_tier_shown = top
			_show_amount(_target)
			_amount.punch()
			Sfx.play("coins")
		else:
			_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
	finished.emit()
