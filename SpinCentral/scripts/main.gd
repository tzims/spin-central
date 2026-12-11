extends Control
## App shell: animated background, top bar (coins, level, menu), screen switching and toasts.

## Dark charcoal with slow, soft deep-blue and indigo light. `parallax` moves the light
## more slowly than the page when the lobby scrolls, which gives a sense of depth.
const BG_SHADER := """
shader_type canvas_item;
uniform vec2 px_size = vec2(720.0, 1560.0);
uniform float parallax = 0.0;
float blob(vec2 uv, vec2 p, vec2 a, float r) {
	return smoothstep(r, 0.0, length((uv - p) * a));
}
void fragment() {
	vec2 uv = UV;
	vec3 col = mix(vec3(0.071, 0.078, 0.094), vec3(0.039, 0.043, 0.055), uv.y);
	float t = TIME * 0.05;
	vec2 a = vec2(1.0, px_size.y / px_size.x);
	float py = parallax * 0.25 / px_size.y;
	vec2 p1 = vec2(0.18 + 0.14 * sin(t * 1.3), 0.14 + 0.06 * cos(t) - py);
	vec2 p2 = vec2(0.88 + 0.08 * cos(t * 0.9), 0.52 + 0.1 * sin(t * 1.1) - py * 1.6);
	vec2 p3 = vec2(0.32 + 0.16 * cos(t * 0.7), 0.95 + 0.05 * sin(t * 1.7) - py * 2.2);
	col += vec3(0.13, 0.28, 0.85) * 0.16 * blob(uv, p1, a, 0.9);
	col += vec3(0.32, 0.22, 0.78) * 0.11 * blob(uv, p2, a, 0.85);
	col += vec3(0.05, 0.45, 0.55) * 0.09 * blob(uv, p3, a, 0.8);
	vec2 v = uv - 0.5;
	col *= 1.0 - dot(v, v) * 0.55;
	// fine grain so the gradients never band
	col += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.012;
	COLOR = vec4(col, 1.0);
}
"""

var _host: Control
var _current: Control
var _coin_label: Label
var _coin_shown := 0.0
var _coin_tween: Tween
var _coin_icon: Glyph
var _level_label: Label
var _xp_bar: MeterBar
var _xp_text: Label
var _toast_layer: Control
var _bg: ColorRect
var _burst: Burst
var _toast_queue: Array[String] = []
var _top_bar: Control

## ---- Frame pacing: 60 frames a second whenever anything is happening (touches, scrolling,
## spins, features, celebrations), 30 when the screen is just sitting there. Idle decoration is
## drawn 30 times a second anyway, so the drop can't be seen, and it halves the work (and heat).
const FPS_ACTIVE := 60
const FPS_IDLE := 30
const IDLE_AFTER := 2.5 ## seconds without a touch or a spin before dropping to FPS_IDLE
var _last_active := 0.0
var _pace := true


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventKey \
			or (event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask != 0):
		_wake()


## Back to full speed straight away (also called by screens when something starts).
func _wake() -> void:
	_last_active = Time.get_ticks_msec() / 1000.0
	if _pace and Engine.max_fps != FPS_ACTIVE:
		Engine.max_fps = FPS_ACTIVE


func _process(_delta: float) -> void:
	if not _pace:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if (_current is MachineScreen and (_current as MachineScreen).busy) or (_burst != null and _burst.is_active()) or _coin_tween_running() or LevelUpFx.is_showing():
		_last_active = now
	Engine.max_fps = FPS_ACTIVE if now - _last_active < IDLE_AFTER else FPS_IDLE


func _coin_tween_running() -> bool:
	return _coin_tween != null and _coin_tween.is_running()


func _ready() -> void:
	add_to_group("ui_root")
	# Ready-made motion-blurred pictures of every symbol for spinning reels (see SymbolBake).
	get_tree().create_timer(0.25).timeout.connect(func() -> void: SymbolBake.bake(self))
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--no_pace"):
		_pace = false
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--loading_shot="): # test builds: a picture of the loading screen
				get_tree().create_timer(1.4).timeout.connect(func() -> void:
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(a.substr(15)))
	theme = UIKit.make_theme()
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bg.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = BG_SHADER
	_bg.material = mat
	_bg.z_index = -10 # under everything, including a machine style's backdrop (z -1)
	add_child(_bg)
	resized.connect(func() -> void: mat.set_shader_parameter("px_size", size))

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	add_child(margin)
	_margin = margin
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)
	_top_bar = _build_top_bar()
	col.add_child(_top_bar)
	_host = Control.new()
	_host.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(_host)

	_toast_layer = VBoxContainer.new()
	_toast_layer.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_toast_layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toast_layer)
	_apply_safe_area()
	# rotating, split view or a resized window moves the notch and home indicator
	get_viewport().size_changed.connect(_apply_safe_area)
	_burst = Burst.new()
	_burst.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_burst)

	GameState.display_coins_changed.connect(_on_coins)
	GameState.xp_changed.connect(_on_xp)
	GameState.leveled_up.connect(_on_level_up)
	GameState.notice.connect(_on_notice)
	if GameState.needs_age_check:
		_show_age_gate()
	else:
		_show_connecting()
	if GameState.is_ready:
		_on_signed_in(true)
	else:
		GameState.signed_in.connect(_on_signed_in)


## The loading screen: logo, progress and tips while the game signs in and gets ready.
func _show_connecting(failed: bool = false) -> void:
	var loading := _current as LoadingScreen
	if loading == null:
		loading = LoadingScreen.new()
		_top_bar.visible = false
		var args := OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()
		for a in args:
			if a.begins_with("--profile=") and not args.has("--slow_load"):
				loading.min_time = 0.5 # test runs don't wait to read the tips
		loading.signed_in = GameState.is_ready
		loading.done.connect(_enter_home)
		_swap(loading, 1, false)
	if failed:
		loading.show_failed(func() -> void: GameState.start())


