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
	var line_won := 0
	var wheel_won := 0
	var lock_won := 0
	var gold_won := 0
	var wheels := 0
	var locks := 0
	var golds := 0
	var hits := 0
	var grands := 0
	var jackpots := [0, 0, 0]
	var best := 0
	var big := 0 ## spins paying 15x+
	var lock_wins := []
	var gold_wins := []
	var kinds := {}
	for k in n:
		var r := MagmaMath.spin(bet, rng.randi_range(1, 2147483646))
		paid += bet
		line_won += int(r["line_win"])
		var total := int(r["total_win"])
		if total > 0:
			hits += 1
		if total >= bet * 15:
			big += 1
		best = maxi(best, total)
		if not r["wheel"].is_empty():
			wheels += 1
			wheel_won += int(r["wheel_win"])
			var key := "%s%d" % [r["wheel"]["kind"], int(r["wheel"]["value"])]
			kinds[key] = int(kinds.get(key, 0)) + 1
		if r["triggered"]:
			var w := int(r["feature_win"]) - int(r["wheel_win"])
			if r["lock"]["gold"]:
				golds += 1
				gold_won += w
				gold_wins.append(w / bet)
			else:
				locks += 1
				lock_won += w
				lock_wins.append(w / bet)
			if r["lock"]["grand"]:
				grands += 1
			for j in r["lock"]["jackpots"]:
				jackpots[j] += 1
	lock_wins.sort()
	gold_wins.sort()
	print("spins %d" % n)
	print("RTP total %.2f%%  (lines %.2f%%, wheel prizes %.2f%%, vault lock %.2f%%, gold vaults %.2f%%)" % [100.0 * (line_won + wheel_won + lock_won + gold_won) / paid, 100.0 * line_won / paid, 100.0 * wheel_won / paid, 100.0 * lock_won / paid, 100.0 * gold_won / paid])
	print("hit rate %.1f%%   15x+ wins 1 in %.0f" % [100.0 * hits / n, float(n) / maxi(big, 1)])
	print("wheel 1 in %.1f  %s" % [float(n) / maxi(wheels, 1), str(kinds)])
	if locks > 0:
		print("vault lock 1 in %.1f, average %.1fx, median %dx, 90th %dx, 99th %dx" % [float(n) / locks, lock_won / float(bet) / locks, lock_wins[locks / 2], lock_wins[locks * 9 / 10], lock_wins[locks * 99 / 100]])
	if golds > 0:
		print("gold vaults 1 in %.0f, average %.1fx, median %dx, 90th %dx" % [float(n) / golds, gold_won / float(bet) / golds, gold_wins[golds / 2], gold_wins[golds * 9 / 10]])
	print("crown jackpots mini %d, minor %d, major %d, grands %d, best win %dx" % [jackpots[0], jackpots[1], jackpots[2], grands, best / bet])
	quit()
