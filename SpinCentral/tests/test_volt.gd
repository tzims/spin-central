extends SceneTree
## Rule tests for Volt Grid. Exit code 0 = all passed.
## Run: godot --headless --path SpinCentral --script res://tests/test_volt.gd

var _fails := 0
var _passes := 0


func check(cond: bool, name: String) -> void:
	if cond:
		_passes += 1
	else:
		_fails += 1
		printerr("FAIL: " + name)


## Builds a grid from 3 strings (rows, top to bottom) of 5 chars each.
## T B R P H L(bolt) W(wild), '.' = filler that never clusters (cycled).
func grid(rows: Array) -> Array:
	var map := {"T": 0, "B": 1, "R": 2, "P": 3, "H": 4, "L": 5, "W": 6}
	var fill := [0, 1, 2, 3, 4]
	var g := []
	g.resize(VoltMath.CELLS)
	var k := 0
	for c in VoltMath.COLS:
		for r in VoltMath.ROWS:
			var ch: String = rows[r][c]
			if ch == ".":
				g[VoltMath.idx(c, r)] = fill[(c * 2 + r * 3 + k) % 5] + 10 # unique non-paying placeholder
				k += 1
			else:
				g[VoltMath.idx(c, r)] = map[ch]
	# Replace placeholders with a checkerboard of two symbols that can't form 4-clusters.
	for i in VoltMath.CELLS:
		if g[i] >= 10:
			g[i] = VoltMath.HEX if (VoltMath.col_of(i) + VoltMath.row_of(i)) % 2 == 0 else VoltMath.PRISM
	return g


