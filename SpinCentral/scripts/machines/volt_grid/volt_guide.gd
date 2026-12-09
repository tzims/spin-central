class_name VoltGuide
extends RefCounted
## Volt Grid game guide: how wins work (clusters instead of paylines), the Volt Core wild,
## how to trigger Overload, charges, and the pay table. Opened from the machine's header.

const TABS := ["Wins", "Wild", "Overload", "Charges", "Pays"]

# Symbol ids, for readable example grids.
const T := 0 # teal triangle
const B := 1 # blue block
const E := 2 # emerald ring
const A := 3 # amethyst
const R := 4 # ruby hex
const G := 5 # gold bolt
const W := 6 # Volt Core


static func open(host: Node, bet: int, tab: int = 0) -> void:
	var m := Modal.open(host, "How to play", 680)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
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
			0: _page_wins(page)
			1: _page_wild(page)
			2: _page_overload(page)
			3: _page_charges(page)
			4: _page_pays(page, bet)
	for i in TABS.size():
		var b := Button.new()
		b.text = TABS[i]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 60
		b.add_theme_font_override("font", UIKit.font(800))
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			show.call(i))
		tabs.add_child(b)
		buttons.append(b)
	show.call(tab)


static func _style_tab(b: Button, on: bool) -> void:
	var s := UIKit.box(UIKit.PINK if on else Color(1, 1, 1, 0.05), 999, Color(1, 1, 1, 0.0 if on else 0.14), 2)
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


static func _example(page: Control, grid: Array, lit: Array, caption: String, good: bool = true, badges: Dictionary = {}, banner: String = "") -> void:
	var d := GuideGrid.new()
	d.grid = grid
	d.lit = lit
	d.badges = badges
	d.banner = banner
	d.good = good
	d.custom_minimum_size = Vector2(600, 300 + (76 if banner != "" else 0))
	page.add_child(d)
	var cap := UIKit.label(("✓  " if good else "✗  ") + caption, 23, UIKit.MINT if good else Color("ff8a8a"), 700, HORIZONTAL_ALIGNMENT_CENTER)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.custom_minimum_size.x = 600
	page.add_child(cap)


# ---------------------------------------------------------------- pages

static func _page_wins(page: Control) -> void:
	_heading(page, "No paylines: link symbols")
	_text(page, "Volt Grid doesn't use paylines. You win by making a cluster: 4 or more of the same symbol touching side by side or up and down, anywhere on the grid. Bigger clusters pay more.")
	_example(page, [T, T, B, R, A, E, T, T, T, G, A, B, E, R, B], [0, 1, 6, 7, 8], "5 triangles touching = a win")
	_text(page, "Corners touching don't link: symbols must share a side.")
	_example(page, [R, B, T, A, E, B, R, E, G, T, A, E, R, B, A], [0, 6, 12], "Only diagonal = no win", false)
	_text(page, "Every cluster on the grid pays, so one spin can win several times. Each winning cell lights up and lightning links the cluster.", 22)


static func _page_wild(page: Control) -> void:
	_heading(page, "The Volt Core is wild", UIKit.CYAN)
	_text(page, "A Volt Core takes the place of any symbol, so it can complete a cluster. It counts for every cluster it touches.")
	_example(page, [R, R, B, T, A, E, R, W, G, B, A, B, E, T, E], [0, 1, 6, 7], "3 rubies + 1 Volt Core = a 4-symbol win")
	_text(page, "Volt Cores also unlock the Overload feature: see the next tab.", 23, UIKit.TEXT)


static func _page_overload(page: Control) -> void:
	_heading(page, "How to trigger Overload", UIKit.GOLD)
	_text(page, "Land 4 or more Volt Cores anywhere on the grid in one spin. They don't need to touch.")
	_example(page, [W, B, T, A, W, E, R, G, W, T, A, W, E, R, B], [0, 4, 8, 11], "4 Volt Cores = OVERLOAD", true, {}, "OVERLOAD!")
	_text(page, "You get 8 free spins. The whole grid starts charged to at least x3, and charges never fade until the feature ends, so wins grow bigger and bigger.", 24, UIKit.TEXT)
	_heading(page, "Win more spins", UIKit.GOLD)
	_example(page, [B, W, T, A, E, R, G, T, W, A, W, B, E, R, T], [1, 8, 10], "3 Volt Cores during Overload = +3 spins", true, {}, "+3 SPINS")
	_text(page, "During Overload, 3 or more Volt Cores on one spin add 3 more free spins, up to 50 in total.")
	_text(page, "Tip: when you're one Volt Core away, the last reels slow down and glow gold. Will it land?", 23, UIKit.GOLD, 700)


