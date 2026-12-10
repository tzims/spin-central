class_name MilestoneCard
extends PanelContainer
## "Next milestone" card for the lobby: the next level that unlocks something (a bet, a style,
## a machine), with a bar filling up across every level in between. Updates as XP comes in.
## The static helpers are shared with the level-up toast, the levels modal and locked machines.

var _title: Label
var _what: Label
var _bar: MeterBar
var _left: Label


## What reaching a level unlocks: bigger bets, machine styles and machines.
static func level_unlocks(level: int) -> Array:
	var out := []
	if level <= 1:
		return out
	for i in VoltMath.BETS.size():
		if VoltMath.BET_UNLOCK_LEVEL[i] == level:
			out.append("%s bet (mastery %d)" % [UIKit.fmt_short(VoltMath.BETS[i]), VoltMath.BET_MASTERY[i]])
	for c in Economy.COSMETICS:
		if int(c["level"]) == level:
			out.append("%s style" % c["name"])
	for m in Machines.LIST:
		if int(m["unlock_level"]) == level:
			out.append(("%s machine" % m["name"]) if m["playable"] else "A new machine (coming soon)")
	if level == Economy.CLUB_LEVEL:
		out.append("Clubs and the weekly Club Spinoff")
	for list in [[Economy.BANNERS, "banner"], [Economy.FRAMES, "frame"], [Economy.TITLES, "title"]]:
		for b in list[0]:
			if int(b.get("level", 1)) == level and level > 1 and not b.has("achievement") and not b.has("club_rank") and not b.has("mastery"):
				out.append("%s %s" % [b["name"], list[1]])
	return out


## The next level above `level` that unlocks something (0 if none within reach).
static func next_level(level: int) -> int:
	for lv in range(level + 1, level + 60):
		if not level_unlocks(lv).is_empty():
			return lv
	return 0


## XP progress from the start of the current level to reaching `target`: [done, total].
static func xp_towards(level: int, xp: int, target: int) -> Array:
	var total := 0
	for lv in range(level, maxi(target, level + 1)):
		total += Economy.xp_needed(lv)
	return [mini(xp, total), total]


## A small bar with a caption, for machine cards and the like.
static func mini_bar(done: float, total: float, caption: String, col: Color) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var bar := MeterBar.new(12)
	bar.color_a = Color(col, 0.7)
	bar.color_b = col
	bar.max_value = maxf(total, 1.0)
	bar.value = done
	v.add_child(bar)
	v.add_child(UIKit.label(caption, 17, UIKit.TEXT_DIM, 800))
	return v


func _ready() -> void:
	add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.PANEL, 0.8), 28, Color(UIKit.GOLD, 0.45), 2, Color(UIKit.GOLD, 0.1), 12, 24.0))
	size_flags_horizontal = SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var top := HBoxContainer.new()
	top.add_child(UIKit.label("NEXT MILESTONE", 24, UIKit.TEXT_DIM, 900))
	top.add_child(UIKit.spacer())
	_title = UIKit.label("", 26, UIKit.GOLD, 900)
	top.add_child(_title)
	v.add_child(top)
	_what = UIKit.label("", 26, UIKit.TEXT, 700)
	_what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_what)
	_bar = MeterBar.new(20)
	_bar.color_a = UIKit.PINK
	_bar.color_b = UIKit.GOLD
	v.add_child(_bar)
	_left = UIKit.label("", 19, UIKit.TEXT_DIM, 700)
	v.add_child(_left)
	_refresh(false)
	GameState.xp_changed.connect(_on_xp)


func _on_xp(_level: int, _xp: int, _needed: int) -> void:
	_refresh(true)


func _refresh(animate: bool) -> void:
	var target := next_level(GameState.level)
	visible = target > 0
	if target == 0:
		return
	var p := xp_towards(GameState.level, GameState.xp, target)
	_title.text = "LV %d" % target
	_what.text = ", ".join(level_unlocks(target))
	_bar.max_value = maxf(float(p[1]), 1.0)
	_bar.set_value(float(p[0]), animate, 0.5)
	var lv_word := "level" if target - GameState.level == 1 else "levels"
	_left.text = "%s XP to go  ·  %d %s away" % [UIKit.fmt(int(p[1]) - int(p[0])), target - GameState.level, lv_word]
