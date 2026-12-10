class_name MagmaGuide
extends RefCounted
## Magma Vaults game guide: ways wins, the Lava Wild, Vaults, Eruption, Vault Lock and pays.

const TABS := ["Wins", "Wild", "Vaults", "Eruption", "Lock", "Pays"]

# Symbol ids for readable example grids (listed row by row, 5 across, 4 down).
const F := 0 # fire rune
const S := 1 # stone rune
const M := 2 # steam rune
const A := 3 # ash rune
const P := 4 # pickaxe
const L := 5 # lantern
const C := 6 # mine cart
const E := 7 # Ember
const W := 8 # Lava Wild
# Vaults: [9, tier, prize x bet]
const V1 := [9, 1, 2]
const V1B := [9, 1, 3]
const V2 := [9, 2, 5]
const V3 := [9, 3, 20]
const V4 := [9, 4, 95]


static func open(host: Node, bet: int, tab: int = 0) -> void:
	var m := Modal.open(host, "How to play", 680)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	m.content.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(620, 1020)
	m.content.add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 18)
	scroll.add_child(page)
	var buttons: Array[Button] = []
	var show := func(i: int) -> void:
		for ch in page.get_children():
			ch.queue_free()
		scroll.scroll_vertical = 0
		for k in buttons.size():
			_style_tab(buttons[k], k == i)
		match i:
			0: _page_wins(page, bet)
			1: _page_wild(page, bet)
			2: _page_vaults(page, bet)
			3: _page_eruption(page, bet)
			4: _page_lock(page, bet)
			5: _page_pays(page, bet)
	for i in TABS.size():
		var b := Button.new()
		b.text = TABS[i]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 60
		b.add_theme_font_override("font", UIKit.font(800))
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			show.call(i))
		tabs.add_child(b)
		buttons.append(b)
	show.call(tab)


static func _style_tab(b: Button, on: bool) -> void:
	var s := UIKit.box(MagmaArt.LAVA if on else Color(1, 1, 1, 0.05), 999, Color(1, 1, 1, 0.0 if on else 0.14), 2)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE if on else UIKit.TEXT_DIM)


static func _text(page: Control, t: String, size: int = 25, col: Color = UIKit.TEXT_DIM, weight: int = 500) -> Label:
	var l := UIKit.label(t, size, col, weight)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 600
	page.add_child(l)
	return l


static func _heading(page: Control, t: String, col: Color = UIKit.TEXT) -> void:
	page.add_child(UIKit.label(t, 32, col, 800))


static func _example(page: Control, bet: int, grid: Array, lit: Array, caption: String, banner: String = "", lava: Array = []) -> void:
	var d := GuideGrid.new()
	d.grid = grid
	d.lit = lit
	d.bet = bet
	d.banner = banner
	d.lava = lava
	d.custom_minimum_size = Vector2(600, 400 + (76 if banner != "" else 0))
	page.add_child(d)
	var cap := UIKit.label("✓  " + caption, 23, UIKit.MINT, 700, HORIZONTAL_ALIGNMENT_CENTER)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.custom_minimum_size.x = 600
	page.add_child(cap)


# ---------------------------------------------------------------- pages

static func _page_wins(page: Control, bet: int) -> void:
	_heading(page, "1,024 ways to win")
	_text(page, "No paylines. A symbol wins when it lands on 3 or more reels in a row, starting from the left. It can be anywhere on each reel: top, middle or bottom.")
	_example(page, bet, [E, F, S, P, A, M, E, L, C, F, A, P, E, S, M, S, C, E, A, L], [0, 6, 12, 17], "Ember on reels 1, 2 and 3 (two on reel 3) = a win, 2 ways")
	_text(page, "Two of a symbol on one reel doubles the ways it can win; two on two reels makes four ways. Every way pays.", 23, UIKit.TEXT)
	_text(page, "Ember the flame spirit pays the most, then the mine cart, lantern and pickaxe, then the four rune stones.", 22)


