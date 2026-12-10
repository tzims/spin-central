extends SceneTree
## Records results from the GDScript rules so the server port can be checked against them.
## Run: godot --headless --path SpinCentral --script res://tests/make_vectors.gd
## Writes: server/functions/test/vectors.json  (then: cd server/functions; npm test)

const T0 := 1765238400


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var out := {"volt": [], "magma": [], "economy": [], "xp": [], "names": {}, "missions": [], "uk": [], "rivals": [], "tiers": [], "check_name": {}, "mastery": [], "bet_index": []}

	# 1. Raw Volt Grid spins from random states and grids.
	for n in 300:
		var st := VoltMath.new_state()
		for i in VoltMath.CELLS:
			st["charges"][i] = rng.randi_range(0, 3) if rng.randf() < 0.4 else 0
		if rng.randf() < 0.25:
			st["free_total"] = rng.randi_range(VoltMath.OVERLOAD_SPINS, VoltMath.MAX_FREE_SPINS)
			st["free_spins"] = rng.randi_range(1, st["free_total"])
			st["free_win"] = rng.randi_range(0, 5000)
		var bet: int = VoltMath.BETS.pick_random()
		var grid := VoltMath.random_grid(rng)
		if n % 10 == 0:
			grid = []
			for i in VoltMath.CELLS:
				grid.append(VoltMath.BOLT if rng.randf() < 0.6 else VoltMath.WILD)
		elif n % 5 == 0:
			for k in rng.randi_range(3, 5): # plenty of trigger and retrigger cases
				grid[rng.randi_range(0, VoltMath.CELLS - 1)] = VoltMath.WILD
		var input := {"bet": bet, "state": st.duplicate(true), "grid": grid.duplicate()}
		var r := VoltMath.spin(bet, st, rng, grid)
		out["volt"].append({"input": input, "output": r.duplicate(true)})

	# 1b. Magma Vaults spins: plenty of Vault Locks, wheel spins and Gold Vaults, plus ordinary spins.
	var locks := 0
	var wheels := 0
	var golds := 0
	var plain := 0
	var sd := 1
	while locks < 150 or wheels < 150 or golds < 25 or plain < 150:
		sd += 7919
		var mbet: int = VoltMath.BETS[sd % VoltMath.BETS.size()]
		var mr := MagmaMath.spin(mbet, sd)
		var keep := false
		var has_wheel: bool = not mr["wheel"].is_empty()
		if mr["triggered"] and mr["lock"]["gold"] and golds < 25:
			golds += 1
			keep = true
		elif has_wheel and wheels < 150:
			wheels += 1
			keep = true
		elif mr["triggered"] and locks < 150:
			locks += 1
			keep = true
		elif not mr["triggered"] and not has_wheel and plain < 150:
			plain += 1
			keep = true
		if keep:
			out["magma"].append({"bet": mbet, "seed": sd, "output": mr})
	for edge in [0, -5, 1, 2147483646, 2147483647, 99999999999]:
		out["magma"].append({"bet": 100, "seed": edge, "output": MagmaMath.spin(100, edge)})

	# 2. Economy scenarios: sequences of actions over several days.
	for uid in ["a1b2c3", "ZXyw9876", "guest-42"]:
		var p := Economy.sanitize_profile(null, uid, T0)
		var now := T0
		var steps := []
		for k in 120:
			now += rng.randi_range(0, 30000)
			var action := "spin"
			var args := {}
			var roll := rng.randf()
			if roll < 0.08:
				action = "claim_daily"
			elif roll < 0.16:
				action = "claim_mission"
				var list: Array = p["missions"]["list"]
				args = {"id": list.pick_random()["id"] if not list.is_empty() else "none"}
			elif roll < 0.2:
				action = "claim_topup"
			elif roll < 0.22:
				action = "set_coins"
				args = {"coins": rng.randi_range(0, 400)}
			elif roll < 0.25:
				action = "profile"
			elif roll < 0.31:
				action = "ad"
			elif roll < 0.33:
				action = "buy"
				var ids := ["sc.coins.40k", "sc.coins.140k", "sc.coins.260k", "sc.coins.600k", "sc.coins.1400k", "sc.coins.fake"]
				args = {"product_id": ids.pick_random()}
			elif roll < 0.37:
				action = "join_board"
				args = {"machine": "volt_grid" if rng.randf() < 0.85 else "nope"}
			elif roll < 0.39:
				action = "buy_cosmetic"
				args = {"id": ["crimson", "emerald", "violet", "prismatic", "fake", "teal"].pick_random()}
			elif roll < 0.41:
				action = "equip_cosmetic"
				args = {"machine": "volt_grid", "id": ["teal", "crimson", "emerald", "gold"].pick_random()}
			elif roll < 0.43:
				action = "set_name"
				args = {"name": ["Volt_Queen", "ab", "Sh1t", "Neon42", "9lives", "Spin_Fan"].pick_random()}
			elif roll < 0.46:
				action = "claim_week"
				args = {"places": {"volt_grid": {"rank": rng.randi_range(1, 40), "total": rng.randi_range(20, 60)}}}
			elif roll < 0.5:
				action = "spin" # Magma Vaults opens at level 5: refused until then
				args = {"machine": "magma_vaults", "bet_index": rng.randi_range(0, 2), "forced_seed": rng.randi_range(1, 2147483646)}
			else:
				var g := VoltMath.random_grid(rng)
				if rng.randf() < 0.15:
					for i in [0, 1, 2, 3, 4, 5, 6]:
						g[i] = VoltMath.HEX
				args = {"machine": "volt_grid", "bet_index": rng.randi_range(0, 4), "forced_grid": g}
			var res: Dictionary
			if action == "set_coins":
				p["coins"] = args["coins"]
				res = {"ok": true}
			elif action == "ad":
				res = Economy.grant_ad_reward(p, now)
			elif action == "buy":
				res = Economy.grant_purchase(p, args["product_id"])
			elif action == "set_name":
				Economy.refresh(p, uid, now)
				res = Economy.choose_name(p, args["name"], now)
			elif action == "claim_week":
				Economy.refresh(p, uid, now)
				res = Economy.claim_week(p, args["places"])
			else:
				res = Economy.handle(action, p, args, uid, now, rng, true)
			steps.append({"action": action, "args": args.duplicate(true), "now": now, "result": res.duplicate(true), "profile": p.duplicate(true)})
		out["economy"].append({"uid": uid, "start": T0, "steps": steps})

	# Magma Vaults player: locked below level 5, then a long session with features.
	var pm := Economy.sanitize_profile(null, "magma-1", T0)
	var m_steps := []
	var mnow := T0
	var seeds := []
	var probe := 1
	while seeds.size() < 12:
		probe += 104729
		var rr := MagmaMath.spin(100, probe)
		if rr["triggered"] or not rr["wheel"].is_empty():
			seeds.append(probe)
	for k in 90:
		mnow += rng.randi_range(5, 4000)
		var action := "spin"
		var args := {"machine": "magma_vaults", "bet_index": rng.randi_range(0, 3), "forced_seed": seeds[k % seeds.size()] if k % 4 == 0 else rng.randi_range(1, 2147483646)}
		if k == 0 or k == 3:
			action = "join_board"
			args = {"machine": "magma_vaults"}
		elif k == 2:
			action = "set_level"
			args = {"level": 6}
		elif k == 4:
			action = "set_coins"
			args = {"coins": 400000}
		elif k % 17 == 0:
			args["machine"] = "volt_grid"
			args.erase("forced_seed")
			args["forced_grid"] = VoltMath.random_grid(rng)
		var res: Dictionary
		if action == "set_coins":
			pm["coins"] = args["coins"]
			res = {"ok": true}
		elif action == "set_level":
			pm["level"] = args["level"]
			res = {"ok": true}
		else:
			res = Economy.handle(action, pm, args, "magma-1", mnow, rng, true)
		m_steps.append({"action": action, "args": args.duplicate(true), "now": mnow, "result": res.duplicate(true), "profile": pm.duplicate(true)})
	out["economy"].append({"uid": "magma-1", "start": T0, "steps": m_steps})

	# Progression player: banners, mastery rewards and tokens, weekly missions, club Spinoff
	# points and rank XP bonus, gifts and Spinoff claims, over a few weeks.
	var pp := Economy.sanitize_profile(null, "prog-7", T0)
	var p_steps := []
	var pnow := T0
	for k in 420:
		pnow += rng.randi_range(5, 9000)
		var action := "spin"
		var args := {}
		var roll := rng.randf()
		if k == 0:
			action = "set_level"
			args = {"level": 12}
		elif k == 1:
			action = "set_coins"
			args = {"coins": 3000000}
		elif roll < 0.04:
			action = "set_club"
			args = {"club": [{}, {"id": "club_A1", "name": "Neon Crew", "tag": "NEON", "rank": 3}, {"id": "zz-9", "name": "Zed", "tag": "ZZ", "rank": 6}].pick_random()}
		elif roll < 0.08:
			action = "set_banner"
			var ach: Array = pp["achievements"]
			var badges := []
			for n in rng.randi_range(0, 4):
				badges.append(ach.pick_random() if not ach.is_empty() and rng.randf() < 0.85 else "fake")
			args = {"bg": ["night", "volt", "magma", "aurora", "galaxy", "royal", "crest", "legend", "nope"].pick_random(), "badges": badges}
			if rng.randf() < 0.6:
				args["frame"] = ["basic", "neon", "gold", "frost", "volt", "flame", "crown", "club", "halo", "nope", ""].pick_random()
			if rng.randf() < 0.6:
				args["title"] = ["newcomer", "spinner", "regular", "high_roller", "lucky", "volt_master", "team_player", "nope", ""].pick_random()
		elif roll < 0.13:
			action = "claim_mastery"
			args = {"machine": ["volt_grid", "magma_vaults", "x"].pick_random()}
			if rng.randf() < 0.7:
				args["level"] = rng.randi_range(1, 11)
			else:
				args["challenge"] = ["features", "big", "won", "nope"].pick_random()
		elif roll < 0.17:
			action = "claim_weekly"
			var wl: Array = pp["weekly_missions"]["list"]
			args = {"id": wl.pick_random()["id"] if not wl.is_empty() else "none"}
		elif roll < 0.21:
			action = "gift_send"
			args = {"to": ["friend-1", "friend-2", "friend-3", "prog-7", ""].pick_random() + ("" if rng.randf() < 0.5 else str(rng.randi_range(0, 12)))}
		elif roll < 0.24:
			action = "gift_open"
			args = {"count": rng.randi_range(0, 9)}
		elif roll < 0.27:
			action = "claim_spinoff"
			args = {"won": rng.randf() < 0.5}
		elif roll < 0.3:
			action = "claim_daily"
		elif roll < 0.42:
			args = {"machine": "magma_vaults", "bet_index": rng.randi_range(0, 4), "forced_seed": rng.randi_range(1, 2147483646), "use_token": rng.randf() < 0.3}
		else:
			args = {"machine": "volt_grid", "bet_index": rng.randi_range(0, 4), "forced_grid": VoltMath.random_grid(rng), "use_token": rng.randf() < 0.25}
		var res: Dictionary
		match action:
			"set_coins":
				pp["coins"] = args["coins"]
				res = {"ok": true}
			"set_level":
				pp["level"] = args["level"]
				res = {"ok": true}
			"set_club":
				Economy.refresh(pp, "prog-7", pnow)
				var cd: Dictionary = args["club"]
				var info := Economy.new_club_info()
				info["best_rank"] = pp["club"]["best_rank"]
				if not cd.is_empty():
					info["id"] = cd["id"]
					info["name"] = cd["name"]
					info["tag"] = cd["tag"]
					info["rank"] = cd["rank"]
					info["best_rank"] = maxi(int(info["best_rank"]), int(cd["rank"]))
				pp["club"] = info
				res = {"ok": true}
			"gift_send":
				Economy.refresh(pp, "prog-7", pnow)
				res = Economy.send_gift(pp, args["to"], "prog-7", pnow)
			"gift_open":
				Economy.refresh(pp, "prog-7", pnow)
				res = Economy.open_gifts(pp, args["count"], pnow)
			"claim_spinoff":
				Economy.refresh(pp, "prog-7", pnow)
				res = Economy.claim_spinoff(pp, {"won": args["won"]})
			_:
				res = Economy.handle(action, pp, args, "prog-7", pnow, rng, true)
		p_steps.append({"action": action, "args": args.duplicate(true), "now": pnow, "result": res.duplicate(true), "profile": pp.duplicate(true)})
	out["economy"].append({"uid": "prog-7", "start": T0, "steps": p_steps})

	# Ad cap: 7 ads in one day (2 must be refused), then one the next day.
	var pa := Economy.sanitize_profile(null, "adcap", T0)
	var ad_steps := []
	for k in 8:
		var t := T0 + k * 60 + (86400 if k == 7 else 0)
		var r := Economy.grant_ad_reward(pa, t)
		ad_steps.append({"action": "ad", "args": {}, "now": t, "result": r.duplicate(true), "profile": pa.duplicate(true)})
	out["economy"].append({"uid": "adcap", "start": T0, "steps": ad_steps})

	# 3. Small helpers.
	for lv in range(1, 81):
		out["xp"].append(Economy.xp_needed(lv))
	for uid in ["a1b2c3", "ZXyw9876", "guest-42", "x", "LongFirebaseUid0123456789abcdef"]:
		out["names"][uid] = Economy.guest_name(uid)
		for day in [0, 20431, 20432, 20500]:
			out["missions"].append({"uid": uid, "day": day, "list": Economy.roll_missions(uid, day)})

	# 4. UK weeks (summer time included), rivals, reward tiers, names, mastery.
	var t := 1735689600 # 1 Jan 2025
	while t < 1924992000: # 1 Jan 2031
		out["uk"].append({"t": t, "offset": Economy.uk_offset(t), "week": Economy.week_of(t), "start": Economy.week_starts_at(Economy.week_of(t))})
		t += rng.randi_range(3600, 9 * 86400)
	for w in [2900, 2950, 3001]:
		for mid in ["volt_grid", "orbit"]:
			for n in [0, 7, 30]:
				var rs := Economy.rivals(w, mid, n)
				var pts := []
				for r in rs:
					for h in [0, 13, 50, 99, 150, 167, 170]:
						pts.append(Economy.rival_points(r, w, Economy.week_starts_at(w) + h * 3600 + 1234))
				out["rivals"].append({"week": w, "machine": mid, "count": n, "list": rs, "points": pts})
	for n in [0, 1, 10, 333, 500, 999, 1000, 4000]:
		out["rivals"].append({"players": n, "count": Economy.rival_count(n)})
	for total in [1, 4, 9, 20, 31, 100]:
		for rank in range(0, total + 2):
			out["tiers"].append([rank, total, Economy.reward_tier(rank, total)])
	for nm in ["Volt_Queen", "ab", "abc", "Sh1tHead", "Spin_Admin", "9lives", "Bad Name", "ThisNameIsWayTooLong", "n4z1", "Peacock", "x_y_z", "Fuk_U", "ok_name_16_chars"]:
		out["check_name"][nm] = Economy.check_name(nm)
	for sp in [0, 49, 50, 149, 150, 9000, 20000]:
		out["mastery"].append([sp, Economy.mastery_level(sp)])
	for lv in [1, 3, 6, 10, 15, 20, 30, 40]:
		for ms in [1, 2, 3, 5, 8, 10]:
			out["bet_index"].append([lv, ms, Economy.unlocked_bet_index(lv, ms)])

	var path := ProjectSettings.globalize_path("res://").path_join("../server/functions/test/vectors.json").simplify_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("wrote %s" % path)
	quit()
