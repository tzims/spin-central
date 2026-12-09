extends SceneTree
## Payout simulation for Volt Grid.
## Run: godot --headless --path SpinCentral --script res://tests/sim_volt.gd -- --spins=200000

func _init() -> void:
	var spins := 200000
	var seed_value := 20261209
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--spins="):
			spins = int(a.substr(8))
		elif a.begins_with("--seed="):
			seed_value = int(a.substr(7))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var state := VoltMath.new_state()
	var bet := 100
	var wagered := 0
	var won := 0
	var base_won := 0
	var free_won := 0
	var hits := 0
	var paid_spins := 0
	var overloads := 0
	var retriggers := 0
	var feature_spins := 0
	var feature_wins: Array[int] = []
	var big := {15: 0, 50: 0, 100: 0, 500: 0}
	var biggest := 0
	var t0 := Time.get_ticks_msec()
	var n := 0
	# Always finish a running feature, so every Overload is counted whole.
	while n < spins or int(state["free_spins"]) > 0:
		n += 1
		var r := VoltMath.spin(bet, state, rng)
		state = r["state"]
		wagered += r["cost"]
		won += r["total_win"]
		if r["was_free"]:
			free_won += r["total_win"]
			feature_spins += 1
			if r["retriggered"]:
				retriggers += 1
			if r["overload_finished"]:
				feature_wins.append(r["free_win_total"])
		else:
			paid_spins += 1
			base_won += r["total_win"]
			if r["total_win"] > 0:
				hits += 1
		if r["triggered"]:
			overloads += 1
		for k in big:
			if r["total_win"] >= bet * k:
				big[k] += 1
		biggest = maxi(biggest, r["total_win"])
	feature_wins.sort()
	var avg_feature := 0.0
	for w in feature_wins:
		avg_feature += w
	avg_feature /= maxf(1.0, feature_wins.size())
	print("spins=%d paid=%d time=%dms" % [n, paid_spins, Time.get_ticks_msec() - t0])
	print("RTP total   = %.2f%%" % (100.0 * won / wagered))
	print("RTP base    = %.2f%%" % (100.0 * base_won / wagered))
	print("RTP overload= %.2f%%" % (100.0 * free_won / wagered))
	print("hit rate    = %.2f%% (1 in %.1f)" % [100.0 * hits / paid_spins, float(paid_spins) / maxi(hits, 1)])
	print("overload    = 1 in %.0f paid spins, avg %.1f spins, retrigger on %.1f%% of free spins" % [float(paid_spins) / maxi(overloads, 1), float(feature_spins) / maxi(overloads, 1), 100.0 * retriggers / maxi(feature_spins, 1)])
	if not feature_wins.is_empty():
		print("overload win avg %.1fx, median %.1fx, top 10%% from %.1fx" % [avg_feature / bet, feature_wins[feature_wins.size() / 2] / float(bet), feature_wins[int(feature_wins.size() * 0.9)] / float(bet)])
	for k in big:
		print("spin win %dx+ = 1 in %.0f spins" % [k, float(n) / maxi(big[k], 1)])
	print("biggest single spin = %dx" % (biggest / bet))
	quit()