static func _page_wild(page: Control, bet: int) -> void:
	_heading(page, "The Lava Wild", MagmaArt.ORANGE)
	_text(page, "The Lava Wild lands on reels 2 to 5 and stands in for every symbol except Vaults, so it can carry a win across the reels.")
	_example(page, bet, [C, W, F, P, S, A, M, C, L, M, S, P, S, A, F, F, A, L, E, P], [0, 1, 7], "Mine cart + Lava Wild + mine cart = a win")


static func _page_vaults(page: Control, bet: int) -> void:
	_heading(page, "Vaults hold prizes", UIKit.GOLD)
	_text(page, "Every Vault shows the coins inside it at your bet. Vaults come in four tiers:")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for t in [1, 2, 3, 4]:
		var v := VBoxContainer.new()
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(140, 150)
		var tier: int = t
		var x: int = [0, 2, 6, 20, 95][t]
		icon.draw.connect(func() -> void: MagmaArt.draw_symbol(icon, MagmaMath.VAULT, Vector2(70, 72), 56.0, 0.0, false, 0.0, tier, MagmaArt.prize_text(x, bet)))
		v.add_child(icon)
		v.add_child(UIKit.label(MagmaMath.TIER_NAMES[t], 24, MagmaArt.tier_color(t), 900, HORIZONTAL_ALIGNMENT_CENTER))
		row.add_child(v)
	page.add_child(row)
	_text(page, "Stone Vaults hold 1 to 3x your bet, Iron 3 to 8x and Gold 10 to 25x. A Crown Vault is made by fusing three Gold Vaults and holds a jackpot as well.", 23, UIKit.TEXT)
	_text(page, "Vaults only open in the two features: Eruption and Vault Lock.", 23, UIKit.GOLD, 700)


static func _page_eruption(page: Control, bet: int) -> void:
	_heading(page, "Eruption", MagmaArt.ORANGE)
	_text(page, "With no warning, the volcano can erupt on any spin. Lava pours down 1 to 3 reels.")
	_example(page, bet, [S, V1, F, A, M, P, C, F, V2, L, V1, S, M, E, A, F, A, V1B, C, S], [1, 8, 10, 17], "Every Vault on screen cracks open and pays", "ERUPTION!", [2])
	_text(page, "Vaults the lava touches go up a tier (Stone to Iron, Iron to Gold), and some empty spaces in its path turn into new Stone Vaults. Then every Vault on the screen pays its prize.", 24, UIKit.TEXT)


static func _page_lock(page: Control, bet: int) -> void:
	_heading(page, "Vault Lock", UIKit.GOLD)
	_text(page, "Land 6 or more Vaults anywhere in one spin. They lock in place and everything else clears for 3 respins.")
	_example(page, bet, [V1, F, V2, A, V1, M, V1, F, S, L, C, V1B, A, V3, F, S, A, P, C, E], [0, 2, 4, 6, 11, 13], "6 Vaults = VAULT LOCK", "VAULT LOCK!")
	_text(page, "Each respin, new Vaults can land in the empty spaces. Every new Vault resets the respins to 3.", 24, UIKit.TEXT)
	_heading(page, "Fuse for bigger prizes", MagmaArt.ORANGE)
	_text(page, "Three Vaults of the same tier in a line, across or down, melt into one Vault of the next tier. It holds all three prizes plus half again, and frees two spaces for more Vaults.", 24, UIKit.TEXT)
	_text(page, "Three Gold Vaults fuse into a Crown Vault with a jackpot: MINI 10x, MINOR 25x or MAJOR 100x your bet.", 24, UIKit.GOLD, 700)
	_heading(page, "Magma Surge and the Grand", MagmaArt.ORANGE)
	_text(page, "Sometimes a Magma Surge pours down a reel during respins and upgrades every Vault on it. Fill all 20 spaces to win the GRAND: 1,000x your bet.", 24, UIKit.TEXT)
	_text(page, "When the respins run out, every Vault pays.", 23)
	_text(page, "Tip: when 4 or 5 Vaults are already showing, the last reels slow down and glow. Will the sixth land?", 23, UIKit.GOLD, 700)


