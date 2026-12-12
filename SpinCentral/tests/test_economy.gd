extends SceneTree
## Economy rule tests. Exit code 0 = all passed.
## Run: godot --headless --path SpinCentral --script res://tests/test_economy.gd

const T0 := 1765238400 # 2025-12-09 00:00 UTC
const UID := "testUid123"

var _fails := 0
var _passes := 0


func check(cond: bool, name: String) -> void:
	if cond:
		_passes += 1
	else:
		_fails += 1
		printerr("FAIL: " + name)


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	var p := Economy.new_profile(UID, T0)
	Economy.refresh(p, UID, T0)
	check(p["coins"] == Economy.STARTING_COINS, "starting coins")
	check(p["missions"]["list"].size() == 3, "three missions rolled")
	check(Economy.roll_missions(UID, 100) == Economy.roll_missions(UID, 100), "missions deterministic")
	check(Economy.guest_name(UID) == p["name"] and p["name"].split(" ").size() == 3, "guest name")

	# Levels get steadily harder.
	for lv in range(1, 40):
		check(Economy.xp_needed(lv + 1) > Economy.xp_needed(lv), "level %d+1 needs more XP" % lv)
	check(Economy.xp_needed(20) > 3 * Economy.xp_needed(10), "late levels much harder")

	# Weekly boards: points only after entering, more for bigger bets, two boards at most.
	var pb := Economy.new_profile("boards", T0)
	pb["level"] = 30
	var sp := Economy.spin(pb, "volt_grid", 0, rng, VoltMath.random_grid(rng), T0)
	check(sp["ok"] and int(sp["points"]) == 0, "no points before entering")
	check(Economy.join_board(pb, "volt_grid")["ok"], "enter board")
	sp = Economy.spin(pb, "volt_grid", 2, rng, VoltMath.random_grid(rng), T0 + 5)
	check(int(sp["points"]) == 30, "500 bet = 30 points")
	check(int(pb["weekly"]["boards"]["volt_grid"]) == 30, "points saved")
	Economy.refresh(pb, "boards", Economy.week_starts_at(Economy.week_of(T0) + 1) + 10)
	check(pb["last_week"]["boards"]["volt_grid"] == 30 and not pb["last_week"]["claimed"], "finished week waits to be claimed")
	check(pb["weekly"]["boards"].is_empty(), "new week starts empty")
	var cw := Economy.claim_week(pb, {"volt_grid": {"rank": 3, "total": 31}})
	check(cw["ok"] and cw["reward"] == int(Economy.BOARD_REWARDS[1]["coins"]) and cw["xp"] == 5000, "rank 3 pays the #2-5 reward")
	check(not Economy.claim_week(pb, {"volt_grid": {"rank": 3, "total": 31}})["ok"], "claimed once")
	check(Economy.reward_tier(1, 50) == 0 and Economy.reward_tier(5, 50) == 1 and Economy.reward_tier(6, 60) == 2 and Economy.reward_tier(40, 50) == 5, "reward tiers")

	# Bets need level and mastery.
	check(Economy.unlocked_bet_index(30, 1) == 2, "mastery 1 caps at 500")
	check(Economy.unlocked_bet_index(1, 10) == 2, "level 1 caps at 500")
	check(Economy.unlocked_bet_index(30, 10) == VoltMath.BETS.size() - 1, "level 30 + mastery 10 opens everything")
	check(Economy.spin(Economy.new_profile("m", T0), "volt_grid", 3, rng, [], T0)["error"] == "bet_locked", "1,000 bet locked for new player")

	# Styles and names.
	var ps := Economy.new_profile("style", T0)
	check(Economy.buy_cosmetic(ps, "crimson", T0)["error"] == "level_locked", "style needs level")
	ps["level"] = 2
	check(Economy.buy_cosmetic(ps, "crimson", T0)["ok"] and ps["coins"] == Economy.STARTING_COINS - 25000, "buy style")
	check(Economy.equip_cosmetic(ps, "volt_grid", "crimson")["ok"] and ps["cosmetics"]["equipped"]["volt_grid"] == "crimson", "use style")
	check(Economy.equip_cosmetic(ps, "volt_grid", "gold")["error"] == "not_owned", "can't use unowned style")
	check(Economy.check_name("NeonFox42") == "" and Economy.check_name("F_u_c_k") == "name_blocked" and Economy.check_name("ab") == "name_length" and Economy.check_name("a b") == "name_chars", "name checks")
	check(Economy.choose_name(ps, "NeonFox42", T0)["ok"] and Economy.choose_name(ps, "Other", T0 + 60)["error"] == "name_cooldown", "name cooldown")

	# UK week starts: winter Monday 00:00 UTC, summer Sunday 23:00 UTC.
	check(Economy.week_starts_at(Economy.week_of(1768435200)) == 1768176000, "winter week start") # 15 Jan 2026 -> Mon 12 Jan
	check(Economy.week_starts_at(Economy.week_of(1784073600)) == 1783897200, "summer week start") # 15 Jul 2026 -> Sun 12 Jul 23:00 UTC

	# Daily streak: day 1, 2, claim twice same day fails, one missed day a week is forgiven,
	# a longer gap resets. Rewards are in bet units (250 coins at level 1).
	var unit := Economy.bet_unit(1)
	check(unit == 250 and Economy.bet_unit(10) == 2500 and Economy.bet_unit(20) == 10000, "bet units grow with level")
	var r := Economy.claim_daily(p, T0 + 100)
	check(r["ok"] and r["reward"] == Economy.DAILY_BETS[0] * unit and p["daily"]["streak"] == 1, "daily day 1")
	check(not Economy.claim_daily(p, T0 + 200)["ok"], "daily only once a day")
	r = Economy.claim_daily(p, T0 + Economy.DAY_SEC + 5)
	check(r["ok"] and r["reward"] == Economy.DAILY_BETS[1] * unit and p["daily"]["streak"] == 2, "daily day 2")
	r = Economy.claim_daily(p, T0 + Economy.DAY_SEC * 3 + 5)
	check(r["ok"] and p["daily"]["streak"] == 3 and r["reward"] == Economy.DAILY_BETS[2] * unit, "one missed day is forgiven")
	r = Economy.claim_daily(p, T0 + Economy.DAY_SEC * 6 + 5)
	check(r["ok"] and p["daily"]["streak"] == 1 and r["reward"] == Economy.DAILY_BETS[0] * unit, "a longer gap resets the streak")
	for d in range(7, 16):
		r = Economy.claim_daily(p, T0 + Economy.DAY_SEC * d + 5)
	check(p["achievements"].has("streak7"), "7-day streak achievement")
	check(p["daily"]["streak"] == 10 and r["reward"] == Economy.DAILY_BETS[6] * unit, "day 8 on pays the day 7 reward")

	# Spin with a forced win: coins, xp, stats, missions and achievements move.
	var q := Economy.new_profile(UID, T0)
	q["missions"] = {"day": Economy.day_of(T0), "list": [{"id": "spins25", "progress": 24, "claimed": false}, {"id": "cluster7", "progress": 0, "claimed": false}, {"id": "big10", "progress": 0, "claimed": false}]}
	var win_grid := [5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 0, 1, 2, 3, 4] # 10 bolts touching (12.5x)
	var s := Economy.handle("spin", q, {"machine": "volt_grid", "bet_index": 1, "forced_grid": win_grid}, UID, T0, rng, true)
	check(s["ok"], "spin ok")
	var win: int = s["spin"]["total_win"]
	check(win > 0, "forced grid wins")
	var ach_extra: int = s["extra"]
	check(q["coins"] == Economy.STARTING_COINS - 250 + win + ach_extra, "wallet maths")
	check(s["achievements"].has("first_win") and s["achievements"].has("cluster8"), "achievements granted")
	check(s["missions_done"].has("spins25") and s["missions_done"].has("cluster7") and s["missions_done"].has("big10"), "missions completed")
	check(q["stats"]["spins"] == 1 and q["xp"] == 25, "stats and xp")
	var before: int = q["coins"]
	check(Economy.claim_mission(q, "spins25")["ok"] and q["coins"] == before + 8 * unit, "claim mission")
	check(not Economy.claim_mission(q, "spins25")["ok"], "mission claims once")
	check(Economy.claim_mission(q, "nope")["error"] == "unknown_mission", "unknown mission")

	# Forced grids are ignored unless explicitly allowed (the server never allows them).
	var z := Economy.new_profile(UID, T0)
	var s2 := Economy.handle("spin", z, {"machine": "volt_grid", "bet_index": 1, "forced_grid": win_grid}, UID, T0, rng, false)
	check(s2["ok"] and s2["spin"]["grid"] != win_grid or s2["spin"]["total_win"] != win, "forced grid ignored by default")

	# Bets: locked above level, refused when broke.
	var b := Economy.new_profile(UID, T0)
	check(Economy.spin(b, "volt_grid", 5, rng, [], T0)["error"] == "bet_locked", "bet locked by level")
	check(Economy.spin(b, "slots_x", 0, rng, [], T0)["error"] == "unknown_machine", "unknown machine")
	b["coins"] = 50
	check(Economy.spin(b, "volt_grid", 0, rng, [], T0)["error"] == "not_enough_coins", "not enough coins")

	# Top-up only when broke, with cooldown.
	check(Economy.claim_topup(Economy.new_profile(UID, T0), T0)["error"] == "not_needed", "no top-up when you have coins")
	check(Economy.claim_topup(b, T0)["ok"] and b["coins"] == 50 + Economy.topup_amount(1), "top-up when broke")
	b["coins"] = 0
	check(Economy.claim_topup(b, T0 + 60)["error"] == "cooldown", "top-up cooldown")

	# Levels.
	var l := Economy.new_profile(UID, T0)
	var res := {"levels": [], "achievements": [], "missions_done": [], "extra": 0}
	Economy._add_xp(l, Economy.xp_needed(1) + Economy.xp_needed(2), res)
	check(l["level"] == 3 and res["levels"] == [2, 3], "multi level-up")
	check(res["level_coins"] == Economy.level_up_coins(2) + Economy.level_up_coins(3) and l["coins"] == Economy.STARTING_COINS + res["level_coins"], "levelling up pays coins")
	check(Economy.unlocked_bet_index(1) == 2 and Economy.unlocked_bet_index(10) == 5, "bet unlocks")

	# Sanitising: Stage 1 saves upgrade, junk is dropped.
	var old := {"coins": 1234.0, "level": 4.0, "xp": 10.0, "machines": {"volt_grid": {"bet_index": 2, "bets": {"250": {"meter": 30.0, "charges": []}}, "grid": [1, 2]}}, "stats": {"spins": 9.0}}
	var up := Economy.sanitize_profile(old, UID, T0)
	check(up["coins"] == 1234 and up["level"] == 4 and up["machines"]["volt_grid"]["bets"].has("250") and not up["machines"]["volt_grid"]["bets"]["250"].has("meter"), "stage 1 save upgrades")
	var junk := Economy.sanitize_profile({"coins": -5, "achievements": ["first_win", "hack", "first_win"], "missions": {"day": 1, "list": [{"id": "spins25", "progress": 999}, {"id": "bad"}]}}, UID, T0)
	check(junk["coins"] == 0 and junk["achievements"] == ["first_win"] and junk["missions"]["list"].size() == 1 and junk["missions"]["list"][0]["progress"] == 25, "junk sanitised")

	# Weeks start on Monday.
	check(Economy.week_of(4 * Economy.DAY_SEC) == Economy.week_of(10 * Economy.DAY_SEC) and Economy.week_of(3 * Economy.DAY_SEC) != Economy.week_of(4 * Economy.DAY_SEC), "week boundary is Monday")

	# Rewarded ads: capped per day, reset next day.
	var ap := Economy.new_profile(UID, T0)
	for i in Economy.AD_DAILY_CAP:
		Economy.grant_ad_reward(ap, T0 + i)
	check(ap["coins"] == Economy.STARTING_COINS + Economy.ad_reward(1) * Economy.AD_DAILY_CAP, "ad rewards add up")
	check(Economy.grant_ad_reward(ap, T0 + 100).get("error") == "ad_limit" and Economy.ads_left(ap, T0) == 0, "ad cap enforced")
	check(Economy.ads_left(ap, T0 + Economy.DAY_SEC) == Economy.AD_DAILY_CAP and Economy.grant_ad_reward(ap, T0 + Economy.DAY_SEC)["ok"], "ad cap resets daily")

	# Coin packs.
	var bp := Economy.new_profile(UID, T0)
	check(Economy.grant_purchase(bp, "sc.coins.140k")["reward"] == 140000 and bp["coins"] == Economy.STARTING_COINS + 140000 and bp["purchases"]["count"] == 1, "coin pack grants coins")
	check(Economy.grant_purchase(bp, "free.money").get("error") == "unknown_product" and bp["purchases"]["count"] == 1, "unknown product refused")
	var tampered := Economy.sanitize_profile({"ads": {"day": 5, "count": 99}, "purchases": {"count": -3, "coins": "x"}}, UID, T0)
	check(tampered["ads"]["count"] == Economy.AD_DAILY_CAP and tampered["purchases"]["count"] == 0, "ad and purchase data sanitised")

	# Purchase account token matches the server (values from server/functions/test/tokens.json).
	check(Economy.account_token("abc") == "2a0782bf-4a72-43c8-a457-cbc1aa0930f1" and Economy.account_token("player-1") == "29f44565-f918-4a78-a4e7-d9f199936a9a", "account token matches server")

	# Magma Vaults: opens at level 5, the same seed always gives the same spin, results stay in bounds.
	var mp := Economy.new_profile("magma", T0)
	mp["coins"] = 1000000
	check(Economy.spin(mp, "magma_vaults", 0, rng, [], T0).get("error") == "machine_locked", "magma locked below level 5")
	check(Economy.join_board(mp, "magma_vaults").get("error") == "machine_locked", "magma board locked below level 5")
	mp["level"] = 5
	var ms := Economy.spin(mp, "magma_vaults", 1, rng, [], T0 + 10)
	check(ms["ok"] and int(mp["machines"]["magma_vaults"]["spins"]) == 1 and int(mp["machines"]["magma_vaults"]["seed"]) > 0, "magma spin stores spins and seed")
	check(MagmaMath.spin(250, 12345) == MagmaMath.spin(250, 12345), "magma spins deterministic")
	var seen_lock := false
	var seen_wheel := false
	var bounded := true
	for k in 6000:
		var mr := MagmaMath.spin(100, 1 + k * 7919)
		bounded = bounded and int(mr["total_win"]) <= 100 * MagmaMath.MAX_WIN_X and int(mr["total_win"]) == int(mr["line_win"]) + int(mr["feature_win"])
		if mr["triggered"]:
			seen_lock = true
			var L: Dictionary = mr["lock"]
			var filled := 0
			for t in L["tiers"]:
				filled += 1 if int(t) > 0 else 0
			var frames: Array = L["frames"]
			bounded = bounded and (L["grand"] == (filled == MagmaMath.CELLS)) and (L["grand"] or (not frames.is_empty() and int(frames[-1]["respins"]) == 0))
		if not mr["wheel"].is_empty():
			seen_wheel = true
	check(bounded, "magma wins add up, stay under the cap, and Grand means a full board")
	check(seen_lock and seen_wheel, "magma features occur")
	var jr: Variant = MagmaMath.normalize_result(JSON.parse_string(JSON.stringify(MagmaMath.spin(100, 777))))
	check(jr == MagmaMath.spin(100, 777), "magma result survives JSON")

	# 18+ date-of-birth check.
	var today := {"year": 2026, "month": 12, "day": 9}
	check(AgeCheck.check(2008, 12, 9, today) == "ok", "18 today is allowed")
	check(AgeCheck.check(2008, 12, 10, today) == "under_age", "18 tomorrow is refused")
	check(AgeCheck.check(2015, 1, 1, today) == "under_age", "child refused")
	check(AgeCheck.check(1990, 2, 30, today) == "bad_date" and AgeCheck.check(2030, 1, 1, today) == "bad_date", "impossible dates refused")
	check(AgeCheck.check(2000, 2, 29, today) == "ok" and AgeCheck.check(2001, 2, 29, today) == "bad_date", "leap years handled")

	# Welcome bonus: a new player's 6th Volt Grid spin lands Overload, once.
	var wp := Economy.new_profile(UID, T0)
	var welcomed := -1
	for i in 8:
		var ws := Economy.spin(wp, "volt_grid", 0, rng, [], T0)
		if ws.get("welcome", false):
			welcomed = i
			check(ws["spin"]["triggered"], "welcome spin triggers Overload")
	check(welcomed == Economy.WELCOME_SPIN - 1 and wp["welcome_done"], "welcome Overload on spin 6")
	check(Economy.sanitize_profile({"coins": 5}, UID, T0)["welcome_done"], "older players don't get the welcome spin")

	# Tiny bets don't farm mastery, board points or missions.
	var gp := Economy.new_profile(UID, T0)
	gp["level"] = 20
	gp["machines"]["volt_grid"] = {"bets": {}, "grid": [], "spins": 30000}
	check(not Economy.spin_counts(20, 10, 0) and Economy.spin_counts(20, 10, Economy.unlocked_bet_index(20, 10) - 2), "only bets near the top count")
	var gs := Economy.spin(gp, "volt_grid", 0, rng, [], T0)
	check(gs["ok"] and not gs["counts"] and gs["points"] == 0 and gp["machines"]["volt_grid"]["spins"] == 30000, "min bet at level 20 earns no mastery or points")

	# Missions only for open machines; Magma missions progress on Magma.
	for d in 40:
		for m in Economy.roll_missions(UID, d, 1):
			check(not Economy.mission_template(m["id"]).has("machine") or Economy.mission_template(m["id"])["machine"] == "volt_grid", "no Magma missions before level 5")
	var mg := Economy.new_profile(UID, T0)
	mg["level"] = 5
	mg["missions"] = {"day": Economy.day_of(T0), "list": [{"id": "magma30", "progress": 0, "claimed": false}, {"id": "cores15", "progress": 0, "claimed": false}, {"id": "wheel1", "progress": 0, "claimed": false}]}
	var mgs := Economy.spin(mg, "magma_vaults", 0, rng, [], T0)
	check(mgs["ok"] and mg["missions"]["list"][0]["progress"] == 1, "Magma spins count for Magma missions")

	# Packs grow with level; starter pack once, with free spins.
	var stp := Economy.new_profile(UID, T0)
	stp["level"] = 12
	var ssr := Economy.grant_purchase(stp, "sc.starter")
	check(ssr["reward"] == Economy.STARTER_BETS * Economy.bet_unit(12) and Economy.tokens(stp, "volt_grid") == Economy.STARTER_TOKENS and stp["purchases"]["starter"], "starter pack")
	check(Economy.grant_purchase(stp, "sc.coins.140k")["reward"] == 140000 * 4, "packs scale with level")

	# Featured style: only in its week, priced in bet units.
	var fsp := Economy.new_profile(UID, T0)
	var feat := Economy.featured_style(T0)
	var other: String = Economy.FEATURED[(Economy.FEATURED.find(feat) + 1) % Economy.FEATURED.size()]
	check(Economy.buy_cosmetic(fsp, other, T0)["error"] == "not_featured", "off-week style can't be bought")
	var fsr := Economy.buy_cosmetic(fsp, feat, T0)
	check(fsr["ok"] and fsr["price"] == Economy.FEATURED_BETS * Economy.bet_unit(1), "featured style bought")

	# Starter Mission: level 5, once, coins plus Magma free spins.
	var smp := Economy.new_profile(UID, T0)
	check(Economy.claim_starter_mission(smp)["error"] == "not_ready", "starter mission waits for level 5")
	smp["level"] = Economy.STARTER_MISSION_LEVEL
	var c0 := int(smp["coins"])
	var smr := Economy.claim_starter_mission(smp)
	check(smr["ok"] and int(smp["coins"]) == c0 + Economy.STARTER_MISSION_COINS and Economy.tokens(smp, MagmaMath.MACHINE_ID) == Economy.STARTER_MISSION_TOKENS, "starter mission pays")
	check(Economy.claim_starter_mission(smp)["error"] == "already_claimed", "starter mission pays once")
	check(Economy.sanitize_profile({"level": 9}, UID, T0)["starter_mission"] == false, "old profiles keep the mission")

	# Gifts: three people a day, no XP for the sender.
	var gfp := Economy.new_profile(UID, T0)
	var gfxp := int(gfp["xp"])
	for to in ["fa", "fb", "fc"]:
		check(Economy.send_gift(gfp, to, UID, T0)["ok"], "gift to " + to)
	check(int(gfp["xp"]) == gfxp and int(gfp["level"]) == 1, "sending gifts earns no XP")
	check(Economy.send_gift(gfp, "fd", UID, T0)["error"] == "gift_limit", "only three gifts a day")
	check(Economy.send_gift(gfp, "fd", UID, T0 + Economy.DAY_SEC)["ok"], "three more the next day")

	# Profile pictures: unlocked ones only, kept when other parts of the banner change.
	var picp := Economy.new_profile(UID, T0)
	check(picp["banner"]["pic"] == "initial", "everyone starts with their initial")
	check(Economy.set_banner(picp, "night", [], "", "", "ruby")["ok"] and picp["banner"]["pic"] == "ruby", "level 1 picture")
	check(Economy.set_banner(picp, "night", [], "", "", "rocket")["error"] == "pic_locked", "level 20 picture locked")
	check(Economy.set_banner(picp, "night", [], "", "", "nope")["error"] == "unknown_pic", "unknown picture")
	check(Economy.set_banner(picp, "night", [])["ok"] and picp["banner"]["pic"] == "ruby", "changing the background keeps the picture")
	picp["level"] = 20
	check(Economy.set_banner(picp, "night", [], "", "", "rocket")["ok"], "rocket opens at level 20")
	check(Economy.sanitize_profile({"banner": {"bg": "night", "pic": "crown"}}, UID, T0)["banner"]["pic"] == "crown", "saved picture loads")
	check(Economy.sanitize_profile({"banner": {"bg": "night", "pic": "zzz"}}, UID, T0)["banner"]["pic"] == "initial", "bad picture ignored")

	print("Economy tests: %d passed, %d failed" % [_passes, _fails])
	quit(1 if _fails > 0 else 0)