func _enter_home() -> void:
	_top_bar.visible = true
	_top_bar.modulate.a = 0.0
	create_tween().tween_property(_top_bar, "modulate:a", 1.0, 0.35)
	show_lobby(true)
	if _first_launch():
		# a brand-new player gets a shower of starting coins and the tour, which ends with their
		# first spin on Volt Grid; the name is asked for at the first leaderboard visit and the
		# phone at the first friend invite
		GameState.set_setting("welcomed", true)
		_start_first_tour()
	_run_debug_args()


func _first_launch() -> bool:
	if GameState.settings.get("welcomed", false) or int(GameState.profile.get("stats", {}).get("spins", 0)) > 0:
		return false
	var args := OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()
	for a in args:
		if a.begins_with("--profile=") and not args.has("--welcome"):
			return false # test runs land in the lobby unless --welcome is given
	return true


## The coin shower, then (once it has landed, so it isn't dimmed) the first part of the tour.
func _start_first_tour() -> void:
	_welcome_shower()
	await get_tree().create_timer(1.8).timeout
	if _current is HomeScreen and not Tutorial.is_active():
		Tutorial.start(self, "first")


func _welcome_shower() -> void:
	await get_tree().create_timer(0.6).timeout
	Sfx.play("coins")
	Sfx.play("win", 1.1)
	GameState.haptic(60, 0.8)
	for k in 6:
		_burst.emit(Vector2(size.x * (0.15 + 0.14 * k), -20.0), 28, [UIKit.GOLD, Color("fff1b0")], 500.0, 0.0)
		await get_tree().create_timer(0.12).timeout


func _show_age_gate() -> void:
	var gate := AgeGate.new()
	_top_bar.visible = false # no coins or menu until the player is through the gate
	gate.passed.connect(func() -> void:
		_top_bar.visible = true
		_show_connecting())
	_swap(gate, 1, false)
	_run_debug_args.call_deferred()


func _on_signed_in(ok: bool) -> void:
	if not ok:
		_show_connecting(true)
		if not GameState.signed_in.is_connected(_on_signed_in):
			GameState.signed_in.connect(_on_signed_in)
		return
	_coin_shown = GameState.display_coins
	_coin_label.text = UIKit.fmt(GameState.display_coins)
	_on_xp(GameState.level, GameState.xp, Economy.xp_needed(GameState.level))
	if _current is LoadingScreen:
		(_current as LoadingScreen).signed_in = true # it moves on to the home screen when it's ready
	elif not (_current is HomeScreen or _current is MachineScreen):
		_enter_home()



## Called by scrolling screens: the background light drifts at a slower rate than the page.
func set_parallax(scroll_px: float) -> void:
	(_bg.material as ShaderMaterial).set_shader_parameter("parallax", scroll_px)


func burst_at(global_pos: Vector2) -> void:
	_burst.emit(global_pos - _burst.get_global_rect().position, 40, [UIKit.GOLD, UIKit.PINK, UIKit.CYAN], 700.0)


func _on_notice(kind: String, id: String) -> void:
	if kind == "achievement":
		var a := Economy.achievement(id)
		Sfx.play("levelup")
		show_toast("Achievement: %s  +%s coins" % [a["name"], UIKit.fmt(a["reward"])])
	elif kind == "friend":
		var n := int(id)
		Sfx.play("bigwin")
		burst_at(size / 2.0)
		show_toast("%s joined with your code! +%s coins" % ["A friend" if n == 1 else "%d friends" % n, UIKit.fmt(n * Economy.REFERRAL_BONUS)])
	elif kind == "mission":
		var t := Economy.mission_template(id)
		Sfx.play("charge")
		show_toast("Mission complete · claim +%s" % UIKit.fmt_short(Economy.mission_reward(GameState.level, t)))


var _margin: MarginContainer


func _apply_safe_area() -> void:
	var safe := _safe_area_margins()
	_margin.add_theme_constant_override("margin_top", int(safe.x) + 14)
	_margin.add_theme_constant_override("margin_bottom", int(safe.y) + 6)
	_toast_layer.offset_top = safe.x + 186


## Returns (top, bottom) insets in viewport pixels for the notch / home indicator.
func _safe_area_margins() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.y <= 0:
		return Vector2.ZERO
	var k := get_viewport_rect().size.y / float(win.y)
	return Vector2(safe.position.y * k, maxf(0.0, win.y - safe.end.y) * k)


func _build_top_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	bar.custom_minimum_size.y = 76

	var coins := PanelContainer.new()
	coins.add_theme_stylebox_override("panel", UIKit.box(UIKit.PANEL, 999, Color(UIKit.GOLD, 0.55), 2, Color(UIKit.GOLD, 0.2), 10, 8.0))
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 10)
	_coin_icon = Glyph.new("coin", 50)
	ch.add_child(_coin_icon)
	_coin_label = UIKit.label("0", 34, UIKit.TEXT, 900)
	_coin_label.custom_minimum_size.x = 150
	ch.add_child(_coin_label)
	var plus := IconButton.new("plus", 50, UIKit.GOLD)
	plus.pressed.connect(show_shop)
	ch.add_child(plus)
	coins.add_child(ch)
	Tutorial.tag(coins, "coins")
	bar.add_child(coins)

	bar.add_child(UIKit.spacer())

	# Level and XP: tap to see what the next levels unlock.
	var lvl := PanelContainer.new()
	lvl.add_theme_stylebox_override("panel", UIKit.box(UIKit.PANEL, 999, Color(UIKit.CYAN, 0.5), 2, Color(UIKit.CYAN, 0.12), 8, 10.0))
	lvl.mouse_filter = MOUSE_FILTER_STOP
	lvl.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("click")
			_show_levels())
	var lv := HBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	lv.mouse_filter = MOUSE_FILTER_IGNORE
	_level_label = UIKit.label("LV 1", 26, UIKit.TEXT, 900)
	lv.add_child(_level_label)
	var xv := VBoxContainer.new()
	xv.alignment = BoxContainer.ALIGNMENT_CENTER
	xv.add_theme_constant_override("separation", 2)
	xv.mouse_filter = MOUSE_FILTER_IGNORE
	_xp_bar = MeterBar.new(16)
	_xp_bar.custom_minimum_size.x = 168
	_xp_bar.color_a = UIKit.PINK
	_xp_bar.color_b = UIKit.CYAN
	xv.add_child(_xp_bar)
	_xp_text = UIKit.label("", 15, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_CENTER)
	xv.add_child(_xp_text)
	lv.add_child(xv)
	lvl.add_child(lv)
	Tutorial.tag(lvl, "level")
	bar.add_child(lvl)

	var menu := IconButton.new("menu", 64)
	menu.pressed.connect(_show_settings)
	Tutorial.tag(menu, "menu")
	bar.add_child(menu)
	return bar


