class_name Economy
extends RefCounted
## Player economy rules: wallet, XP and levels, daily rewards, missions, achievements, top-ups.
##
## This GDScript file is the reference version, used by the offline backend.
## server/functions/src/economy.js is a line-for-line port that runs on Firebase.
## tests/make_vectors.gd writes expected results that the server tests check against,
## so the two can't drift apart. Change one, change the other, then re-run both tests.
##
## All functions take a profile Dictionary, change it in place and return a result.

const VERSION := 2
const STARTING_COINS := 25000
const TOPUP_AMOUNT := 10000
const TOPUP_COOLDOWN_SEC := 7200
const DAY_SEC := 86400
const WEEK_SEC := 604800
const DAILY_REWARDS := [2000, 3000, 4000, 5000, 6500, 8000, 15000]

## Rewarded ads: only when the player taps "Watch an ad". Capped per day.
## Friend referrals: both players get REFERRAL_BONUS. Needs a verified phone (one per player);
## a code can bring in at most REFERRAL_CAP friends; a new player has REFERRAL_WINDOW_DAYS to use one.
const REFERRAL_BONUS := 50000
const REFERRAL_CAP := 10
const REFERRAL_WINDOW_DAYS := 7
const REF_CODE_LEN := 6
const REF_CODE_CHARS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789" # no 0/O, 1/I/L
const AD_REWARD := 2500
const AD_DAILY_CAP := 5

## Optional coin packs (App Store consumables). Prices come from the App Store at runtime;
## "ref_price" is only the intended UK price point, shown in test builds.
const PRODUCTS := [
	{"id": "sc.coins.40k", "coins": 40000, "name": "Pocket", "ref_price": "£0.99"},
	{"id": "sc.coins.140k", "coins": 140000, "name": "Stack", "ref_price": "£2.99"},
	{"id": "sc.coins.260k", "coins": 260000, "name": "Bag", "ref_price": "£4.99"},
	{"id": "sc.coins.600k", "coins": 600000, "name": "Vault", "ref_price": "£9.99"},
	{"id": "sc.coins.1400k", "coins": 1400000, "name": "Reactor", "ref_price": "£19.99"},
]

## Three missions a day: one from each tier.
const MISSION_POOL := [
	[
		{"id": "spins25", "kind": "spins", "param": 0, "target": 25, "reward": 2000, "text": "Spin 25 times"},
		{"id": "wins10", "kind": "wins", "param": 0, "target": 10, "reward": 2000, "text": "Win 10 spins"},
		{"id": "cluster5x3", "kind": "cluster", "param": 5, "target": 3, "reward": 2500, "text": "Land 3 clusters of 5+"},
	],
	[
		{"id": "mult4x2", "kind": "multiplier", "param": 4, "target": 2, "reward": 4000, "text": "Hit a x4+ multiplier twice"},
		{"id": "cores15", "kind": "cores", "param": 0, "target": 15, "reward": 4000, "text": "Land 15 Volt Cores"},
		{"id": "wild4", "kind": "wild", "param": 0, "target": 4, "reward": 3500, "text": "Win 4 times with a Volt Core"},
		{"id": "cluster7", "kind": "cluster", "param": 7, "target": 1, "reward": 4000, "text": "Land a cluster of 7+"},
	],
	[
		{"id": "big10", "kind": "bigwin", "param": 10, "target": 1, "reward": 7000, "text": "Win 10x your bet in one spin"},
		{"id": "overload1", "kind": "overload", "param": 0, "target": 1, "reward": 8000, "text": "Trigger Overload"},
		{"id": "mult10", "kind": "multiplier", "param": 10, "target": 1, "reward": 7500, "text": "Hit a x10+ multiplier"},
	],
]

const ACHIEVEMENTS := [
	{"id": "first_win", "name": "First Spark", "text": "Win your first spin", "reward": 1000},
	{"id": "cluster8", "name": "Big Link", "text": "Land a cluster of 8+", "reward": 3000},
	{"id": "mult10", "name": "Supercharged", "text": "Hit a x10+ multiplier", "reward": 4000},
	{"id": "overload", "name": "Overloaded", "text": "Trigger Overload", "reward": 5000},
	{"id": "win50x", "name": "Surge", "text": "Win 50x your bet in one spin", "reward": 7500},
	{"id": "spins500", "name": "Regular", "text": "Play 500 spins", "reward": 5000},
	{"id": "level10", "name": "Rising Star", "text": "Reach level 10", "reward": 10000},
	{"id": "streak7", "name": "Full Week", "text": "Claim 7 daily rewards in a row", "reward": 10000},
]