static func _page_charges(page: Control) -> void:
	_heading(page, "Charges multiply your wins", UIKit.CYAN)
	_text(page, "Every cell in a win becomes charged: x2, then x3, then x5 if it wins again. Charges stay on the cell.")
	_example(page, [A, A, A, B, E, R, A, T, G, B, E, B, T, R, T], [0, 1, 2, 6], "Win on cells charged x2 + x3 = x5 multiplier", true, {0: 2, 1: 3, 5: 2, 9: 5})
	_text(page, "When a new win covers charged cells, their values add together into a multiplier for that cluster.")
	_text(page, "Cells that don't win lose their charge on the next spin, except during Overload, when charges never fade. Each bet size keeps its own charges.", 23)


static func _page_pays(page: Control, bet: int) -> void:
	_heading(page, "Pays at your bet of %s" % UIKit.fmt(bet))
	_text(page, "Coins paid for a cluster of each size, before any multiplier.", 22)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	for h in ["", "4", "6", "8", "11+"]:
		grid.add_child(UIKit.label(h, 22, UIKit.TEXT_DIM, 800, HORIZONTAL_ALIGNMENT_RIGHT))
	for s in range(VoltMath.PAYING.size() - 1, -1, -1):
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(64, 64)
		icon.draw.connect(func() -> void: SymbolArt.draw_symbol(icon, s, Vector2(32, 32), 22.0))
		grid.add_child(icon)
		for n in [4, 6, 8, 11]:
			var l := UIKit.label(UIKit.fmt_short(int(round(bet * VoltMath.pay_for(s, n)))), 24, UIKit.TEXT, 800, HORIZONTAL_ALIGNMENT_RIGHT)
			l.custom_minimum_size.x = 100
			grid.add_child(l)
	page.add_child(grid)
	_text(page, "Any single spin pays at most %sx the bet. Outcomes are random. Coins are virtual, have no cash value and can't be withdrawn." % UIKit.fmt(VoltMath.MAX_WIN_X), 20)


## Small illustrated 5x3 grid for the guide.
class GuideGrid:
	extends Control
	var grid: Array = []
	var lit: Array = []
	var badges: Dictionary = {}
	var banner := ""
	var good := true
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
		var accent := UIKit.MINT if good else Color("ff8a8a")
		for i in grid.size():
			var r := _cell(i)
			var on := lit.has(i)
			draw_style_box(UIKit.box(Color(accent, 0.14) if on else UIKit.SLOT, 14, Color(accent, 0.9) if on else Color(1, 1, 1, 0.06), 3 if on else 1), r)
			var sh := fmod(_t * 0.6 + i * 0.07, 2.2) if on else -1.0
			SymbolArt.draw_symbol(self, grid[i], r.get_center(), minf(r.size.x, r.size.y) * 0.32 * (1.0 + (0.06 * sin(_t * 5.0) if on else 0.0)), 1.0 if on else 0.0, false, _t, sh if sh <= 1.0 else -1.0)
			if not on:
				draw_style_box(UIKit.box(Color(0.05, 0.06, 0.08, 0.55), 14), r)
			if badges.has(i):
				var b := Rect2(r.end - Vector2(52, 36), Vector2(46, 30))
				draw_style_box(UIKit.box(UIKit.BG_DEEP, 999, UIKit.CYAN, 2), b)
				UIKit.draw_text_centered(self, "x%d" % badges[i], b.get_center(), 18, UIKit.CYAN)
		# lightning between touching lit cells (only real links)
		if good and banner == "":
			for i in lit:
				# guide grids are listed row by row: right and below are the neighbours
				for n in ([i + 1] if i % 5 < 4 else []) + ([i + 5] if i + 5 < 15 else []):
					if lit.has(n):
						SymbolArt.draw_lightning(self, _cell(i).get_center(), _cell(n).get_center(), SymbolArt.color(grid[i] if grid[i] != VoltMath.WILD else grid[n]), 0.8, 6.0)
		if banner != "":
			var p := 0.5 + 0.5 * sin(_t * 4.0)
			var br := Rect2(Vector2(size.x * 0.22, size.y - 64.0), Vector2(size.x * 0.56, 60.0))
			draw_style_box(UIKit.box(Color(UIKit.BG_DEEP, 0.85), 999, UIKit.GOLD, 3, Color(UIKit.GOLD, 0.3 + 0.3 * p), 18), br)
			UIKit.draw_text_centered(self, banner, br.get_center(), 34, UIKit.GOLD)