func _init() -> void:
	# No wins on a checkerboard.
	var g0 := grid([".....", ".....", "....."])
	check(VoltMath.find_clusters(g0).is_empty(), "checkerboard has no clusters")

	# L-shaped cluster of 4 Tri.
	var g1 := grid(["TT...", "T....", "T...."])
	var c1 := VoltMath.find_clusters(g1)
	check(c1.size() == 1 and c1[0]["symbol"] == VoltMath.TRI and c1[0]["cells"].size() == 4, "L-shape of 4 pays")

	# Diagonal touching does not connect.
	var g2 := grid(["T.T..", ".T.T.", "....."])
	check(VoltMath.find_clusters(g2).is_empty(), "diagonals do not link")

	# Three Tri + a wild = cluster of 4.
	var g3 := grid(["TTW..", "T....", "....."])
	var c3 := VoltMath.find_clusters(g3)
	check(c3.size() == 1 and c3[0]["cells"].size() == 4, "wild completes a cluster")

	# A wild-only group never pays by itself.
	var g4 := grid(["WWWW.", ".....", "....."])
	var c4 := VoltMath.find_clusters(g4)
	var only_wild := true
	for cl in c4:
		for i in cl["cells"]:
			if g4[i] != VoltMath.WILD:
				only_wild = false
	check(c4.is_empty() or not only_wild, "wild-only group does not pay alone")

	# Pay lookup caps at 11+.
	check(is_equal_approx(VoltMath.pay_for(VoltMath.BOLT, 15), VoltMath.pay_for(VoltMath.BOLT, 11)), "pay caps at 11+")
	check(VoltMath.pay_for(VoltMath.TRI, 3) == 0.0, "3 cells pay nothing")

	# Charges: winning cells gain a level, others reset (outside Overload).
	var rng := RandomNumberGenerator.new()
	var st := VoltMath.new_state()
	st["charges"][VoltMath.idx(4, 2)] = 2
	var r1 := VoltMath.spin(100, st, rng, g1)
	var ch: Array = r1["charges_after"]
	check(ch[VoltMath.idx(0, 0)] == 1 and ch[VoltMath.idx(1, 0)] == 1, "winning cells charge to 1")
	check(ch[VoltMath.idx(4, 2)] == 0, "non-winning charge resets")
	check(r1["cost"] == 100, "paid spin costs the bet")
	check(r1["total_win"] == int(round(100 * VoltMath.pay_for(VoltMath.TRI, 4))), "base win correct")

	# Charged cells multiply the next win: 4 cells at level 1 = 2+2+2+2 = x8.
	var r2 := VoltMath.spin(100, r1["state"], rng, g1)
	check(r2["clusters"][0]["multiplier"] == 8, "charges add up to x8")
	check(r2["charges_after"][VoltMath.idx(0, 0)] == 2, "charge climbs to level 2")

	# Charge caps at 3.
	var st3 := VoltMath.new_state()
	for i in VoltMath.CELLS:
		st3["charges"][i] = 3
	var r3 := VoltMath.spin(100, st3, rng, g1)
	check(r3["charges_after"][VoltMath.idx(0, 0)] == 3, "charge caps at 3")

	# 3 Volt Cores on a paid spin: no Overload.
	var r3w := VoltMath.spin(100, VoltMath.new_state(), rng, grid(["W.W..", ".....", "...W."]))
	check(not r3w["triggered"] and r3w["wilds"] == 3, "3 cores don't trigger")

	# 4 Volt Cores anywhere trigger Overload and charge every cell to at least x3.
	var g4w := grid(["W...W", ".....", "W...W"])
	var r4 := VoltMath.spin(100, VoltMath.new_state(), rng, g4w)
	check(r4["triggered"] and r4["state"]["free_spins"] == VoltMath.OVERLOAD_SPINS and r4["added_spins"] == VoltMath.OVERLOAD_SPINS, "4 cores trigger overload")
	var all_charged := true
	for c in r4["state"]["charges"]:
		if c < VoltMath.OVERLOAD_START_CHARGE:
			all_charged = false
	check(all_charged, "overload charges the whole grid")
	var st5: Dictionary = r4["state"]
	st5["charges"][VoltMath.idx(4, 2)] = 2
	var r5 := VoltMath.spin(100, st5, rng, g0)
	check(r5["cost"] == 0 and r5["was_free"], "free spin costs nothing")
	check(r5["charges_after"][VoltMath.idx(4, 2)] == 2, "charges hold during overload")
	check(r5["state"]["free_spins"] == VoltMath.OVERLOAD_SPINS - 1, "free spin count drops")

	# 4 cores during Overload don't restart it; 3+ cores add 3 spins (also on the last spin).
	var r5b := VoltMath.spin(100, r5["state"], rng, g4w)
	check(not r5b["triggered"] and r5b["retriggered"] and r5b["state"]["free_spins"] == VoltMath.OVERLOAD_SPINS - 2 + VoltMath.RETRIGGER_SPINS, "3+ cores add 3 spins")
	check(r5b["state"]["free_total"] == VoltMath.OVERLOAD_SPINS + VoltMath.RETRIGGER_SPINS, "feature length grows")
	var last := VoltMath.new_state()
	last["free_spins"] = 1
	last["free_total"] = VoltMath.OVERLOAD_SPINS
	var r5c := VoltMath.spin(100, last, rng, g4w)
	check(r5c["retriggered"] and not r5c["overload_finished"] and r5c["state"]["free_spins"] == VoltMath.RETRIGGER_SPINS, "retrigger on last spin continues")
	var maxed := VoltMath.new_state()
	maxed["free_spins"] = 2
	maxed["free_total"] = VoltMath.MAX_FREE_SPINS
	var r5d := VoltMath.spin(100, maxed, rng, g4w)
	check(not r5d["retriggered"] and r5d["state"]["free_spins"] == 1, "feature length is capped")

	# Last free spin reports the Overload total.
	var st6 := VoltMath.new_state()
	st6["free_spins"] = 1
	st6["free_total"] = VoltMath.OVERLOAD_SPINS
	st6["free_win"] = 500
	var r6 := VoltMath.spin(100, st6, rng, g1)
	check(r6["overload_finished"] and r6["free_win_total"] == 500 + r6["total_win"], "overload total reported")

	# Saved state is sanitised.
	var bad := {"charges": [9, -1, "x"], "meter": 99999, "free_spins": 500, "free_total": 9}
	var clean := VoltMath.sanitize_state(bad)
	check(clean["charges"].size() == VoltMath.CELLS and not clean.has("meter") and clean["free_spins"] == 9, "sanitize clamps bad saves")
	check(VoltMath.sanitize_grid([1, 2]).is_empty(), "bad grid rejected")

	# Weighted draw only returns valid symbols.
	var ok := true
	for n in 2000:
		var s := VoltMath.roll_symbol(rng)
		if s < 0 or s > VoltMath.WILD:
			ok = false
	check(ok, "roll_symbol in range")

	print("Volt Grid tests: %d passed, %d failed" % [_passes, _fails])
	quit(1 if _fails > 0 else 0)