# ---------------------------------------------------------------- navigation

## The home screen (five swipeable pages). Coming back from a machine returns to the page the
## player left from.
func show_lobby(animate: bool = true) -> void:
	set_parallax(0.0)
	Sfx.music("lobby")
	_swap(HomeScreen.new(), -1, animate)
	_maybe_lobby_tour()


## The last part of the tour, the first time a player who took the first part comes back here.
func _maybe_lobby_tour() -> void:
	if not Tutorial.seen("first") or Tutorial.seen("lobby") or Tutorial.is_active():
		return
	await get_tree().create_timer(0.8).timeout
	if _current is HomeScreen and not Tutorial.is_active() and get_tree().get_nodes_in_group("modal_open").is_empty():
		Tutorial.start(self, "lobby")

## Bottom inset (home indicator) in viewport pixels, for bars that reach the screen's edge.
func safe_bottom() -> float:
	return _safe_area_margins().y


func open_machine(id: String, animate: bool = true) -> void:
	match id:
		"volt_grid":
			var s := VoltGridScreen.new()
			s.exit_requested.connect(show_lobby)
			Sfx.music("volt")
			_swap(s, 1, animate)
		"magma_vaults":
			if GameState.level < Economy.machine_level(id):
				show_toast("Magma Vaults opens at level %d" % Economy.machine_level(id))
				return
			var mv := MagmaScreen.new()
			mv.exit_requested.connect(show_lobby)
			Sfx.music("magma")
			_swap(mv, 1, animate)


## Opens one of the home screen's pages (or a section of one): profile/customise, achievements,
## friends, club, rewards, library, play.
func open_page(name: String, animate: bool = true) -> void:
	if not GameState.is_ready:
		return
	if not _current is HomeScreen:
		show_lobby(animate)
		await get_tree().process_frame
		await get_tree().process_frame
	(_current as HomeScreen).open_section(name)


## Test builds: hear every sound's styles and pick one for each.
func open_sound_lab(animate: bool = true) -> void:
	var lab := SoundLab.new()
	lab.back_requested.connect(func() -> void:
		Sfx.stop_preview()
		show_lobby())
	_swap(lab, 1, animate)


func _swap(screen: Control, dir: int, animate: bool) -> void:
	var old := _current
	_current = screen
	_host.add_child(screen)
	screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if not animate:
		if old:
			old.queue_free()
		return
	screen.modulate.a = 0.0
	screen.position.x = 80.0 * dir
	var tw := create_tween().set_parallel()
	tw.tween_property(screen, "modulate:a", 1.0, 0.25)
	tw.tween_property(screen, "position:x", 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if old:
		old.mouse_filter = MOUSE_FILTER_IGNORE
		tw.tween_property(old, "modulate:a", 0.0, 0.15)
		tw.chain().tween_callback(old.queue_free)


# ---------------------------------------------------------------- top bar updates

func _on_coins(value: int) -> void:
	if _coin_tween:
		_coin_tween.kill()
	var up := value > _coin_shown
	_coin_tween = create_tween()
	_coin_tween.tween_method(_set_coin_shown, _coin_shown, float(value), 0.6 if up else 0.2).set_ease(Tween.EASE_OUT)
	if up:
		_coin_icon.pivot_offset = _coin_icon.size / 2.0
		var b := create_tween()
		b.tween_property(_coin_icon, "scale", Vector2(1.3, 1.3), 0.1)
		b.tween_property(_coin_icon, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_coin_shown(x: float) -> void:
	_coin_shown = x
	_coin_label.text = UIKit.fmt(int(x))


func _on_xp(level: int, xp: int, needed: int) -> void:
	_level_label.text = "LV %d" % level
	_xp_bar.max_value = needed
	_xp_bar.set_value(xp, true, 0.4)
	_xp_text.text = "%s / %s XP" % [UIKit.fmt_short(xp), UIKit.fmt_short(needed)]


static func level_unlocks(level: int) -> Array:
	return MilestoneCard.level_unlocks(level)


## After the level-up celebration, the Starter Mission reward pop-up (any autospin stops first).
func _starter_popup() -> void:
	if _current is MachineScreen:
		(_current as MachineScreen).auto_left = 0
	await get_tree().create_timer(2.4).timeout
	if GameState.starter_mission_open() and get_tree().get_nodes_in_group("starter_popup").is_empty():
		StarterMissionCard.show_complete(self)


func _on_level_up(level: int) -> void:
	burst_at(_level_label.get_global_rect().get_center())
	_level_label.pivot_offset = _level_label.size / 2.0
	var b := create_tween()
	b.tween_property(_level_label, "scale", Vector2(1.35, 1.35), 0.12)
	b.tween_property(_level_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	LevelUpFx.show_level(self, level, level_unlocks(level))
	if level >= Economy.STARTER_MISSION_LEVEL and GameState.starter_mission_open():
		_starter_popup()
	# a machine opening at this level gets its PLAY card straight away
	if _current is HomeScreen:
		for id in ["play", "library", "customise"]:
			(_current as HomeScreen).refresh(id)


## Level progress and what the next levels unlock.
func _show_levels() -> void:
	if not GameState.is_ready:
		return
	var m := Modal.open(self, "Level %d" % GameState.level, 640)
	var need := Economy.xp_needed(GameState.level)
	var bar := MeterBar.new(22)
	bar.custom_minimum_size = Vector2(580, 22)
	bar.color_a = UIKit.PINK
	bar.color_b = UIKit.CYAN
	bar.max_value = need
	m.content.add_child(bar)
	bar.set_value(GameState.xp, false)
	m.add_text("%s of %s XP to level %d. Every spin earns XP (1 for each 10 coins bet). Each level up pays %s coins or more." % [UIKit.fmt(GameState.xp), UIKit.fmt(need), GameState.level + 1, UIKit.fmt(Economy.level_up_coins(GameState.level + 1))], 22)
	m.content.add_child(UIKit.label("COMING UP", 20, UIKit.TEXT_DIM, 900))
	var shown := 0
	for lv in range(GameState.level + 1, 61):
		var u := level_unlocks(lv)
		if u.is_empty():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var badge := UIKit.label("LV %d" % lv, 24, UIKit.GOLD, 900)
		badge.custom_minimum_size.x = 96
		row.add_child(badge)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		var t := UIKit.label(", ".join(u), 22, UIKit.TEXT, 600)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(t)
		# how far along the way to this milestone, counting every level in between
		var p := MilestoneCard.xp_towards(GameState.level, GameState.xp, lv)
		col.add_child(MilestoneCard.mini_bar(p[0], p[1], "%s XP to go" % UIKit.fmt(int(p[1]) - int(p[0])), UIKit.GOLD))
		row.add_child(col)
		m.content.add_child(row)
		shown += 1
		if shown >= 7:
			break


## Toasts queue up and show one at a time, so the screen never stacks messages.
func show_toast(text: String) -> void:
	if _toast_queue.has(text):
		return
	_toast_queue.append(text)
	if _toast_queue.size() == 1:
		_next_toast()


func _next_toast() -> void:
	if _toast_queue.is_empty():
		return
	var text: String = _toast_queue[0]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.PANEL_HI, 0.96), 999, Color(UIKit.CYAN, 0.7), 2, Color(UIKit.CYAN, 0.3), 14, 16.0))
	p.size_flags_horizontal = SIZE_SHRINK_CENTER
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var l := UIKit.label(text, 24, UIKit.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(560.0, 16.0 * text.length())
	p.add_child(l)
	_toast_layer.add_child(p)
	p.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.7)
	tw.tween_property(p, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void:
		p.queue_free()
		_toast_queue.pop_front()
		_next_toast())


