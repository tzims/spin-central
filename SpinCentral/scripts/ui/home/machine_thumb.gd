class_name MachineThumb
extends Control
## A machine's thumbnail for the game library: key art drawn once (no animation, so a library of
## dozens of games costs nothing while it sits still). Machines still to come show a dark teaser
## with a padlock and the level they open at.

var machine: Dictionary
var locked := false


func _init(m: Dictionary = {}) -> void:
	machine = m
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	locked = not Machines.is_open(machine)
	resized.connect(queue_redraw)


func _draw() -> void:
	var col: Color = machine.get("color", UIKit.CYAN)
	var r := Rect2(Vector2.ZERO, size)
	var c := size / 2.0
	var s := minf(size.x, size.y)
	# background: the machine's colour fading into the dark, with soft light rays
	var top := col.darkened(0.45) if machine.get("playable", false) else Color(0.12, 0.13, 0.17)
	var bottom := Color(0.03, 0.035, 0.05)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]), PackedColorArray([top, top.darkened(0.25), bottom, bottom]))
	var ray_c := Vector2(c.x, size.y * 0.42)
	for k in 12:
		var ang := k * TAU / 12.0
		UIKit.poly(self, PackedVector2Array([ray_c, ray_c + Vector2(cos(ang - 0.11), sin(ang - 0.11)) * s, ray_c + Vector2(cos(ang + 0.11), sin(ang + 0.11)) * s]), Color(col, 0.06))
	UIKit.disc(self, ray_c, s * 0.34, Color(col, 0.12))
	match String(machine.get("id", "")):
		"volt_grid":
			_volt(ray_c, s)
		"magma_vaults":
			_magma(ray_c, s)
		_:
			_teaser(ray_c, s, col)
	# name plate along the bottom
	var plate := Rect2(0, size.y * 0.74, size.x, size.y * 0.26)
	draw_polygon(PackedVector2Array([plate.position, Vector2(plate.end.x, plate.position.y), plate.end, Vector2(0, plate.end.y)]), PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.75)]))
	var name := String(machine.get("name", "?"))
	if name == "???":
		name = "COMING SOON"
	MagmaArt.outlined(self, name, Vector2(c.x, size.y * 0.86), int(clampf(size.x / maxf(name.length(), 6.0) * 1.45, 18.0, s * 0.13)), Color.WHITE, Color(0, 0, 0, 0.8), col.darkened(0.2), 5)
	if locked:
		draw_rect(r, Color(0.02, 0.03, 0.05, 0.38))
		var lc := Vector2(size.x - s * 0.13, s * 0.13)
		UIKit.disc(self, lc, s * 0.1, Color(0, 0, 0, 0.6))
		Glyph.draw_lock(self, lc, s * 0.065, UIKit.TEXT)
	draw_style_box(UIKit.box(Color.TRANSPARENT, 22, Color(col, 0.55 if not locked else 0.25), 3), r)


func _volt(c: Vector2, s: float) -> void:
	var r := s * 0.12
	for k in 4:
		var ang := -PI / 2.0 + k * TAU / 4.0 + PI / 4.0
		SymbolArt.draw_symbol(self, [VoltMath.RING, VoltMath.HEX, VoltMath.PRISM, VoltMath.BOLT][k], c + Vector2(cos(ang), sin(ang)) * s * 0.24, r, 0.0, false, 1.0 + k)
	for k in 4:
		var ang := -PI / 2.0 + k * TAU / 4.0 + PI / 4.0
		SymbolArt.draw_lightning(self, c, c + Vector2(cos(ang), sin(ang)) * s * 0.2, Color("8ff3ff"), 0.6, 6.0)
	SymbolArt.draw_symbol(self, VoltMath.WILD, c, s * 0.18, 0.4, false, 2.0)


func _magma(c: Vector2, s: float) -> void:
	# lava glow at the bottom, a Vault in front and Ember beside it
	for k in 7:
		var x := size.x * (k + 0.5) / 7.0
		UIKit.disc(self, Vector2(x, size.y * 0.74), s * (0.09 + 0.04 * sin(k * 2.1)), Color(MagmaArt.LAVA, 0.35))
	MagmaArt.draw_symbol(self, 4, c + Vector2(-s * 0.24, s * 0.04), s * 0.13, 0.0, false, 1.0)
	MagmaArt.draw_symbol(self, 5, c + Vector2(s * 0.24, s * 0.02), s * 0.13, 0.0, false, 1.0)
	MagmaArt.draw_symbol(self, 6, c + Vector2(0, -s * 0.02), s * 0.17, 0.3, false, 1.0, 3, "")


func _teaser(c: Vector2, s: float, col: Color) -> void:
	for k in 3:
		var p := c + Vector2((k - 1) * s * 0.26, 0)
		draw_style_box(UIKit.box(Color(col, 0.08), int(s * 0.04), Color(col, 0.3), 2), Rect2(p - Vector2(s * 0.11, s * 0.16), Vector2(s * 0.22, s * 0.32)))
	UIKit.draw_text_centered(self, "?", c, int(s * 0.3), Color(col, 0.75), 900)
	if not machine.get("playable", false):
		var lv := "LEVEL %d" % int(machine.get("unlock_level", 1))
		UIKit.draw_text_centered(self, lv, c + Vector2(0, s * 0.27), int(s * 0.07), Color(UIKit.TEXT, 0.8), 900)
