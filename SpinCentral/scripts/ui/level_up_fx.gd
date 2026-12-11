class_name LevelUpFx
extends Control
## A short level-up celebration over whatever screen is open: a medallion with the new level
## pops in over turning light rays and a ring of light, "LEVEL UP" in gold lettering above it,
## and anything the level unlocks underneath. It never blocks play: taps pass through, and it
## fades on its own after a couple of seconds. Several levels at once just count the number up.

const SHOW_TIME := 2.6

static var _live: LevelUpFx

var level := 1
var _t := 0.0
var _pop := 0.0 ## medallion scale, animated
var _ring := 0.0 ## 0..1 ring of light growing outwards
var _title: WinText
var _unlock: Label
var _burst: Burst
var _closing := false


static func is_showing() -> bool:
	return is_instance_valid(_live)


## Shows the celebration on `host`, or updates the one already showing.
static func show_level(host: Control, new_level: int, unlocks: Array) -> void:
	if is_instance_valid(_live) and not _live._closing:
		_live._bump(new_level, unlocks)
		return
	var fx := LevelUpFx.new()
	fx.level = new_level
	host.add_child(fx)
	fx._bump(new_level, unlocks)
	_live = fx


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_burst = Burst.new()
	_burst.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_burst.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_burst)
	_title = WinText.new(70, "gold")
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_title)
	_unlock = UIKit.label("", 26, UIKit.TEXT, 800, HORIZONTAL_ALIGNMENT_CENTER)
	_unlock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_unlock.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_unlock.add_theme_constant_override("outline_size", 8)
	add_child(_unlock)


func _center() -> Vector2:
	return Vector2(size.x / 2.0, size.y * 0.36)


func _bump(new_level: int, unlocks: Array) -> void:
	level = new_level
	_t = 0.0
	_ring = 0.0
	_pop = 0.0
	if not is_node_ready():
		await ready
	await get_tree().process_frame
	_title.set_text("LEVEL UP!", true)
	_title.punch(1.2)
	var coins := "+%s coins" % UIKit.fmt(Economy.level_up_coins(new_level))
	_unlock.text = coins + ("\nUnlocked: " + ", ".join(unlocks) if not unlocks.is_empty() else "")
	_layout()
	var tw := create_tween()
	tw.tween_property(self, "_pop", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	create_tween().tween_property(self, "_ring", 1.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_burst.emit(_center(), 60, [UIKit.GOLD, UIKit.CYAN, UIKit.PINK, Color.WHITE], 900.0)
	Sfx.play("levelup")
	GameState.haptic(40, 0.8)


func _layout() -> void:
	var c := _center()
	_title.size = _title.get_combined_minimum_size()
	_title.position = Vector2(c.x - _title.size.x / 2.0, c.y - 205.0)
	_unlock.custom_minimum_size.x = minf(600.0, size.x - 60.0)
	_unlock.size = Vector2(_unlock.custom_minimum_size.x, 0)
	_unlock.position = Vector2(c.x - _unlock.size.x / 2.0, c.y + 112.0)


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.05 and _t < 0.1:
		_layout()
	if not _closing and _t > SHOW_TIME:
		_closing = true
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.35)
		tw.tween_callback(queue_free)
	queue_redraw()


func _draw() -> void:
	var c := _center()
	var k := _pop
	# a soft dark halo so the celebration reads over any screen
	var fade := clampf(_t / 0.25, 0.0, 1.0)
	for i in 4:
		UIKit.disc(self, c + Vector2(0, 20), (340.0 - i * 55.0), Color(0.01, 0.015, 0.03, 0.2 * fade))
	if _unlock.text != "":
		var ur := Rect2(_unlock.position, _unlock.size).grow_individual(18, 10, 18, 10)
		var tw0 := UIKit.font(800).get_string_size(_unlock.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		if tw0 < ur.size.x - 36.0:
			ur = Rect2(ur.get_center().x - tw0 / 2.0 - 22.0, ur.position.y, tw0 + 44.0, ur.size.y)
		UIKit.draw_box(self, ur, Color(UIKit.PANEL_HI, 0.92 * fade), 999, Color(UIKit.GOLD, 0.7 * fade), 2, Color(UIKit.GOLD, 0.25 * fade), 14)
	# turning rays of light behind the medallion
	var rays := 14
	var spin := _t * 0.6
	for i in rays:
		var a0 := spin + TAU * i / rays
		var a1 := a0 + TAU / rays * 0.45
		var r := 260.0 * k
		UIKit.poly(self, PackedVector2Array([c, c + Vector2.from_angle(a0) * r, c + Vector2.from_angle(a1) * r]), Color(UIKit.GOLD, 0.13))
	# ring of light growing outwards
	if _ring < 1.0:
		draw_arc(c, 40.0 + 260.0 * _ring, 0.0, TAU, 64, Color(UIKit.GOLD.lerp(Color.WHITE, 0.4), 0.8 * (1.0 - _ring)), 10.0 * (1.0 - _ring) + 2.0, true)
	if k <= 0.01:
		return
	# the medallion: a faceted badge with the new level number
	var r := 96.0 * k
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(c + Vector2.from_angle(TAU * i / 8.0 + PI / 8.0) * r)
	UIKit.disc(self, c, r * 1.18, Color(UIKit.GOLD, 0.18))
	UIKit.poly(self, pts, UIKit.GOLD.darkened(0.45))
	var inner := PackedVector2Array()
	for i in 8:
		inner.append(c + Vector2.from_angle(TAU * i / 8.0 + PI / 8.0) * r * 0.86)
	var cols := PackedColorArray()
	for i in 8:
		var up := 0.5 - 0.5 * sin(TAU * i / 8.0 + PI / 8.0)
		cols.append(UIKit.GOLD.lerp(Color(1.0, 0.95, 0.7), up * 0.8))
	UIKit.poly_colors(self, inner, cols)
	pts.append(pts[0])
	draw_polyline(pts, Color(1, 0.96, 0.8), 4.0, true)
	# a glint sweeping across the badge
	var g := fmod(_t * 0.7, 1.6) - 0.3
	if g > 0.0 and g < 1.0:
		var gx := c.x - r + 2.0 * r * g
		UIKit.poly(self, PackedVector2Array([Vector2(gx - 14, c.y - r * 0.7), Vector2(gx + 6, c.y - r * 0.7), Vector2(gx - 6, c.y + r * 0.7), Vector2(gx - 26, c.y + r * 0.7)]), Color(1, 1, 1, 0.35))
	var font := UIKit.font(900)
	var s := str(level)
	var fs := int((76 if s.length() < 3 else 58) * k)
	var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var base := Vector2(c.x - tw.x / 2.0, c.y + fs * 0.35)
	draw_string(font, base + Vector2(0, 4), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.35, 0.18, 0.0, 0.7))
	draw_string(font, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.3, 0.14, 0.0))
	var lf := int(20 * k)
	var lw := font.get_string_size("LEVEL", HORIZONTAL_ALIGNMENT_LEFT, -1, lf)
	draw_string(font, Vector2(c.x - lw.x / 2.0, c.y - r * 0.42), "LEVEL", HORIZONTAL_ALIGNMENT_LEFT, -1, lf, Color(0.35, 0.18, 0.0, 0.85))