# ---------------------------------------------------------------- coin shop and rewarded ads
# Opens only when the player taps "+" (or chooses an ad when out of coins). Never pops up by itself.

func show_shop() -> void:
	if not GameState.is_ready:
		return
	Sfx.play("click")
	var m := Modal.open(self, "Get coins", 640)
	if Monetization.ads_available():
		var ad := UIKit.panel(UIKit.SLOT, 22, Color(UIKit.CYAN, 0.5), 16.0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_child(Glyph.new("bolt", 44, UIKit.CYAN))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_child(UIKit.label("Watch a short ad", 26, UIKit.TEXT, 900))
		var info := UIKit.label("", 20, UIKit.TEXT_DIM, 600)
		col.add_child(info)
		row.add_child(col)
		var watch := UIKit.button("+" + UIKit.fmt(Economy.ad_reward(GameState.level)), 24, true, UIKit.CYAN)
		watch.custom_minimum_size.x = 150
		row.add_child(watch)
		ad.add_child(row)
		m.content.add_child(ad)
		var sync := func() -> void:
			var left := GameState.ads_left()
			info.text = "%d left today" % left if left > 0 else "Back tomorrow"
			watch.disabled = left <= 0
		sync.call()
		watch.pressed.connect(func() -> void:
			watch.disabled = true
			await watch_ad()
			if is_instance_valid(watch):
				sync.call())
	if Monetization.store_available():
		for p in Monetization.products():
			m.content.add_child(_pack_row(p))
	else:
		m.add_text("Coin packs aren't available right now.", 22)
	m.add_text("Purchases are optional. Coins are virtual: they have no cash value and can't be withdrawn, exchanged or transferred.", 19)
	if Monetization.is_test_mode():
		m.add_text("TEST STORE: no real money is charged in test builds.", 19, UIKit.GOLD)


func _pack_row(p: Dictionary) -> Control:
	var card := UIKit.panel(UIKit.SLOT, 22, Color(UIKit.GOLD, 0.3), 14.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(Glyph.new("coin", 44))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_child(UIKit.label(UIKit.fmt(int(p["coins"])) + " coins", 26, UIKit.TEXT, 900))
	col.add_child(UIKit.label(String(p["name"]), 20, UIKit.TEXT_DIM, 600))
	row.add_child(col)
	var price := UIKit.button(String(p["price"]), 24, true, UIKit.GOLD)
	price.custom_minimum_size.x = 150
	price.pressed.connect(func() -> void:
		price.disabled = true
		await buy_pack(String(p["id"]))
		if is_instance_valid(price):
			price.disabled = false)
	row.add_child(price)
	card.add_child(row)
	return card


func buy_pack(product_id: String) -> bool:
	var r := await Monetization.buy(product_id)
	if not r.get("ok", false):
		if r.get("error") != "cancelled":
			show_toast("The App Store couldn't complete that. You haven't been charged.")
		return false
	var res := await GameState.purchase(String(r["jws"]))
	if res.get("ok", false):
		Monetization.finish(r)
		if int(res.get("reward", 0)) > 0:
			Sfx.play("bigwin")
			burst_at(_coin_icon.get_global_rect().get_center())
			show_toast("+%s coins added. Thank you!" % UIKit.fmt(int(res["reward"])))
		return true
	# Not finished on purpose: iOS sends the purchase again at next launch, so nothing is lost.
	show_toast("Your purchase is safe and will be added when you're back online." if res.get("error") == "network" else "That purchase couldn't be checked. Please contact support.")
	return false


## Plays a rewarded ad (only ever after the player taps) and collects the coins.
func watch_ad() -> bool:
	if GameState.ads_left() <= 0:
		show_toast("That's all the ad rewards for today")
		return false
	var a := await Monetization.show_rewarded_ad()
	if not a.get("completed", false):
		show_toast("Ad closed early, so no reward this time")
		return false
	var res := await GameState.collect_ad_reward()
	if res.get("ok", false):
		Sfx.play("levelup")
		burst_at(_coin_icon.get_global_rect().get_center())
		show_toast("+%s coins" % UIKit.fmt(Economy.ad_reward(GameState.level)))
		return true
	show_toast("Your reward is on its way and will appear shortly")
	return false


# ---------------------------------------------------------------- settings

func _show_settings() -> void:
	if not GameState.is_ready:
		return
	var m := Modal.open(self, "Settings")
	var prof := UIKit.panel(UIKit.SLOT, 20, Color(UIKit.PURPLE, 0.35), 16.0)
	var pv := VBoxContainer.new()
	var name_row := HBoxContainer.new()
	var name_l := UIKit.label(String(GameState.profile.get("name", "Player")), 30, UIKit.TEXT, 900)
	name_l.size_flags_horizontal = SIZE_EXPAND_FILL
	name_row.add_child(name_l)
	var rename := UIKit.button("CHANGE", 20, false, UIKit.CYAN)
	rename.pressed.connect(func() -> void:
		m.close()
		NamePrompt.open(self, false))
	name_row.add_child(rename)
	pv.add_child(name_row)
	var kind := "Guest account" if GameState.online else "Offline test profile"
	pv.add_child(UIKit.label("%s  ·  Level %d" % [kind, GameState.level], 21, UIKit.TEXT_DIM, 600))
	var st: Dictionary = GameState.stats
	pv.add_child(UIKit.label("Spins %s  ·  Biggest win %s  ·  Best %sx" % [UIKit.fmt(int(st.get("spins", 0))), UIKit.fmt(int(st.get("biggest_win", 0))), _x100(int(st.get("best_x100", 0)))], 20, UIKit.TEXT_DIM, 600))
	prof.add_child(pv)
	m.content.add_child(prof)
	var ach := UIKit.button("Achievements  %d / %d" % [GameState.profile.get("achievements", []).size(), Economy.ACHIEVEMENTS.size()], 24, false, UIKit.GOLD)
	ach.pressed.connect(func() -> void:
		m.close()
		_show_achievements())
	m.content.add_child(ach)
	var tour := UIKit.button("Replay the tour", 24, false, UIKit.CYAN)
	tour.pressed.connect(func() -> void:
		m.close()
		GameState.set_setting("tour_machine_done", false) # shown again in the next machine
		if not (_current is HomeScreen):
			show_lobby(false)
		Tutorial.start(self, "lobby"))
	m.content.add_child(tour)
	if OS.is_debug_build():
		var lab := UIKit.button("Sound Lab (test builds)", 24, false, UIKit.CYAN)
		lab.pressed.connect(func() -> void:
			m.close()
			open_sound_lab())
		m.content.add_child(lab)
	m.content.add_child(_toggle_row("Music", "music"))
	m.content.add_child(_toggle_row("Sound effects", "sound"))
	m.content.add_child(_toggle_row("Haptics", "haptics"))
	m.content.add_child(_toggle_row("Reduce motion", "reduce_motion"))
	if GameState.online:
		m.content.add_child(_offers_row(m))
	m.add_text("Spin Central uses virtual coins only. Coins have no cash value, can't be withdrawn, exchanged or transferred, and there are no real-money prizes.", 20)
	var del := UIKit.button("Delete my account", 22, false, UIKit.PINK)
	del.pressed.connect(func() -> void:
		m.close()
		_confirm_delete())
	m.content.add_child(del)
	m.add_text("Version %s (Stage 3 prep)" % ProjectSettings.get_setting("application/config/version"), 18, Color(UIKit.TEXT_DIM, 0.6))


func _x100(v: int) -> String:
	return ("%.2f" % (v / 100.0)).trim_suffix("0").trim_suffix("0").trim_suffix(".")


func _show_achievements() -> void:
	open_page("achievements")


func _confirm_delete() -> void:
	var m := Modal.open(self, "Delete account?")
	m.add_text("This permanently deletes your profile: coins, levels, progress and achievements. It can't be undone.", 24, UIKit.TEXT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var keep := UIKit.button("Keep my account", 24, false, UIKit.CYAN)
	keep.size_flags_horizontal = SIZE_EXPAND_FILL
	keep.pressed.connect(m.close)
	var go := UIKit.button("Delete", 24, true, UIKit.PINK)
	go.size_flags_horizontal = SIZE_EXPAND_FILL
	go.pressed.connect(func() -> void:
		go.disabled = true
		var res := await GameState.delete_account()
		m.close()
		if res.get("ok", false):
			show_lobby()
			show_toast("Account deleted. You're starting fresh.")
		else:
			show_toast("Couldn't delete right now. Please try again."))
	row.add_child(keep)
	row.add_child(go)
	m.content.add_child(row)


## Offers by text: on/off if the phone is linked, otherwise a button to link it.
func _offers_row(m: Modal) -> Control:
	if not GameState.social()["phone_verified"]:
		var link := UIKit.button("Link phone (friend bonuses)", 24, false, UIKit.CYAN)
		link.pressed.connect(func() -> void:
			m.close()
			SocialView.open_phone(self))
		return link
	var row := HBoxContainer.new()
	row.add_child(UIKit.label("Offers by text", 28, UIKit.TEXT, 700))
	row.add_child(UIKit.spacer())
	var on: bool = GameState.social()["marketing"]
	var b := UIKit.button("ON" if on else "OFF", 24, on, UIKit.CYAN)
	b.custom_minimum_size.x = 120
	b.pressed.connect(func() -> void:
		b.disabled = true
		var res := await GameState.set_marketing(not bool(GameState.social()["marketing"]))
		b.disabled = false
		if res.get("ok", false):
			var now: bool = GameState.social()["marketing"]
			b.text = "ON" if now else "OFF"
			show_toast("You'll get occasional offers by text" if now else "Offers by text turned off")
		else:
			show_toast(SocialView.error_text(res)))
	row.add_child(b)
	return row


func _toggle_row(text: String, key: String) -> Control:
	var row := HBoxContainer.new()
	row.add_child(UIKit.label(text, 28, UIKit.TEXT, 700))
	row.add_child(UIKit.spacer())
	var on: bool = GameState.settings.get(key, true)
	var b := UIKit.button("ON" if on else "OFF", 24, on, UIKit.CYAN)
	b.custom_minimum_size.x = 120
	b.pressed.connect(func() -> void:
		var now := not bool(GameState.settings.get(key, true))
		GameState.set_setting(key, now)
		b.text = "ON" if now else "OFF"
		var fresh := UIKit.button(b.text, 24, now, UIKit.CYAN)
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, fresh.get_theme_stylebox(s))
		fresh.free())
	row.add_child(b)
	return row


# ---------------------------------------------------------------- debug harness

## Test-build only. Example:
## godot --path SpinCentral -- --profile=test --fresh --open=volt_grid --spin_at=1.0 --shots=0.8:a.png,4:b.png
var _debug_started := false


## Opens a screen or plays an effect by name, for screenshots (--ui=time:name).
func _debug_ui(what: String) -> void:
	var parts := what.split("/")
	match parts[0]:
		"levelup":
			_on_level_up(int(parts[1]) if parts.size() > 1 else GameState.level + 1)
		"page":
			open_page(parts[1], false)
		"home":
			if _current is HomeScreen:
				(_current as HomeScreen).go_tab(int(parts[1]) if parts[1].is_valid_int() else parts[1], false)
		"tab":
			var tp := _debug_page()
			if tp:
				tp._tab_buttons[int(parts[1])].pressed.emit()
		"banner":
			BannerEditor.open(self)
		"soundlab":
			SoundLab.index = int(parts[1]) if parts.size() > 1 else 0
			open_sound_lab(false)
		"badge":
			ProfilePage.show_badge(self, parts[1])
		"scroll":
			var sp := _debug_page()
			if sp:
				sp._scroll.scroll_vertical = int(parts[1])
		"give", "spins", "tokens", "lastspinoff":
			# offline test profiles only: give badges / machine spins / tokens so screens have content
			if GameState.online or not "_profile" in GameState.backend:
				return
			var p: Dictionary = GameState.backend._profile
			match parts[0]:
				"give":
					for a in parts[1].split(","):
						if not p["achievements"].has(a):
							p["achievements"].append(a)
				"spins":
					Economy.mastery_record(p, parts[1])
					if typeof(p["machines"].get(parts[1])) != TYPE_DICTIONARY:
						p["machines"][parts[1]] = {}
					p["machines"][parts[1]]["spins"] = int(parts[2])
					var rec: Dictionary = p["mastery"][parts[1]]
					rec["features"] = int(parts[2]) / 120
					rec["big"] = int(parts[2]) / 400
					rec["won"] = int(parts[2]) * 900
				"tokens":
					p["tokens"][parts[1]] = int(parts[2])
				"lastspinoff":
					p["last_spinoff"] = {"week": Economy.week_of(GameState.now()) - 1, "club": p["club"]["id"], "points": int(parts[1]), "claimed": false}
			await GameState.social_call("friends")
		"act":
			# --ui=1:act/club_join/cid=botclub2
			var args := {}
			for kv in parts.slice(2):
				var pair: PackedStringArray = kv.split("=")
				args[pair[0]] = true if pair[1] == "true" else (false if pair[1] == "false" else pair[1])
			await GameState.social_call(parts[1], args)
		_:
			push_warning("unknown --ui " + what)


func _run_debug_args() -> void:
	if not OS.is_debug_build() or _debug_started:
		return
	_debug_started = true
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.is_empty():
		return
	var t0 := Time.get_ticks_msec()
	if args.has("bench_draw"): # --bench_draw times each symbol's drawing (prints to the log)
		var bench: Control = load("res://tools/draw_bench.gd").new()
		bench.size = Vector2(300, 300)
		bench.modulate.a = 0.0
		add_child(bench)
	if args.has("quit_after"): # --quit_after=16 closes the game after that many seconds
		get_tree().create_timer(float(args["quit_after"])).timeout.connect(get_tree().quit)
	if args.has("overload") and GameState.backend is LocalBackend:
		var bet: int = VoltMath.BETS[GameState.bet_index_for(VoltMath.MACHINE_ID, 1)]
		(GameState.backend as LocalBackend).debug_start_overload(bet)
		await GameState._call("profile", {}, true)
	if args.has("end_week") and GameState.backend is LocalBackend: # --end_week=4000: last week's rewards wait
		(GameState.backend as LocalBackend).debug_end_week(int(args["end_week"]))
		await GameState._call("profile", {}, true)
	if args.has("level") and GameState.backend is LocalBackend: # --level=12 --coins=500000
		(GameState.backend as LocalBackend).debug_set(int(args["level"]), int(args.get("coins", "0")))
		await GameState._call("profile", {}, true)
		if _current is HomeScreen:
			show_lobby(false)
			await get_tree().process_frame
	if args.has("open"):
		open_machine(args["open"], false)
		await get_tree().process_frame
	if args.has("tour"): # --tour=first|machine|lobby starts that part of the tour on whatever is open
		Tutorial.start(self, String(args["tour"]))
	if args.has("magma") and _current is MagmaScreen: # --magma=lock|fuse|wheel|wheel_lock|gold|jackpot|tease|big|lines: the first spin shows it
		(_current as MagmaScreen).debug_seed = _find_magma_seed(args["magma"], (_current as MagmaScreen).current_bet())
		(_current as MagmaScreen).debug_auto_wheel = true
	if args.has("force_grid") and _current is VoltGridScreen:
		var g := []
		for s in args["force_grid"].split(","):
			g.append(int(s))
		(_current as VoltGridScreen).debug_forced_grid = g
	var events := []
	if args.has("spin_at"):
		for s in args["spin_at"].split(","):
			events.append([float(s), "spin", ""])
	if args.has("rules_at"):
		for rr in args["rules_at"].split(";"): # --rules_at=2.0;4.0:2 (time, optional guide tab)
			var rp: PackedStringArray = rr.split(":")
			events.append([float(rp[0]), "rules", rp[1] if rp.size() > 1 else "0"])
	if args.has("settings_at"):
		events.append([float(args["settings_at"]), "settings", ""])
	if args.has("achievements_at"):
		events.append([float(args["achievements_at"]), "achievements", ""])
	if args.has("claim_daily_at"):
		events.append([float(args["claim_daily_at"]), "claim_daily", ""])
	for k in ["invite", "redeem", "phone"]:
		if args.has(k + "_at"):
			events.append([float(args[k + "_at"]), k, ""])
	if args.has("press"): # --press=3.0:SEND CODE;5.0:LINK PHONE presses visible buttons by label
		for pp in args["press"].split(";"):
			var bp2: PackedStringArray = pp.split(":", true, 1)
			events.append([float(bp2[0]), "press", bp2[1]])
	if args.has("type"): # --type=4.0:07700900123 types into the focused/first text box
		for tt in args["type"].split(";"):
			var tp: PackedStringArray = tt.split(":", true, 1)
			events.append([float(tp[0]), "type", tp[1]])
	if args.has("leaderboard_at"):
		events.append([float(args["leaderboard_at"]), "leaderboard", ""])
	if args.has("starter_at"): # --starter_at=2.0 shows the Starter Mission reward pop-up
		events.append([float(args["starter_at"]), "starter", ""])
	if args.has("tour_tap"): # --tour_tap=3.0;4.0 clicks the middle of whatever the tour has lit up
		for tt in args["tour_tap"].split(";"):
			events.append([float(tt), "tour_tap", ""])
	for k in ["style", "levels", "name", "claim_week", "join_board"]:
		if args.has(k + "_at"):
			events.append([float(args[k + "_at"]), k, ""])
	if args.has("scroll_at"): # --scroll_at=2.0:900
		var sp: PackedStringArray = args["scroll_at"].split(":", true, 1)
		events.append([float(sp[0]), "scroll", sp[1]])
	if args.has("equip"): # --equip=2.0:violet buys (if needed) and wears a machine style on this machine
		var ep: PackedStringArray = args["equip"].split(":", true, 1)
		events.append([float(ep[0]), "equip", ep[1]])
	if args.has("shop_at"):
		events.append([float(args["shop_at"]), "shop", ""])
	if args.has("buy_at"): # --buy_at=4.0:sc.coins.140k
		var bp: PackedStringArray = args["buy_at"].split(":", true, 1)
		events.append([float(bp[0]), "buy", bp[1]])
	if args.has("ad_at"):
		Monetization.debug_auto_close = true
		events.append([float(args["ad_at"]), "ad", ""])
	if args.has("tapspam"): # --tapspam=5:40 taps the spin button and the board all through that window
		var tsp: PackedStringArray = args["tapspam"].split(":")
		var tt0 := float(tsp[0])
		while tt0 < float(tsp[1]):
			events.append([tt0, "tap", "spin" if int(round(tt0 / 0.15)) % 2 == 0 else "board"])
			tt0 += 0.15
	if args.has("frametime"): # --frametime=3:8:idle,10:16:spin  records frame times over each window
		for ftw in args["frametime"].split(","):
			var fp: PackedStringArray = ftw.split(":")
			_measure_frames(float(fp[0]), float(fp[1]), fp[2] if fp.size() > 2 else "window", t0)
	if args.has("ui"): # --ui=2.0:levelup;4.0:profile opens a screen or plays an effect (see _debug_ui)
		for up in args["ui"].split(";"):
			var upp: PackedStringArray = up.split(":", true, 1)
			events.append([float(upp[0]), "ui", upp[1]])
	if args.has("shots"):
		for s in args["shots"].split(","):
			var parts: PackedStringArray = s.split(":", true, 1)
			events.append([float(parts[0]), "shot", parts[1]])
	events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e in events:
		while (Time.get_ticks_msec() - t0) / 1000.0 < e[0]:
			await get_tree().process_frame
		match e[1]:
			"spin":
				if _current is MachineScreen:
					(_current as MachineScreen).spin()
			"rules":
				if _current is MachineScreen:
					for m in find_children("*", "Modal", true, false):
						m.queue_free()
					(_current as MachineScreen)._show_rules(int(e[2]))
			"settings":
				_show_settings()
			"achievements":
				_show_achievements()
			"claim_daily":
				await GameState.claim_daily()
				burst_at(size / 2.0)
			"invite":
				SocialView.open_invite(self)
			"redeem":
				SocialView.open_redeem(self)
			"phone":
				SocialView.open_phone(self, Callable(), "", true)
			"starter":
				StarterMissionCard.show_complete(self)
			"tour_tap":
				for tn in find_children("*", "Tutorial", true, false):
					var at: Vector2 = (tn as Tutorial).hole_center()
					for down in [true, false]:
						var me := InputEventMouseButton.new()
						me.button_index = MOUSE_BUTTON_LEFT
						me.pressed = down
						me.position = at
						me.global_position = at
						get_viewport().push_input(me, true)
			"press":
				for btn in find_children("*", "Button", true, false):
					if (btn as Button).is_visible_in_tree() and (btn as Button).text == String(e[2]).replace("_", " ") and not (btn as Button).disabled:
						(btn as Button).pressed.emit()
						break
			"type":
				if e[2] == "@refcode": # the code from an invite copied earlier (two-player tests)
					var rm := RegEx.create_from_string("code ([A-Z2-9]{6})").search(DisplayServer.clipboard_get())
					e[2] = rm.get_string(1) if rm else ""
				var edits := find_children("*", "LineEdit", true, false)
				for le in edits:
					if (le as LineEdit).visible and (le as LineEdit).editable and (le as LineEdit).text == "":
						(le as LineEdit).text = e[2]
						(le as LineEdit).text_changed.emit(e[2])
						break
			"leaderboard":
				LeaderboardView.open(self)
			"style":
				StyleShop.open(self, _current_machine(), func(id: String) -> void:
					if _current is MachineScreen:
						(_current as MachineScreen)._on_style(id))
			"levels":
				_show_levels()
			"ui":
				_debug_ui(String(e[2]))
			"name":
				NamePrompt.open(self, true)
			"claim_week":
				LeaderboardView.open_claim(self)
			"join_board":
				await GameState.join_board(_current_machine())
				if _current is MachineScreen:
					(_current as MachineScreen)._update_board_bar(true)
			"scroll":
				var sc := _current.find_children("*", "ScrollContainer", true, false)
				if not sc.is_empty():
					(sc[0] as ScrollContainer).scroll_vertical = int(e[2])
			"tap":
				var target: Control = _current.get("spin_btn") if e[2] == "spin" else _current.get("board")
				if target == null:
					continue
				var at := get_viewport().get_screen_transform() * target.get_global_rect().get_center()
				for down in [true, false]:
					var mb := InputEventMouseButton.new()
					mb.button_index = MOUSE_BUTTON_LEFT
					mb.pressed = down
					mb.position = at
					mb.global_position = mb.position
					Input.parse_input_event(mb)
				print("tap ", e[2], " busy=", _current.get("busy"))
			"equip":
				await GameState.buy_cosmetic(String(e[2]))
				var er := await GameState.equip_cosmetic(_current_machine(), String(e[2]))
				print("equip ", e[2], " ", er.get("ok", false), " ", er.get("error", ""))
				if _current is MachineScreen:
					(_current as MachineScreen)._on_style(String(e[2]))
			"shop":
				show_shop()
			"buy":
				buy_pack(e[2])
			"ad":
				watch_ad()
			"shot":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(e[2])
				print("screenshot: ", e[2])
	if args.has("quit"):
		get_tree().quit()


## Debug: average and slow frames over a time window (run with --disable-vsync to see real cost).
func _measure_frames(from_s: float, to_s: float, label: String, t0: int) -> void:
	while (Time.get_ticks_msec() - t0) / 1000.0 < from_s:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		OS.low_processor_usage_mode_sleep_usec = 0 # headless otherwise sleeps ~7 ms every frame
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var ms := PackedFloat64Array()
	var cpu := 0.0
	var gpu := 0.0
	var proc := 0.0
	var last := Time.get_ticks_usec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < to_s:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var n := maxf(1.0, ms.size())
	ms.sort()
	var avg := 0.0
	for v in ms:
		avg += v / n
	print("FRAMES %s: n=%d avg=%.2fms p95=%.2fms max=%.2fms | render cpu=%.2fms gpu=%.2fms scripts~%.2fms draw_calls=%d objects=%d" % [label, ms.size(), avg, ms[int(ms.size() * 0.95)], ms[-1], cpu / n, gpu / n, proc / n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_COUNT)])


## Debug: the Page in view (a home screen page, or a full-screen one).
func _debug_page() -> Page:
	if _current is Page:
		return _current as Page
	if _current is HomeScreen:
		var hp := (_current as HomeScreen).page((_current as HomeScreen).pager.index)
		if hp is Page:
			return hp as Page
		if hp is SocialTab:
			return (hp as SocialTab)._page
	return null


func _current_machine() -> String:
	return MagmaMath.MACHINE_ID if _current is MagmaScreen else VoltMath.MACHINE_ID


## Debug: a Magma Vaults seed that shows the asked-for feature at this bet.
func _find_magma_seed(kind: String, bet: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for k in 2000000:
		var sd := rng.randi_range(1, 2147483646)
		var r := MagmaMath.spin(bet, sd)
		var wheel: Dictionary = r["wheel"]
		var wk := String(wheel.get("kind", ""))
		var ok := false
		match kind:
			"lock": # a natural Vault Lock with a few respins
				ok = r["triggered"] and wheel.is_empty() and (r["lock"]["frames"] as Array).size() >= 4
			"fuse":
				if r["triggered"] and wheel.is_empty():
					for fr in r["lock"]["frames"]:
						ok = ok or not (fr["fusions"] as Array).is_empty()
			"wheel":
				ok = not wheel.is_empty()
			"wheel_coins":
				ok = wk == "coins"
			"wheel_lock":
				ok = wk == "lock" and r["triggered"] and not (r["lock"]["added"] as Array).is_empty()
			"wheel_jackpot":
				ok = wk == "jackpot"
			"gold":
				ok = wk == "gold" and not (r["lock"]["goldened"] as Array).is_empty()
			"jackpot":
				ok = r["triggered"] and not (r["lock"]["jackpots"] as Array).is_empty()
			"tease":
				ok = MagmaMath.count_vaults(r["tiers"]) == 5
			"big":
				ok = int(r["total_win"]) >= bet * 40
			"lines":
				ok = not r["triggered"] and wheel.is_empty() and (r["lines"] as Array).size() >= 2
		if ok:
			return sd
	return 0