const ADJECTIVES := ["Neon", "Volt", "Pixel", "Turbo", "Cosmic", "Electric", "Lucky", "Nova", "Hyper", "Static", "Prism", "Laser"]
const NOUNS := ["Fox", "Comet", "Spark", "Orbit", "Tiger", "Falcon", "Wave", "Pulse", "Rocket", "Otter", "Panda", "Dragon"]


# ---------------------------------------------------------------- helpers

static func stable_hash(s: String) -> int:
	var h := 7
	for i in s.length():
		h = (h * 31 + s.unicode_at(i)) % 2147483647
	return h


static func day_of(now: int) -> int:
	return floori(now / float(DAY_SEC))


## Weeks start on Monday 00:00 UTC (1 Jan 1970 was a Thursday).
## Unix time the current leaderboard week ends (Monday 00:00 UTC).
static func week_ends_at(now: int) -> int:
	return (week_of(now) + 1) * 7 * DAY_SEC - 3 * DAY_SEC


static func week_of(now: int) -> int:
	return floori((now + 3 * DAY_SEC) / float(WEEK_SEC))


static func xp_needed(level: int) -> int:
	return int(round(500.0 * pow(level, 1.4) / 50.0)) * 50


static func unlocked_bet_index(level: int) -> int:
	var m := 0
	for i in VoltMath.BETS.size():
		if VoltMath.BET_UNLOCK_LEVEL[i] <= level:
			m = i
	return m


static func guest_name(uid: String) -> String:
	var h := stable_hash(uid)
	return "%s %s %d" % [ADJECTIVES[h % 12], NOUNS[floori(h / 12.0) % 12], 100 + floori(h / 144.0) % 900]


static func mission_template(id: String) -> Dictionary:
	for tier in MISSION_POOL:
		for t in tier:
			if t["id"] == id:
				return t
	return {}


## The UUID attached to each App Store purchase (StoreKit appAccountToken). The server checks it
## matches the player, so a receipt can't be redeemed on someone else's account.
## Same formula as server/functions/src/apple.js accountToken().
static func account_token(uid: String) -> String:
	var h := ("spin-central:" + uid).sha256_text()
	return "%s-%s-4%s-a%s-%s" % [h.substr(0, 8), h.substr(8, 4), h.substr(13, 3), h.substr(17, 3), h.substr(20, 12)]


static func product(id: String) -> Dictionary:
	for p in PRODUCTS:
		if p["id"] == id:
			return p
	return {}


static func achievement(id: String) -> Dictionary:
	for a in ACHIEVEMENTS:
		if a["id"] == id:
			return a
	return {}


static func roll_missions(uid: String, day: int) -> Array:
	var s := (stable_hash(uid) + day * 7919) % 2147483646 + 1
	var out := []
	for tier in MISSION_POOL:
		s = (s * 48271) % 2147483647
		var t: Dictionary = tier[s % tier.size()]
		out.append({"id": t["id"], "progress": 0, "claimed": false})
	return out


# ---------------------------------------------------------------- profile

static func new_profile(uid: String, now: int) -> Dictionary:
	return {
		"v": VERSION,
		"coins": STARTING_COINS,
		"level": 1,
		"xp": 0,
		"name": guest_name(uid),
		"created": now,
		"machines": {},
		"stats": {"spins": 0, "wins": 0, "biggest_win": 0, "total_won": 0, "best_x100": 0},
		"weekly": {"week": week_of(now), "best_x100": 0},
		"daily": {"streak": 0, "last_day": -1},
		"missions": {"day": -1, "list": []},
		"achievements": [],
		"last_topup": 0,
		"ads": {"day": -1, "count": 0},
		"purchases": {"count": 0, "coins": 0},
		"social": new_social(),
	}


## Phone link, offers opt-in and friend referrals. Only the server changes these.
static func new_social() -> Dictionary:
	return {"phone_verified": false, "phone_hash": "", "marketing": false, "ref_code": "", "referred": false, "invites": 0, "ref_coins": 0}


