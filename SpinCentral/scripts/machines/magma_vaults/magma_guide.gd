class_name MagmaGuide
extends RefCounted
## Magma Vaults game guide: paylines, the Lava Wild, the Magma Wheel, Vaults, Vault Lock and pays.

const TABS := ["Lines", "Wild", "Wheel", "Vaults", "Lock", "Pays"]

# Symbol ids for readable example grids (listed row by row, 5 across, 3 down).
const P := 0 # pickaxe
const L := 1 # lantern
const O := 2 # gold ore
const C := 3 # mine cart
const E := 4 # Ember
const W := 5 # Lava Wild
# Vaults: [6, tier, prize x bet]
const V1 := [6, 1, 2]
const V1B := [6, 1, 3]
const V2 := [6, 2, 5]
const V3 := [6, 3, 20]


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
			0: _page_lines(page, bet)
			1: _page_wild(page, bet)
			2: _page_wheel(page, bet)
			3: _page_vaults(page, bet)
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


static func _example(page: Control, bet: int, grid: Array, lit: Array, caption: String, banner: String = "", lava: Array = [], path: Array = []) -> void:
	var d := GuideGrid.new()
	d.grid = grid
	d.lit = lit
	d.bet = bet
	d.banner = banner
	d.lava = lava
	d.path = path
	d.custom_minimum_size = Vector2(600, 330 + (76 if banner != "" else 0))
	page.add_child(d)
	var cap := UIKit.label("✓  " + caption, 23, UIKit.MINT, 700, HORIZONTAL_ALIGNMENT_CENTER)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.custom_minimum_size.x = 600
	page.add_child(cap)


# ---------------------------------------------------------------- pages

static func _page_lines(page: Control, bet: int) -> void:
	_heading(page, "15 paylines")
	_text(page, "A line pays when the same symbol lands 3, 4 or 5 times in a row along it, starting from the reel on the left.")
	_example(page, bet, [E, O, P, C, L, C, C, W, C, O, L, P, E, O, P], [5, 6, 7, 8], "Mine cart, mine cart, Lava Wild, mine cart = 4 in a row", "", [], [5, 6, 7, 8, 9])
	_text(page, "Every line pays, so one spin can win on several lines at once. Here are all 15:", 23, UIKit.TEXT)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for k in MagmaMath.LINES.size():
		var mini := LineMini.new()
		mini.line = k
		mini.custom_minimum_size = Vector2(112, 84)
		grid.add_child(mini)
	page.add_child(grid)


static func _page_wild(page: Control, bet: int) -> void:
	_heading(page, "The Lava Wild", MagmaArt.ORANGE)
	_text(page, "The Lava Wild lands on reels 2 to 5 and stands in for every symbol except Vaults, so it can carry a line across the reels.")
	_heading(page, "3 Wilds spin the Magma Wheel", MagmaArt.LAVA_HOT)
	_example(page, bet, [P, W, O, L, C, E, L, C, W, P, O, C, P, O, W], [1, 8, 14], "3 Lava Wilds anywhere = MAGMA WHEEL", "MAGMA WHEEL!", [1, 3, 4])
	_text(page, "Land 3 or more Lava Wilds anywhere on the reels and lava pours down from the top of the screen, then the Magma Wheel spins.", 24, UIKit.TEXT)
	_text(page, "Tip: when 2 Wilds are already showing, the last reels slow down and glow.", 23, UIKit.GOLD, 700)


static func _page_wheel(page: Control, bet: int) -> void:
	_heading(page, "The Magma Wheel", MagmaArt.LAVA_HOT)
	_text(page, "Tap the wheel to spin it. Every slice is the same size, but some come up far more often than others:")
	var odds := {}
	var total := 0
	for seg in MagmaMath.WHEEL:
		var key := "%s:%d" % [seg[0], int(seg[1])]
		odds[key] = int(odds.get(key, 0)) + int(seg[2])
		total += int(seg[2])
	var jp: Array = MagmaMath.JACKPOTS
	var rows := [
		["gold:0", "GOLD VAULTS", "Vault Lock where every Vault is Gold", Color("e6a817")],
		["jackpot:2", "%s JACKPOT" % jp[2][0], "%s coins" % UIKit.fmt(int(jp[2][1]) * bet), Color("8236c9")],
		["jackpot:1", "%s JACKPOT" % jp[1][0], "%s coins" % UIKit.fmt(int(jp[1][1]) * bet), Color("2a63c9")],
		["jackpot:0", "%s JACKPOT" % jp[0][0], "%s coins" % UIKit.fmt(int(jp[0][1]) * bet), Color("17977a")],
		["lock:0", "VAULT LOCK", "Vaults drop in until there are 6, then respins", Color("e8540f")],
	]
	var coin_x := []
	for seg in MagmaMath.WHEEL:
		if seg[0] == "coins" and not coin_x.has(int(seg[1])):
			coin_x.append(int(seg[1]))
	coin_x.sort()
	coin_x.reverse()
	for x in coin_x:
		rows.append(["coins:%d" % x, "%s COINS" % UIKit.fmt(x * bet), "%dx your bet" % x, Color("4a1a10")])
	for r in rows:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UIKit.box(Color(r[3], 0.25), 16, Color(r[3], 0.9), 2, Color.TRANSPARENT, 0, 10.0))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UIKit.label(r[1], 24, Color.WHITE, 900))
		v.add_child(UIKit.label(r[2], 19, UIKit.TEXT_DIM, 600))
		h.add_child(v)
		var pct := 100.0 * int(odds.get(r[0], 0)) / float(total)
		h.add_child(UIKit.label("%s%%" % String.num(pct, 1), 26, UIKit.GOLD, 900))
		p.add_child(h)
		page.add_child(p)
	_text(page, "A wheel Vault Lock keeps any Vaults already on the reels. Gold Vaults turns those Gold too.", 22)