static func _page_pays(page: Control, bet: int) -> void:
	_heading(page, "Pays at your bet of %s" % UIKit.fmt(bet))
	_text(page, "Coins for each way, by how many reels in a row from the left.", 22)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	for h in ["", "3", "4", "5"]:
		grid.add_child(UIKit.label(h, 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_RIGHT))
	for s in range(MagmaMath.PAYING.size() - 1, -1, -1):
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(64, 64)
		icon.draw.connect(func() -> void: MagmaArt.draw_symbol(icon, s, Vector2(32, 32), 26.0))
		grid.add_child(icon)
		for n in [3, 4, 5]:
			var l := UIKit.label(UIKit.fmt_short(int(round(bet * MagmaMath.pay_for(s, n)))), 24, UIKit.TEXT, 800, HORIZONTAL_ALIGNMENT_RIGHT)
			l.custom_minimum_size.x = 120
			grid.add_child(l)
	page.add_child(grid)
	_heading(page, "Jackpots", UIKit.GOLD)
	for j in MagmaMath.JACKPOTS:
		_text(page, "%s  ·  %s coins" % [j[0], UIKit.fmt(int(j[1]) * bet)], 24, UIKit.TEXT, 700)
	_text(page, "GRAND  ·  %s coins (fill all 20 spaces in Vault Lock)" % UIKit.fmt(MagmaMath.GRAND_X * bet), 24, UIKit.GOLD, 800)
	_text(page, "Any single spin pays at most %sx the bet. Outcomes are random. Coins are virtual, have no cash value and can't be withdrawn." % UIKit.fmt(MagmaMath.MAX_WIN_X), 20)


## Small illustrated 5x4 grid for the guide. Entries: a symbol id, or [9, tier, prize x] for a Vault.
class GuideGrid:
	extends Control
	var grid: Array = []
	var lit: Array = []
	var bet := 100
	var banner := ""
	var lava: Array = []
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _cell(i: int) -> Rect2:
		var gap := 8.0
		var w := (size.x - gap * 4.0) / 5.0
		var h := (size.y - (76.0 if banner != "" else 0.0) - gap * 3.0) / 4.0
		return Rect2(Vector2((i % 5) * (w + gap), (i / 5) * (h + gap)), Vector2(w, h))

	func _draw() -> void:
		for i in grid.size():
			var r := _cell(i)
			var on := lit.has(i)
			draw_style_box(UIKit.box(Color(UIKit.MINT, 0.14) if on else Color(0.05, 0.025, 0.02, 0.8), 14, Color(UIKit.MINT, 0.9) if on else Color(1, 1, 1, 0.06), 3 if on else 1), r)
		for c in lava:
			var top := _cell(c).position
			var bottom := _cell(c + 15).end
			var a := 0.3 + 0.15 * sin(_t * 4.0)
			draw_style_box(UIKit.box(Color(MagmaArt.LAVA, a), 14, Color(MagmaArt.LAVA_HOT, 0.8), 3), Rect2(top, bottom - top))
		for i in grid.size():
			var r := _cell(i)
			var on := lit.has(i)
			var e: Variant = grid[i]
			var rad := minf(r.size.x * 0.44, r.size.y * 0.4)
			if typeof(e) == TYPE_ARRAY:
				MagmaArt.draw_symbol(self, 9, r.get_center(), rad, 1.0 if on else 0.0, false, _t, e[1], MagmaArt.prize_text(e[2], bet))
			else:
				MagmaArt.draw_symbol(self, e, r.get_center(), rad, 1.0 if on else 0.0, false, _t)
			if not on:
				draw_style_box(UIKit.box(Color(0.05, 0.03, 0.02, 0.55), 14), r)
		if banner != "":
			var p := 0.5 + 0.5 * sin(_t * 4.0)
			var br := Rect2(Vector2(size.x * 0.2, size.y - 64.0), Vector2(size.x * 0.6, 60.0))
			draw_style_box(UIKit.box(Color(0.08, 0.03, 0.02, 0.9), 999, MagmaArt.LAVA_HOT, 3, Color(MagmaArt.LAVA, 0.3 + 0.3 * p), 18), br)
			UIKit.draw_text_centered(self, banner, br.get_center(), 34, MagmaArt.LAVA_HOT)
