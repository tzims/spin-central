extends Control
## Debug tool: times how long each symbol takes to draw with the real renderer.
## Run the game with --bench_draw; results print to the log.

var done := false
func _draw() -> void:
	if done:
		return
	done = true
	var n := 100
	var r := 54.0
	var out := []
	for sym in 7:
		for tier in ([1, 3, 4] if sym == 6 else [1]):
			var t0 := Time.get_ticks_usec()
			for k in n:
				MagmaArt.draw_symbol(self, sym, Vector2(100, 100), r, 0.0, false, k * 0.016, tier, "25K" if sym == 6 else "")
			out.append("magma %d/%d: %.3f ms" % [sym, tier, (Time.get_ticks_usec() - t0) / 1000.0 / n])
	var t1 := Time.get_ticks_usec()
	for k in n:
		MagmaArt.draw_symbol(self, 2, Vector2(100, 100), r, 0.0, true, 0.0)
	out.append("magma blurred ore: %.3f ms" % ((Time.get_ticks_usec() - t1) / 1000.0 / n))
	for sym in 9:
		var t2 := Time.get_ticks_usec()
		for k in n:
			SymbolArt.draw_symbol(self, sym, Vector2(100, 100), r, 0.0, false, k * 0.016)
		out.append("volt %d: %.3f ms" % [sym, (Time.get_ticks_usec() - t2) / 1000.0 / n])
	var t3 := Time.get_ticks_usec()
	for k in n:
		draw_style_box(UIKit.box(Color(1, 0, 0, 0.5), 16, Color.WHITE, 2), Rect2(0, 0, 120, 170))
	out.append("stylebox new+draw: %.3f ms" % ((Time.get_ticks_usec() - t3) / 1000.0 / n))
	var sb := UIKit.box(Color(1, 0, 0, 0.5), 16, Color.WHITE, 2)
	var t4 := Time.get_ticks_usec()
	for k in n:
		draw_style_box(sb, Rect2(0, 0, 120, 170))
	out.append("stylebox reuse draw: %.3f ms" % ((Time.get_ticks_usec() - t4) / 1000.0 / n))
	var t5 := Time.get_ticks_usec()
	for k in n:
		draw_style_box(UIKit.box(Color.TRANSPARENT, 32, Color.TRANSPARENT, 0, Color(1, 0.5, 0, 0.3), 30), Rect2(0, 0, 600, 600))
	out.append("stylebox shadow30: %.3f ms" % ((Time.get_ticks_usec() - t5) / 1000.0 / n))
	var t6 := Time.get_ticks_usec()
	for k in n:
		draw_circle(Vector2(50, 50), 20.0, Color.RED)
	out.append("circle: %.4f ms" % ((Time.get_ticks_usec() - t6) / 1000.0 / n))
	var t7 := Time.get_ticks_usec()
	for k in n:
		draw_line(Vector2(0, 0), Vector2(80, 40), Color.RED, 4.0, true)
	out.append("aa line: %.4f ms" % ((Time.get_ticks_usec() - t7) / 1000.0 / n))
	var t8 := Time.get_ticks_usec()
	for k in n:
		MagmaArt.outlined(self, "25K", Vector2(60, 60), 30, Color.WHITE, Color.BLACK, Color.RED, 8)
	out.append("outlined text: %.4f ms" % ((Time.get_ticks_usec() - t8) / 1000.0 / n))
	var hexa := PackedVector2Array()
	for k in 6:
		hexa.append(Vector2(cos(k * TAU / 6.0), sin(k * TAU / 6.0)) * 40.0 + Vector2(50, 50))
	var many := PackedVector2Array()
	for k in 40:
		many.append(Vector2(cos(k * TAU / 40.0), sin(k * TAU / 40.0)) * (40.0 + 6.0 * sin(k * 1.7)) + Vector2(50, 50))
	var cols := PackedColorArray()
	for k in 40:
		cols.append(Color(1, k / 40.0, 0.2))
	var tri := PackedVector2Array([Vector2(0, 0), Vector2(40, 0), Vector2(20, 30)])
	var tests := {
		"colored_polygon 3": func() -> void: draw_colored_polygon(tri, Color.RED),
		"colored_polygon 6": func() -> void: draw_colored_polygon(hexa, Color.RED),
		"colored_polygon 40": func() -> void: draw_colored_polygon(many, Color.RED),
		"polygon 40 colors": func() -> void: draw_polygon(many, cols),
		"primitive 3": func() -> void: draw_primitive(tri, PackedColorArray([Color.RED, Color.RED, Color.RED]), PackedVector2Array()),
		"polyline 40 aa": func() -> void: draw_polyline(many, Color.RED, 2.0, true),
		"polyline 40": func() -> void: draw_polyline(many, Color.RED, 2.0, false),
		"arc 32 aa": func() -> void: draw_arc(Vector2(50, 50), 30.0, 0.0, PI, 32, Color.RED, 3.0, true),
		"set_transform": func() -> void: draw_set_transform(Vector2(1, 1), 0.2, Vector2.ONE),
		"disc": func() -> void: UIKit.disc(self, Vector2(50, 50), 20.0, Color.RED),
		"rect": func() -> void: draw_rect(Rect2(0, 0, 40, 40), Color.RED),
	}
	for key in tests:
		var tt := Time.get_ticks_usec()
		for k in 500:
			tests[key].call()
		out.append("%s: %.4f ms" % [key, (Time.get_ticks_usec() - tt) / 1000.0 / 500])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for l in out:
		print(l)