static func _page_vaults(page: Control, bet: int) -> void:
	_heading(page, "Vaults hold prizes", UIKit.GOLD)
	_text(page, "Every Vault shows the coins inside it at your bet. Vaults come in four tiers:")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for t in [1, 2, 3, 4]:
		var v := VBoxContainer.new()
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(140, 160)
		var tier: int = t
		var x: int = [0, 2, 6, 20, 95][t]
		icon.draw.connect(func() -> void: MagmaArt.draw_symbol(icon, MagmaMath.VAULT, Vector2(70, 84), 58.0, 0.0, false, 0.0, tier, MagmaArt.prize_text(x, bet)))
		v.add_child(icon)
		v.add_child(UIKit.label(MagmaMath.TIER_NAMES[t], 24, MagmaArt.tier_color(t), 900, HORIZONTAL_ALIGNMENT_CENTER))
		row.add_child(v)
	page.add_child(row)
	_text(page, "Stone Vaults hold 1 to 3x your bet, Iron 3 to 8x and Gold 10 to 25x. A Crown Vault is made by fusing three Gold Vaults and holds a jackpot as well.", 23, UIKit.TEXT)
	_text(page, "Vaults open in Vault Lock. When a Vault lands while 6 could still land this spin, it slams down with a thud.", 23, UIKit.GOLD, 700)


static func _page_lock(page: Control, bet: int) -> void:
	_heading(page, "Vault Lock", UIKit.GOLD)
	_text(page, "Land 6 or more Vaults anywhere in one spin, or win it on the Magma Wheel. The Vaults lock in place and everything else clears for 3 respins.")
	_example(page, bet, [V1, P, V2, L, V1, O, V1, C, P, E, L, C, V1B, V3, O], [0, 2, 4, 6, 12, 13], "6 Vaults = VAULT LOCK", "VAULT LOCK!")
	_text(page, "Each respin, new Vaults can drop into the empty spaces. Every new Vault resets the respins to 3.", 24, UIKit.TEXT)
	_heading(page, "Fuse for bigger prizes", MagmaArt.ORANGE)
	_text(page, "Three Vaults of the same tier in a line, across or down, melt into one Vault of the next tier. It holds all three prizes plus half again, and frees two spaces for more Vaults.", 24, UIKit.TEXT)
	_text(page, "Three Gold Vaults fuse into a Crown Vault with a jackpot: MINI 10x, MINOR 25x or MAJOR 100x your bet.", 24, UIKit.GOLD, 700)
	_heading(page, "Gold Vaults", Color("ffd84a"))
	_text(page, "Won only on the Magma Wheel. Every Vault already showing turns Gold, and every Vault that drops in is Gold, so Crowns and jackpots come much more often.", 24, UIKit.TEXT)
	_heading(page, "The Grand", MagmaArt.ORANGE)
	_text(page, "Fill all 15 spaces to win the GRAND: 1,000x your bet. When the respins run out, every Vault pays.", 24, UIKit.TEXT)


static func _page_pays(page: Control, bet: int) -> void:
	_heading(page, "Pays at your bet of %s" % UIKit.fmt(bet))
	_text(page, "Coins for each line, by how many in a row from the left.", 22)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	for h in ["", "3", "4", "5"]:
		grid.add_child(UIKit.label(h, 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_RIGHT))
	for s in range(MagmaMath.PAYING.size() - 1, -1, -1):
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(72, 72)
		icon.draw.connect(func() -> void: MagmaArt.draw_symbol(icon, s, Vector2(36, 36), 30.0))
		grid.add_child(icon)
		for n in [3, 4, 5]:
			var l := UIKit.label(UIKit.fmt_short(int(round(bet * MagmaMath.pay_for(s, n)))), 24, UIKit.TEXT, 800, HORIZONTAL_ALIGNMENT_RIGHT)
			l.custom_minimum_size.x = 120
			grid.add_child(l)
	page.add_child(grid)
	_heading(page, "Jackpots", UIKit.GOLD)
	for j in MagmaMath.JACKPOTS:
		_text(page, "%s  ·  %s coins" % [j[0], UIKit.fmt(int(j[1]) * bet)], 24, UIKit.TEXT, 700)
	_text(page, "GRAND  ·  %s coins (fill all 15 spaces in Vault Lock)" % UIKit.fmt(MagmaMath.GRAND_X * bet), 24, UIKit.GOLD, 800)
	_text(page, "Any single spin pays at most %sx the bet. Outcomes are random. Coins are virtual, have no cash value and can't be withdrawn." % UIKit.fmt(MagmaMath.MAX_WIN_X), 20)