## Rebuilds a profile from stored data, keeping only known, valid fields.
## Also upgrades Stage 1 saves.
static func sanitize_profile(d: Variant, uid: String, now: int) -> Dictionary:
	var p := new_profile(uid, now)
	if typeof(d) != TYPE_DICTIONARY:
		return p
	p["coins"] = maxi(0, int(d.get("coins", STARTING_COINS)))
	p["level"] = clampi(int(d.get("level", 1)), 1, 999)
	p["xp"] = maxi(0, int(d.get("xp", 0)))
	if typeof(d.get("name")) == TYPE_STRING and String(d["name"]).length() > 0:
		p["name"] = String(d["name"]).left(24)
	p["created"] = int(d.get("created", now))
	var machines: Variant = d.get("machines")
	if typeof(machines) == TYPE_DICTIONARY and typeof(machines.get(VoltMath.MACHINE_ID)) == TYPE_DICTIONARY:
		var src: Dictionary = machines[VoltMath.MACHINE_ID]
		var m := {"bets": {}, "grid": VoltMath.sanitize_grid(src.get("grid"))}
		if typeof(src.get("bets")) == TYPE_DICTIONARY:
			for b in VoltMath.BETS:
				if src["bets"].has(str(b)):
					m["bets"][str(b)] = VoltMath.sanitize_state(src["bets"][str(b)])
		p["machines"][VoltMath.MACHINE_ID] = m
	var st: Variant = d.get("stats")
	if typeof(st) == TYPE_DICTIONARY:
		for k in p["stats"]:
			p["stats"][k] = maxi(0, int(st.get(k, 0)))
	var wk: Variant = d.get("weekly")
	if typeof(wk) == TYPE_DICTIONARY:
		p["weekly"] = {"week": int(wk.get("week", 0)), "best_x100": maxi(0, int(wk.get("best_x100", 0)))}
	var dl: Variant = d.get("daily")
	if typeof(dl) == TYPE_DICTIONARY:
		p["daily"] = {"streak": maxi(0, int(dl.get("streak", 0))), "last_day": int(dl.get("last_day", -1))}
	var ms: Variant = d.get("missions")
	if typeof(ms) == TYPE_DICTIONARY:
		var list := []
		if typeof(ms.get("list")) == TYPE_ARRAY:
			for item in ms["list"]:
				if typeof(item) == TYPE_DICTIONARY and typeof(item.get("id")) == TYPE_STRING:
					var t := mission_template(item["id"])
					if not t.is_empty():
						list.append({"id": item["id"], "progress": clampi(int(item.get("progress", 0)), 0, int(t["target"])), "claimed": bool(item.get("claimed", false))})
		p["missions"] = {"day": int(ms.get("day", -1)), "list": list}
	var ach: Variant = d.get("achievements")
	if typeof(ach) == TYPE_ARRAY:
		for a in ach:
			if typeof(a) == TYPE_STRING and not achievement(a).is_empty() and not p["achievements"].has(a):
				p["achievements"].append(a)
	p["last_topup"] = int(d.get("last_topup", 0))
	var ads: Variant = d.get("ads")
	if typeof(ads) == TYPE_DICTIONARY:
		p["ads"] = {"day": int(ads.get("day", -1)), "count": clampi(int(ads.get("count", 0)), 0, AD_DAILY_CAP)}
	var pu: Variant = d.get("purchases")
	if typeof(pu) == TYPE_DICTIONARY:
		p["purchases"] = {"count": maxi(0, int(pu.get("count", 0))), "coins": maxi(0, int(pu.get("coins", 0)))}
	var so: Variant = d.get("social")
	if typeof(so) == TYPE_DICTIONARY:
		var h := String(so.get("phone_hash", "")) if typeof(so.get("phone_hash")) == TYPE_STRING else ""
		var code := String(so.get("ref_code", "")) if typeof(so.get("ref_code")) == TYPE_STRING else ""
		p["social"] = {
			"phone_verified": bool(so.get("phone_verified", false)),
			"phone_hash": h if h.length() == 64 and h.is_valid_hex_number() else "",
			"marketing": bool(so.get("marketing", false)),
			"ref_code": code if is_ref_code(code) else "",
			"referred": bool(so.get("referred", false)),
			"invites": clampi(int(so.get("invites", 0)), 0, REFERRAL_CAP),
			"ref_coins": maxi(0, int(so.get("ref_coins", 0))),
		}
	return p


static func is_ref_code(code: String) -> bool:
	if code.length() != REF_CODE_LEN:
		return false
	for ch in code:
		if not REF_CODE_CHARS.contains(ch):
			return false
	return true


## Call at the start of every action: rolls new missions on a new day, resets the weekly best.
static func refresh(p: Dictionary, uid: String, now: int) -> void:
	var day := day_of(now)
	if int(p["missions"]["day"]) != day:
		p["missions"] = {"day": day, "list": roll_missions(uid, day)}
	var wk := week_of(now)
	if int(p["weekly"]["week"]) != wk:
		p["weekly"] = {"week": wk, "best_x100": 0}


static func _result() -> Dictionary:
	return {"ok": true, "levels": [], "achievements": [], "missions_done": [], "extra": 0}


static func _error(code: String) -> Dictionary:
	return {"ok": false, "error": code}


