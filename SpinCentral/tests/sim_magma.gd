extends SceneTree
## Payout simulation for Magma Vaults.
## Run: godot --headless --path SpinCentral --script res://tests/sim_magma.gd -- [spins] [seed]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 1000000
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args[1]) if args.size() > 1 else 7
	var bet := 100
	var paid := 0
	var ways_won := 0
	var erupt_won := 0
	var lock_won := 0
	var erupts := 0
	var locks := 0
	var hits := 0
	var grands := 0
	var crowns := 0
	var jackpots := [0, 0, 0]
	var best := 0
	var big := 0 ## spins paying 15x+
	var lock_wins := []
	for k in n:
		var r := MagmaMath.spin(bet, rng.randi_range(1, 2147483646))
		paid += bet
		ways_won += int(r["ways_win"])
		var total := int(r["total_win"])
		if total > 0:
			hits += 1
		if total >= bet * 15:
			big += 1
		best = maxi(best, total)
		if r["erupted"]:
			erupts += 1
			erupt_won += int(r["feature_win"])
		if r["triggered"]:
			locks += 1
			lock_won += int(r["feature_win"])
			lock_wins.append(int(r["feature_win"]) / bet)
			if r["lock"]["grand"]:
				grands += 1
			for j in r["lock"]["jackpots"]:
				jackpots[j] += 1
				crowns += 1
	lock_wins.sort()
	print("spins %d" % n)
	print("RTP total %.2f%%  (ways %.2f%%, eruption %.2f%%, vault lock %.2f%%)" % [100.0 * (ways_won + erupt_won + lock_won) / paid, 100.0 * ways_won / paid, 100.0 * erupt_won / paid, 100.0 * lock_won / paid])
	print("hit rate %.1f%%   15x+ wins 1 in %.0f" % [100.0 * hits / n, float(n) / maxi(big, 1)])
	print("eruption 1 in %.1f, average %.1fx" % [float(n) / maxi(erupts, 1), erupt_won / float(bet) / maxi(erupts, 1)])
	if locks > 0:
		print("vault lock 1 in %.1f, average %.1fx, median %dx, 90th %dx, 99th %dx" % [float(n) / locks, lock_won / float(bet) / locks, lock_wins[locks / 2], lock_wins[locks * 9 / 10], lock_wins[locks * 99 / 100]])
	print("crown vaults %d (mini %d, minor %d, major %d), grands %d, best win %dx" % [crowns, jackpots[0], jackpots[1], jackpots[2], grands, best / bet])
	quit()