## One payline drawn on a tiny 5x3 grid.
class LineMini:
	extends Control
	var line := 0

	func _draw() -> void:
		UIKit.draw_box(self, Rect2(Vector2.ZERO, size), Color(0.06, 0.03, 0.02, 0.8), 10, Color(MagmaArt.ORANGE, 0.3), 1)
		var rows: Array = MagmaMath.LINES[line]
		var cw := (size.x - 16.0) / 5.0
		var ch := (size.y - 26.0) / 3.0
		var pts := PackedVector2Array()
		for c in 5:
			for r in 3:
				var on: bool = rows[c] == r
				var rect := Rect2(Vector2(8.0 + c * cw, 20.0 + r * ch), Vector2(cw, ch)).grow(-2.0)
				draw_rect(rect, Color(MagmaArt.LAVA_HOT, 0.85) if on else Color(1, 1, 1, 0.07))
			pts.append(Vector2(8.0 + (c + 0.5) * cw, 20.0 + (rows[c] + 0.5) * ch))
		draw_polyline(pts, Color(MagmaArt.LAVA, 0.9), 2.0, true)
		draw_string(UIKit.font(800), Vector2(6, 16), str(line + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIKit.TEXT_DIM)


## Small illustrated 5x3 grid for the guide. Entries: a symbol id, or [6, tier, prize x] for a Vault.
class GuideGrid:
	extends Control
	var grid: Array = []
	var lit: Array = []
	var bet := 100
	var banner := ""
	var lava: Array = []
	var path: Array = []
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _cell(i: int) -> Rect2:
		var gap := 8.0
		var w := (size.x - gap * 4.0) / 5.0
		var h := (size.y - (76.0 if banner != "" else 0.0) - gap * 2.0) / 3.0
		return Rect2(Vector2((i % 5) * (w + gap), (i / 5) * (h + gap)), Vector2(w, h))

	func _draw() -> void:
		for i in grid.size():
			var r := _cell(i)
			var on := lit.has(i)
			UIKit.draw_box(self, r, Color(UIKit.MINT, 0.14) if on else Color(0.05, 0.025, 0.02, 0.8), 14, Color(UIKit.MINT, 0.9) if on else Color(1, 1, 1, 0.06), 3 if on else 1)
		for c in lava:
			var top := _cell(c).position
			var bottom := _cell(c + 10).end
			var a := 0.3 + 0.15 * sin(_t * 4.0)
			UIKit.draw_box(self, Rect2(top, bottom - top), Color(MagmaArt.LAVA, a), 14, Color(MagmaArt.LAVA_HOT, 0.8), 3)
		for i in grid.size():
			var r := _cell(i)
			var on := lit.has(i)
			var e: Variant = grid[i]
			var rad := minf(r.size.x * 0.44, r.size.y * 0.4)
			if typeof(e) == TYPE_ARRAY:
				MagmaArt.draw_symbol(self, MagmaMath.VAULT, r.get_center(), rad, 1.0 if on else 0.0, false, _t, e[1], MagmaArt.prize_text(e[2], bet))
			else:
				MagmaArt.draw_symbol(self, e, r.get_center(), rad, 1.0 if on else 0.0, false, _t)
			if not on:
				UIKit.draw_box(self, r, Color(0.05, 0.03, 0.02, 0.55), 14)
		if not path.is_empty():
			var pts := PackedVector2Array()
			for i in path:
				pts.append(_cell(i).get_center())
			draw_polyline(pts, Color(UIKit.MINT, 0.35), 14.0, true)
			draw_polyline(pts, Color(UIKit.MINT, 0.95), 4.0, true)
		if banner != "":
			var p := 0.5 + 0.5 * sin(_t * 4.0)
			var br := Rect2(Vector2(size.x * 0.2, size.y - 64.0), Vector2(size.x * 0.6, 60.0))
			UIKit.draw_box(self, br, Color(0.08, 0.03, 0.02, 0.9), 999, MagmaArt.LAVA_HOT, 3, Color(MagmaArt.LAVA, 0.3 + 0.3 * p), 18)
			UIKit.draw_text_centered(self, banner, br.get_center(), 34, MagmaArt.LAVA_HOT)