static func _grant(p: Dictionary, id: String, res: Dictionary) -> void:
	if p["achievements"].has(id):
		return
	var a := achievement(id)
	p["achievements"].append(id)
	p["coins"] = int(p["coins"]) + int(a["reward"])
	res["achievements"].append(id)
	res["extra"] = int(res["extra"]) + int(a["reward"])


static func _add_xp(p: Dictionary, amount: int, res: Dictionary) -> void:
	p["xp"] = int(p["xp"]) + amount
	while int(p["xp"]) >= xp_needed(int(p["level"])):
		p["xp"] = int(p["xp"]) - xp_needed(int(p["level"]))
		p["level"] = int(p["level"]) + 1
		res["levels"].append(p["level"])


# ---------------------------------------------------------------- daily reward

static func daily_status(p: Dictionary, now: int) -> Dictionary:
	var day := day_of(now)
	var last := int(p["daily"]["last_day"])
	var streak := int(p["daily"]["streak"])
	var available := last != day
	var next_streak := streak
	if available:
		next_streak = streak + 1 if last == day - 1 else 1
	var slot := (maxi(next_streak, 1) - 1) % DAILY_REWARDS.size()
	return {
		"available": available,
		"streak": streak,
		"next_streak": next_streak,
		"slot": slot,
		"reward": DAILY_REWARDS[slot],
		"seconds_left": (day + 1) * DAY_SEC - now,
	}


static func claim_daily(p: Dictionary, now: int) -> Dictionary:
	var st := daily_status(p, now)
	if not st["available"]:
		return _error("already_claimed")
	p["daily"] = {"streak": st["next_streak"], "last_day": day_of(now)}
	p["coins"] = int(p["coins"]) + int(st["reward"])
	var res := _result()
	res["reward"] = st["reward"]
	res["streak"] = st["next_streak"]
	if int(st["next_streak"]) >= 7:
		_grant(p, "streak7", res)
	return res


# ---------------------------------------------------------------- missions and top-up

static func claim_mission(p: Dictionary, id: String) -> Dictionary:
	for m in p["missions"]["list"]:
		if m["id"] != id:
			continue
		var t := mission_template(id)
		if m["claimed"]:
			return _error("already_claimed")
		if int(m["progress"]) < int(t["target"]):
			return _error("not_complete")
		m["claimed"] = true
		p["coins"] = int(p["coins"]) + int(t["reward"])
		var res := _result()
		res["reward"] = t["reward"]
		return res
	return _error("unknown_mission")


static func topup_seconds_left(p: Dictionary, now: int) -> int:
	return maxi(0, int(p["last_topup"]) + TOPUP_COOLDOWN_SEC - now)


static func claim_topup(p: Dictionary, now: int) -> Dictionary:
	if int(p["coins"]) >= int(VoltMath.BETS[0]):
		return _error("not_needed")
	if topup_seconds_left(p, now) > 0:
		return _error("cooldown")
	p["coins"] = int(p["coins"]) + TOPUP_AMOUNT
	p["last_topup"] = now
	var res := _result()
	res["reward"] = TOPUP_AMOUNT
	return res


# ---------------------------------------------------------------- ads and purchases
# These are never called from a player request directly. Online, the server calls them only
# after Google (ad reward callback) or Apple (signed transaction) has confirmed the event.

static func ads_left(p: Dictionary, now: int) -> int:
	if int(p["ads"]["day"]) != day_of(now):
		return AD_DAILY_CAP
	return maxi(0, AD_DAILY_CAP - int(p["ads"]["count"]))


static func grant_ad_reward(p: Dictionary, now: int) -> Dictionary:
	if ads_left(p, now) <= 0:
		return _error("ad_limit")
	var day := day_of(now)
	var count := int(p["ads"]["count"]) + 1 if int(p["ads"]["day"]) == day else 1
	p["ads"] = {"day": day, "count": count}
	p["coins"] = int(p["coins"]) + AD_REWARD
	var res := _result()
	res["reward"] = AD_REWARD
	return res


static func grant_purchase(p: Dictionary, product_id: String) -> Dictionary:
	var prod := product(product_id)
	if prod.is_empty():
		return _error("unknown_product")
	p["coins"] = int(p["coins"]) + int(prod["coins"])
	p["purchases"] = {"count": int(p["purchases"]["count"]) + 1, "coins": int(p["purchases"]["coins"]) + int(prod["coins"])}
	var res := _result()
	res["reward"] = prod["coins"]
	res["product_id"] = product_id
	return res


# ---------------------------------------------------------------- spin

