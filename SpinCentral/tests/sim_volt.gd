extends SceneTree
## Payout simulation for Volt Grid.
## Run: godot --headless --path SpinCentral --script res://tests/sim_volt.gd -- --spins=200000

func _init() -> void:
	var spins := 200000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--spins="):
			spins = int(a.substr(8))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261209
	var state := VoltMath.new_state()
	var bet := 100
	var wagered := 0
	var won := 0
	var base_won := 0
	var free_won := 0
	var hits := 0
	var paid_spins := 0
	var overloads := 0
	var big := 0
	var biggest := 0
	var mult_hits := 0
	var t0 := Time.get_ticks_msec()
	for n in spins:
		var r := VoltMath.spin(bet, state, rng)
		state = r["state"]
		wagered += r["cost"]
		won += r["total_win"]
		if r["was_free"]:
			free_won += r["total_win"]
		else:
			paid_spins += 1
			base_won += r["total_win"]
			if r["total_win"] > 0:
				hits += 1
		if r["triggered"]:
			overloads += 1
		if r["total_win"] >= bet * 15:
			big += 1
		biggest = maxi(biggest, r["total_win"])
		for cl in r["clusters"]:
			if cl["multiplier"] > 1:
				mult_hits += 1
	print("spins=%d paid=%d time=%dms" % [spins, paid_spins, Time.get_ticks_msec() - t0])
	print("RTP total   = %.2f%%" % (100.0 * won / wagered))
	print("RTP base    = %.2f%%" % (100.0 * base_won / wagered))
	print("RTP overload= %.2f%%" % (100.0 * free_won / wagered))
	print("hit rate    = %.2f%% (1 in %.1f)" % [100.0 * hits / paid_spins, float(paid_spins) / maxi(hits, 1)])
	print("overload    = 1 in %.0f paid spins" % (float(paid_spins) / maxi(overloads, 1)))
	print("big win 15x+= 1 in %.0f spins" % (float(spins) / maxi(big, 1)))
	print("multiplied clusters = %d, biggest win = %dx" % [mult_hits, biggest / bet])
	quit()