static func spin(p: Dictionary, machine_id: String, bet_index: int, rng: RandomNumberGenerator, forced_grid: Array, now: int) -> Dictionary:
	if machine_id != VoltMath.MACHINE_ID:
		return _error("unknown_machine")
	if bet_index < 0 or bet_index >= VoltMath.BETS.size():
		return _error("bad_bet")
	if bet_index > unlocked_bet_index(int(p["level"])):
		return _error("bet_locked")
	var bet: int = VoltMath.BETS[bet_index]
	if typeof(p["machines"].get(machine_id)) != TYPE_DICTIONARY:
		p["machines"][machine_id] = {"bets": {}, "grid": []}
	var m: Dictionary = p["machines"][machine_id]
	var key := str(bet)
	var state := VoltMath.sanitize_state(m["bets"].get(key))
	if int(state["free_spins"]) == 0 and int(p["coins"]) < bet:
		return _error("not_enough_coins")

	var r := VoltMath.spin(bet, state, rng, forced_grid)
	var total: int = r["total_win"]
	m["bets"][key] = r["state"]
	m["grid"] = r["grid"]
	p["coins"] = int(p["coins"]) - int(r["cost"]) + total

	var res := _result()
	res["spin"] = r
	_add_xp(p, floori(int(r["cost"]) / 10.0), res)

	var stats: Dictionary = p["stats"]
	stats["spins"] = int(stats["spins"]) + 1
	if total > 0:
		stats["wins"] = int(stats["wins"]) + 1
	stats["total_won"] = int(stats["total_won"]) + total
	stats["biggest_win"] = maxi(int(stats["biggest_win"]), total)
	var x100 := floori(total * 100.0 / bet)
	stats["best_x100"] = maxi(int(stats["best_x100"]), x100)
	p["weekly"]["best_x100"] = maxi(int(p["weekly"]["best_x100"]), x100)

	var cells := {}
	var has_wild := false
	var max_size := 0
	var max_mult := 0
	for cl in r["clusters"]:
		max_size = maxi(max_size, cl["cells"].size())
		max_mult = maxi(max_mult, int(cl["multiplier"]))
		for i in cl["cells"]:
			cells[i] = true
			if int(r["grid"][i]) == VoltMath.WILD:
				has_wild = true

	for ms in p["missions"]["list"]:
		var t := mission_template(ms["id"])
		if ms["claimed"] or t.is_empty() or int(ms["progress"]) >= int(t["target"]):
			continue
		var gain := 0
		var param := int(t["param"])
		match t["kind"]:
			"spins":
				gain = 1
			"wins":
				gain = 1 if total > 0 else 0
			"cluster":
				for cl in r["clusters"]:
					if cl["cells"].size() >= param:
						gain += 1
			"multiplier":
				for cl in r["clusters"]:
					if int(cl["multiplier"]) >= param:
						gain += 1
			"cores":
				gain = int(r["wilds"])
			"wild":
				gain = 1 if has_wild else 0
			"bigwin":
				gain = 1 if total >= bet * param else 0
			"overload":
				gain = 1 if r["triggered"] else 0
		if gain > 0:
			ms["progress"] = mini(int(t["target"]), int(ms["progress"]) + gain)
			if int(ms["progress"]) >= int(t["target"]):
				res["missions_done"].append(ms["id"])

	if total > 0:
		_grant(p, "first_win", res)
	if max_size >= 8:
		_grant(p, "cluster8", res)
	if max_mult >= 10:
		_grant(p, "mult10", res)
	if r["triggered"]:
		_grant(p, "overload", res)
	if total >= bet * 50:
		_grant(p, "win50x", res)
	if int(stats["spins"]) >= 500:
		_grant(p, "spins500", res)
	if int(p["level"]) >= 10:
		_grant(p, "level10", res)
	return res


## One entry point for every action, shared by the offline backend (the server has the same).
static func handle(action: String, p: Dictionary, args: Dictionary, uid: String, now: int, rng: RandomNumberGenerator, allow_forced_grid: bool = false) -> Dictionary:
	refresh(p, uid, now)
	match action:
		"profile":
			return _result()
		"spin":
			var forced: Array = args.get("forced_grid", []) if allow_forced_grid else []
			var bi: Variant = args.get("bet_index")
			var bet_index := int(bi) if typeof(bi) == TYPE_INT or typeof(bi) == TYPE_FLOAT else -1
			return spin(p, String(args.get("machine", "")), bet_index, rng, forced, now)
		"claim_daily":
			return claim_daily(p, now)
		"claim_mission":
			return claim_mission(p, String(args.get("id", "")))
		"claim_topup":
			return claim_topup(p, now)
	return _error("unknown_action")
