class_name LocalSocial
extends RefCounted
## Offline stand-in for the server's friends, gifts, clubs, chat and Club Spinoff
## (server/functions/src/clubs.js). Other players are computer players, so every screen can be
## tried before the game is online. Replies have the same shape as the server's.

var PATH := "user://local_world.json"
const CHAT_LINES := ["Good luck everyone!", "Nice one!", "Let's take this Spinoff", "Who's on Magma tonight?", "That Vault Lock though", "gg", "Almost hit Overload again", "Sending gifts, check your inbox", "New week, let's go", "Close one this week", "Love the new style", "Anyone got Mastery 5 yet?"]
const CLUB_NAMES := ["Spin Kings", "Lucky Sevens", "Neon Nights", "Volt Riders", "Magma Crew", "Gem Hunters", "Static Shock", "Golden Reels", "Night Owls", "Prism Pals", "Turbo Turtles", "Comet Club", "Vault Busters", "High Voltage"]
const CLUB_DESCS := ["Daily players, friendly chat. Help each other with missions.", "We spin every day and win Spinoffs.", "Chill club for night owls.", "Active players only, aiming for Legend rank.", "Magma Vaults fans.", "All welcome!"]

var w := {}
var _uid := ""


func _init(uid: String, path: String = "user://local_world.json") -> void:
	_uid = uid
	PATH = path
	if FileAccess.file_exists(PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if typeof(d) == TYPE_DICTIONARY:
			w = d
	if w.is_empty():
		var now := int(Time.get_unix_time_from_system())
		w = {"friends": {"list": {}, "incoming": {"bot3": now - 3600, "bot11": now - 600}, "outgoing": {}},
			"inbox": [{"from": "bot3", "name": bot_player(3)["name"], "at": now - 3000}],
			"gift_day": Economy.day_of(now), "clubs": {}, "chat": {}, "chat_at": {}, "requested": {},
			"invites": [{"cid": "botclub4", "from": bot_player(8)["name"], "at": now - 7200}]}
		save()


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(w))


func reset() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	w = {}


# ---------------------------------------------------------------- computer players and clubs

## A well-mixed hash (similar strings like "bot1" and "bot2" give unrelated results).
static func _h(s: String) -> int:
	var x := Economy.stable_hash(s) % 2147483646 + 1
	for k in 3:
		x = (x * 48271) % 2147483647
	return x


static func bot_player(i: int) -> Dictionary:
	var h := _h("bot%d" % i)
	var name := "%s%s%d" % [Economy.ADJECTIVES[h % 12], Economy.NOUNS[floori(h / 12.0) % 12], 10 + floori(h / 144.0) % 90]
	var level := 3 + h % 38
	var bgs := []
	for b in Economy.BANNERS:
		if int(b["level"]) <= level and not b.has("achievement") and not b.has("club_rank"):
			bgs.append(b["id"])
	var pics := []
	for pc in Economy.PICTURES:
		if int(pc["level"]) <= level and pc.size() == 3:
			pics.append(pc["id"])
	var badges := []
	var n := mini(Economy.BANNER_BADGES, 1 + h % 3)
	for k in n:
		var a: Dictionary = Economy.ACHIEVEMENTS[(h / (k + 3)) % Economy.ACHIEVEMENTS.size()]
		if not badges.has(a["id"]):
			badges.append(a["id"])
	return {
		"uid": "bot%d" % i, "name": name, "level": level, "bot": true,
		"banner": {"bg": bgs[h % bgs.size()], "badges": badges, "pic": pics[(h / 5) % pics.size()]},
		"achievements": 4 + h % 20, "mastery": {"volt_grid": 1 + h % 8, "magma_vaults": 1 + (h / 7) % 6},
		"spins": 200 + h % 9000, "biggest_win": 5000 + (h % 400) * 1000,
		"seen": int(Time.get_unix_time_from_system()) - (h % 50) * 1800, "club": null,
	}


static func find_bot(name: String) -> Dictionary:
	for i in 40:
		var b := bot_player(i)
		if String(b["name"]).to_lower() == name.strip_edges().to_lower():
			return b
	return {}


func _bot_club(k: int) -> Dictionary:
	var cid := "botclub%d" % k
	var h := _h(cid)
	var members := {}
	var size := 6 + h % 13
	for j in size:
		var b := bot_player((k * 3 + j) % 40)
		members[b["uid"]] = {"name": b["name"], "level": b["level"], "role": "owner" if j == 0 else ("officer" if j < 3 else "member"), "joined": 1700000000 + j}
	var xp: int = [150, 600, 1400, 2200, 3300, 4400, 6000, 7800, 9500, 12500, 16000, 22000][h % 12] + (h / 12) % 300
	var join: String = ["open", "open", "request", "open", "invite", "open", "request"][k % 7]
	return {"name": CLUB_NAMES[k], "key": CLUB_NAMES[k].to_lower(), "tag": CLUB_NAMES[k].replace(" ", "").left(4).to_upper(), "emblem": h % ClubRules.EMBLEMS,
		"color": (h / 3) % ClubRules.COLORS, "desc": CLUB_DESCS[k % CLUB_DESCS.size()], "join": join, "min_level": [1, 1, 3, 1, 5, 2, 8][k % 7],
		"owner": members.keys()[0], "members": members, "requests": {}, "invites": {}, "xp": xp, "rank": Economy.club_rank(xp),
		"wins": xp / 900 + (h / 7) % 3, "losses": 1 + (h / 11) % 9, "settled": 0, "last_result": null, "created": 1700000000}


func club(cid: String) -> Dictionary:
	if w["clubs"].has(cid):
		return w["clubs"][cid]
	if cid.begins_with("botclub"):
		var k := int(cid.substr(7))
		if k >= 0 and k < CLUB_NAMES.size():
			w["clubs"][cid] = _bot_club(k)
			return w["clubs"][cid]
	return {}


func _all_club_ids() -> Array:
	var ids := []
	for k in CLUB_NAMES.size():
		ids.append("botclub%d" % k)
	for cid in w["clubs"]:
		if not ids.has(cid):
			ids.append(cid)
	return ids


func _public(cid: String, c: Dictionary) -> Dictionary:
	return {"id": cid, "name": c["name"], "tag": c["tag"], "emblem": int(c["emblem"]), "color": int(c["color"]), "desc": c["desc"], "join": c["join"],
		"min_level": int(c["min_level"]), "members": c["members"].size(), "max": Economy.CLUB_MAX, "xp": int(c["xp"]), "rank": int(c["rank"]),
		"wins": int(c["wins"]), "losses": int(c["losses"]), "chips": int(c.get("chips", 0)), "boost_goal": Economy.CLUB_BOOST_GOAL,
		"boost_until": int(c.get("boost_until", 0)), "boost_xp": Economy.CLUB_BOOST_XP}


## A computer member's Spinoff points this week (some play a lot, some hardly at all).
static func bot_week_points(bot_uid: String, week: int, now: int) -> int:
	var h := _h("%s/%d" % [bot_uid, week])
	var final: int = [0, 150, 400, 700, 1000, 1500, 2200][h % 7]
	var days := []
	for d in 7:
		days.append(1 + (h / (d + 2)) % 10)
	return Economy.rival_points({"final": final, "days": days}, week, now)


func _my_points(p: Dictionary, cid: String, week: int, now: int) -> int:
	if week == Economy.week_of(now):
		return int(p["spinoff"]["points"]) if p["spinoff"]["club"] == cid else 0
	var ls: Dictionary = p["last_spinoff"]
	return int(ls["points"]) if ls["club"] == cid and int(ls["week"]) == week else 0


func _club_points(p: Dictionary, cid: String, c: Dictionary, week: int, now: int) -> Dictionary:
	var members := {}
	var total := 0
	for m in c["members"]:
		var pts := _my_points(p, cid, week, now) if m == _uid else bot_week_points(m, week, now)
		members[m] = pts
		total += pts
	return {"total": total, "members": members}


## Last week's Spinoff for a club, settled once (club XP, rank, wins).
func _settle(p: Dictionary, cid: String, now: int) -> void:
	var c := club(cid)
	var week := Economy.week_of(now) - 1
	if c.is_empty() or int(c["settled"]) >= week:
		return
	var us := int(_club_points(p, cid, c, week, Economy.week_starts_at(week + 1))["total"])
	var bot := ClubRules.bot_opponent(week, cid, c["members"].size())
	var took := us > 0
	var won := took and us > int(bot["final"])
	var xp := 0 if not took else (Economy.CLUB_XP_WIN if won else Economy.CLUB_XP_TAKE_PART)
	var before := int(c["rank"])
	c["xp"] = int(c["xp"]) + xp
	c["rank"] = Economy.club_rank(int(c["xp"]))
	if won:
		c["wins"] = int(c["wins"]) + 1
	elif took:
		c["losses"] = int(c["losses"]) + 1
	c["settled"] = week
	c["last_result"] = {"week": week, "us": us, "them": bot["final"], "opp": {"name": bot["name"], "tag": bot["tag"], "bot": true}, "won": won, "xp": xp, "took_part": took}
	if took and c["members"].has(_uid):
		_post(cid, now * 1000, "club", c["name"], "event", ("Spinoff won %s to %s against %s! +%s club XP" if won else "Spinoff lost %s to %s against %s. +%s club XP") % [_fmt(us), _fmt(int(bot["final"])), bot["name"], _fmt(xp)])
		if int(c["rank"]) > before:
			_post(cid, now * 1000 + 1, "club", c["name"], "event", "The club reached %s rank!" % ClubRules.rank_name(int(c["rank"])))


func _post(cid: String, at_ms: int, from: String, name: String, kind: String, text: String, ev: String = "", ev_id: String = "") -> void:
	if not w["chat"].has(cid):
		w["chat"][cid] = []
	var list: Array = w["chat"][cid]
	list.append({"id": "%d_%s" % [at_ms, from.left(8)], "at": at_ms, "uid": from, "name": name, "kind": kind, "text": text, "ev": ev, "ev_id": ev_id})
	if list.size() > 80:
		list.pop_front()


## Computer members chat and share their wins and level-ups while the player is away.
func _simulate_chat(cid: String, now: int) -> void:
	var c := club(cid)
	if c.is_empty():
		return
	var last := int(w["chat_at"].get(cid, now - 6 * 3600))
	var slot := 2400 # one moment every 40 minutes or so
	var bots := []
	for m in c["members"]:
		if m != _uid:
			bots.append(m)
	if bots.is_empty():
		w["chat_at"][cid] = now
		return
	var t := maxi(last, now - 8 * slot)
	t = (floori(t / float(slot)) + 1) * slot
	while t <= now:
		var h := _h("%s@%d" % [cid, t])
		var who: String = bots[h % bots.size()]
		var bname: String = c["members"][who]["name"]
		match h % 5:
			0, 1:
				_post(cid, t * 1000, who, bname, "msg", CHAT_LINES[(h / 5) % CHAT_LINES.size()])
			2:
				var lv := int(c["members"][who]["level"]) + 1
				c["members"][who]["level"] = lv
				_post(cid, t * 1000, who, bname, "event", "%s reached level %d" % [bname, lv], "level", str(lv))
			3:
				var amount := (25 + h % 200) * 1000
				_post(cid, t * 1000, who, bname, "event", "%s won %s coins!" % [bname, _fmt(amount)], "win", str(amount))
			4:
				var a: Dictionary = Economy.ACHIEVEMENTS[(h / 5) % Economy.ACHIEVEMENTS.size()]
				_post(cid, t * 1000, who, bname, "event", "%s earned a badge" % bname, "ach", a["id"])
		t += slot
	w["chat_at"][cid] = now


func _card_for(id: String) -> Dictionary:
	if id.begins_with("bot"):
		return bot_player(int(id.substr(3)))
	return {}


# ---------------------------------------------------------------- actions

func handle(action: String, args: Dictionary, p: Dictionary, now: int) -> Dictionary:
	var res := _handle(action, args, p, now)
	save()
	return res


func _ok() -> Dictionary:
	return {"ok": true, "levels": [], "achievements": [], "missions_done": [], "extra": 0}


func _handle(action: String, args: Dictionary, p: Dictionary, now: int) -> Dictionary:
	var week := Economy.week_of(now)
	var fr: Dictionary = w["friends"]
	match action:
		"friends":
			var out := {"ok": true, "friends": [], "incoming": [], "outgoing": [], "max": Economy.FRIENDS_MAX}
			for k in ["list", "incoming", "outgoing"]:
				for id in fr[k]:
					out["friends" if k == "list" else k].append(_card_for(id))
			Economy.gift_check(p, "", _uid, now)
			out["gifted"] = p["gifts"]["sent"]
			out["gifts_left"] = Economy.GIFT_SEND_CAP - p["gifts"]["sent"].size()
			return out
		"friend_request":
			var b := find_bot(String(args.get("name", "")))
			if b.is_empty():
				return {"ok": false, "error": "own_name" if String(args.get("name", "")).to_lower() == String(p["name"]).to_lower() else "no_player"}
			if fr["list"].has(b["uid"]):
				return {"ok": false, "error": "already_friends"}
			if fr["list"].size() >= Economy.FRIENDS_MAX:
				return {"ok": false, "error": "friends_full"}
			return _befriend(p, b["uid"], now) # computer players always say yes
		"friend_respond":
			var id := String(args.get("uid", ""))
			if not fr["incoming"].has(id):
				return {"ok": false, "error": "no_request"}
			fr["incoming"].erase(id)
			if args.get("accept") == true:
				return _befriend(p, id, now)
			return {"ok": true}
		"friend_remove":
			for k in ["list", "incoming", "outgoing"]:
				fr[k].erase(String(args.get("uid", "")))
			return {"ok": true}
		"player_card":
			var card := _card_for(String(args.get("uid", "")))
			return {"ok": true, "card": card} if not card.is_empty() else {"ok": false, "error": "no_player"}
		"gifts":
			_daily_gifts(p, now)
			Economy.gift_check(p, "", _uid, now)
			return {"ok": true, "inbox": w["inbox"], "can_open": Economy.GIFT_OPEN_CAP - int(p["gifts"]["opened"]), "amount": Economy.gift_amount(int(p["level"])), "sent": p["gifts"]["sent"], "send_cap": Economy.GIFT_SEND_CAP}
		"gift_send":
			var to := String(args.get("uid", ""))
			var mates: Dictionary = club(p["club"]["id"]).get("members", {}) if p["club"]["id"] != "" else {}
			if not fr["list"].has(to) and not mates.has(to):
				return {"ok": false, "error": "not_friends"}
			return Economy.send_gift(p, to, _uid, now)
		"gift_open":
			_daily_gifts(p, now)
			if w["inbox"].is_empty():
				return {"ok": false, "error": "no_gifts"}
			var r := Economy.open_gifts(p, w["inbox"].size(), now)
			if r["ok"]:
				w["inbox"] = w["inbox"].slice(int(r["opened"]))
			return r
		"clubs_browse":
			var q := String(args.get("q", "")).strip_edges().to_lower()
			var list := []
			for cid in _all_club_ids():
				var c := club(cid)
				if not c.is_empty() and (q == "" or String(c["key"]).begins_with(q)):
					list.append(_public(cid, c))
			list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["xp"]) > int(b["xp"]))
			return {"ok": true, "clubs": list}
		"clubs_top":
			var all := []
			for cid in _all_club_ids():
				var c := club(cid)
				if not c.is_empty():
					_settle(p, cid, now)
					var pc := _public(cid, c)
					pc["mine"] = cid == p["club"]["id"]
					all.append(pc)
			all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["wins"]) > int(b["wins"]) or (int(a["wins"]) == int(b["wins"]) and int(a["xp"]) > int(b["xp"])))
			for i in all.size():
				all[i]["place"] = i + 1
			return {"ok": true, "clubs": all}
		"club_create":
			var name := String(args.get("name", ""))
			var tag := String(args.get("tag", "")).to_upper()
			var err := ClubRules.check_club_name(name)
			if err == "":
				err = ClubRules.check_tag(tag)
			if err == "":
				err = ClubRules.check_text(String(args.get("desc", "")), ClubRules.DESC_MAX)
			if err != "":
				return {"ok": false, "error": err}
			for cid in _all_club_ids():
				if String(club(cid).get("key", "")) == name.to_lower():
					return {"ok": false, "error": "club_name_taken"}
			if p["club"]["id"] != "":
				return {"ok": false, "error": "in_club"}
			if int(p["level"]) < Economy.CLUB_CREATE_LEVEL:
				return {"ok": false, "error": "level_locked"}
			if int(p["coins"]) < Economy.CLUB_CREATE_COST:
				return {"ok": false, "error": "not_enough_coins"}
			p["coins"] = int(p["coins"]) - Economy.CLUB_CREATE_COST
			var cid := "my%d" % (now % 100000000)
			w["clubs"][cid] = {"name": name, "key": name.to_lower(), "tag": tag, "desc": String(args.get("desc", "")).strip_edges(),
				"join": args.get("join") if ClubRules.JOIN_MODES.has(args.get("join")) else "open",
				"emblem": clampi(int(args.get("emblem", 0)), 0, ClubRules.EMBLEMS - 1), "color": clampi(int(args.get("color", 0)), 0, ClubRules.COLORS - 1),
				"min_level": clampi(int(args.get("min_level", 1)), 1, 60), "owner": _uid,
				"members": {_uid: {"name": p["name"], "level": p["level"], "role": "owner", "joined": now}}, "requests": {}, "invites": {},
				"xp": 0, "rank": 0, "wins": 0, "losses": 0, "settled": week - 1, "last_result": null, "created": now}
			w["chat_at"][cid] = now
			var r := _join_profile(p, cid, now)
			_post(cid, now * 1000, _uid, p["name"], "event", "%s created the club" % p["name"])
			r["club_id"] = cid
			return r
		"club_join":
			var cid := String(args.get("cid", ""))
			var c := club(cid)
			if c.is_empty():
				return {"ok": false, "error": "no_club"}
			if p["club"]["id"] != "":
				return {"ok": false, "error": "in_club"}
			if now - int(p["club"]["left_at"]) < Economy.CLUB_REJOIN_SEC:
				return {"ok": false, "error": "rejoin_wait"}
			if int(p["level"]) < maxi(Economy.CLUB_LEVEL, int(c["min_level"])):
				return {"ok": false, "error": "level_locked"}
			if c["members"].size() >= Economy.CLUB_MAX:
				return {"ok": false, "error": "club_full"}
			var invited := false
			for inv in w["invites"]:
				invited = invited or inv["cid"] == cid
			if c["join"] == "invite" and not invited:
				return {"ok": false, "error": "invite_only"}
			if c["join"] == "request" and not invited:
				w["requested"][cid] = now
				return {"ok": true, "requested": true}
			w["invites"] = w["invites"].filter(func(x: Dictionary) -> bool: return x["cid"] != cid)
			c["members"][_uid] = {"name": p["name"], "level": p["level"], "role": "member", "joined": now}
			var r := _join_profile(p, cid, now)
			_post(cid, now * 1000, _uid, p["name"], "event", "%s joined the club" % p["name"])
			r["joined"] = cid
			return r
		"club_leave":
			var cid: String = p["club"]["id"]
			if cid == "":
				return {"ok": false, "error": "not_in_club"}
			var c := club(cid)
			if not c.is_empty():
				var was_owner: bool = c["members"].get(_uid, {}).get("role", "") == "owner"
				c["members"].erase(_uid)
				if c["members"].is_empty():
					w["clubs"].erase(cid)
				elif was_owner:
					var next: String = c["members"].keys()[0]
					c["members"][next]["role"] = "owner"
					c["owner"] = next
				_post(cid, now * 1000, _uid, p["name"], "event", "%s left the club" % p["name"])
			p["club"] = Economy.new_club_info()
			p["club"]["left_at"] = now
			return {"ok": true}
		"club_info":
			var cid := String(args.get("cid", ""))
			if cid == "":
				cid = p["club"]["id"]
			var c := club(cid)
			if c.is_empty():
				return {"ok": false, "error": "no_club"}
			var mine: bool = cid == p["club"]["id"]
			if mine:
				_settle(p, cid, now)
				_simulate_chat(cid, now)
			var pts := _club_points(p, cid, c, week, now)
			var out := {"ok": true, "club": _public(cid, c), "last_result": c["last_result"] if mine else null, "ranks": Economy.CLUB_RANKS, "members": []}
			for m in c["members"]:
				var e: Dictionary = c["members"][m]
				out["members"].append({"uid": m, "name": e["name"], "level": e["level"], "role": e["role"], "joined": e["joined"], "points": pts["members"][m] if mine else 0})
			out["members"].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["points"]) > int(b["points"]) or (int(a["points"]) == int(b["points"]) and int(a["joined"]) < int(b["joined"])))
			if not mine:
				return out
			var bot := ClubRules.bot_opponent(week, cid, c["members"].size())
			out["spinoff"] = {"week": week, "ends_at": Economy.week_starts_at(week + 1), "us": pts["total"], "searching": false,
				"opp": {"name": bot["name"], "tag": bot["tag"], "emblem": Economy.stable_hash(bot["name"]) % ClubRules.EMBLEMS, "color": Economy.stable_hash(bot["tag"]) % ClubRules.COLORS, "bot": true, "points": ClubRules.bot_points(bot, week, now)},
				"my_points": p["spinoff"]["points"], "my_today": p["spinoff"]["day_points"] if int(p["spinoff"]["day"]) == Economy.day_of(now) else 0, "daily_cap": Economy.SPINOFF_DAILY_CAP}
			out["my_role"] = c["members"][_uid]["role"]
			if out["my_role"] != "member":
				# computer players ask to join request-only clubs now and then
				if c["join"] == "request" and c["requests"].size() < 2 and c["members"].size() < Economy.CLUB_MAX:
					var b := bot_player(20 + (now / 3600) % 20)
					if not c["members"].has(b["uid"]):
						c["requests"][b["uid"]] = {"name": b["name"], "level": b["level"], "at": now}
				out["requests"] = []
				for r in c["requests"]:
					out["requests"].append({"uid": r, "name": c["requests"][r]["name"], "level": c["requests"][r]["level"], "at": c["requests"][r]["at"]})
			p["club"]["rank"] = int(c["rank"])
			p["club"]["best_rank"] = maxi(int(p["club"]["best_rank"]), int(c["rank"]))
			p["club"]["name"] = c["name"]
			p["club"]["tag"] = c["tag"]
			c["members"][_uid]["level"] = p["level"]
			c["members"][_uid]["name"] = p["name"]
			return out
		"club_update":
			var c := club(p["club"]["id"])
			if c.is_empty() or c["members"].get(_uid, {}).get("role", "") != "owner":
				return {"ok": false, "error": "not_allowed"}
			if args.has("desc"):
				var e := ClubRules.check_text(String(args["desc"]), ClubRules.DESC_MAX)
				if e != "":
					return {"ok": false, "error": e}
				c["desc"] = String(args["desc"]).strip_edges()
			if args.has("emblem"):
				c["emblem"] = clampi(int(args["emblem"]), 0, ClubRules.EMBLEMS - 1)
			if args.has("color"):
				c["color"] = clampi(int(args["color"]), 0, ClubRules.COLORS - 1)
			if args.has("join") and ClubRules.JOIN_MODES.has(args["join"]):
				c["join"] = args["join"]
			if args.has("min_level"):
				c["min_level"] = clampi(int(args["min_level"]), 1, 60)
			return {"ok": true, "club": _public(p["club"]["id"], c)}
		"club_member":
			var c := club(p["club"]["id"])
			var target := String(args.get("uid", ""))
			var op := String(args.get("op", ""))
			if c.is_empty() or not c["members"].has(_uid):
				return {"ok": false, "error": "not_in_club"}
			if not c["members"].has(target) or target == _uid:
				return {"ok": false, "error": "not_member"}
			var t: Dictionary = c["members"][target]
			if not ClubRules.can(c["members"][_uid]["role"], op, t["role"]):
				return {"ok": false, "error": "not_allowed"}
			match op:
				"kick":
					c["members"].erase(target)
					_post(p["club"]["id"], now * 1000, target, t["name"], "event", "%s was removed from the club" % t["name"])
				"promote":
					if t["role"] != "member":
						return {"ok": false, "error": "not_allowed"}
					t["role"] = "officer"
					_post(p["club"]["id"], now * 1000, target, t["name"], "event", "%s is now an officer" % t["name"])
				"demote":
					if t["role"] != "officer":
						return {"ok": false, "error": "not_allowed"}
					t["role"] = "member"
				"transfer":
					t["role"] = "owner"
					c["members"][_uid]["role"] = "officer"
					c["owner"] = target
					_post(p["club"]["id"], now * 1000, target, t["name"], "event", "%s now leads the club" % t["name"])
				_:
					return {"ok": false, "error": "bad_op"}
			return {"ok": true}
		"club_request":
			var c := club(p["club"]["id"])
			var target := String(args.get("uid", ""))
			if c.is_empty() or not ClubRules.can(c["members"].get(_uid, {}).get("role", ""), "accept", "member"):
				return {"ok": false, "error": "not_allowed"}
			if not c["requests"].has(target):
				return {"ok": false, "error": "no_request"}
			var req: Dictionary = c["requests"][target]
			c["requests"].erase(target)
			if args.get("accept") == true:
				if c["members"].size() >= Economy.CLUB_MAX:
					return {"ok": false, "error": "club_full"}
				c["members"][target] = {"name": req["name"], "level": req["level"], "role": "member", "joined": now}
				_post(p["club"]["id"], now * 1000, target, req["name"], "event", "%s joined the club" % req["name"])
			return {"ok": true}
		"club_invite":
			var c := club(p["club"]["id"])
			if c.is_empty() or not ClubRules.can(c["members"].get(_uid, {}).get("role", ""), "invite", "member"):
				return {"ok": false, "error": "not_allowed"}
			var b := find_bot(String(args.get("name", "")))
			if b.is_empty():
				return {"ok": false, "error": "no_player"}
			if c["members"].has(b["uid"]):
				return {"ok": false, "error": "already_member"}
			if c["members"].size() >= Economy.CLUB_MAX:
				return {"ok": false, "error": "club_full"}
			# offline, invited computer players join straight away
			c["members"][b["uid"]] = {"name": b["name"], "level": b["level"], "role": "member", "joined": now}
			_post(p["club"]["id"], now * 1000, b["uid"], b["name"], "event", "%s joined the club" % b["name"])
			return {"ok": true}
		"my_invites":
			var list := []
			for inv in w["invites"]:
				var c := club(inv["cid"])
				if not c.is_empty():
					list.append({"cid": inv["cid"], "name": c["name"], "tag": c["tag"], "emblem": c["emblem"], "color": c["color"], "from": inv["from"], "at": inv["at"]})
			# a request-only club says yes after a little while
			for cid in w["requested"].keys():
				if now - int(w["requested"][cid]) > 20 and p["club"]["id"] == "":
					w["requested"].erase(cid)
					w["invites"].append({"cid": cid, "from": "the club", "at": now})
			return {"ok": true, "invites": list}
		"club_chat":
			var cid: String = p["club"]["id"]
			if cid == "":
				return {"ok": false, "error": "not_in_club"}
			_simulate_chat(cid, now)
			var msgs: Array = w["chat"].get(cid, [])
			return {"ok": true, "messages": msgs.slice(maxi(0, msgs.size() - 50))}
		"club_chat_send":
			var cid: String = p["club"]["id"]
			if cid == "":
				return {"ok": false, "error": "not_in_club"}
			var text := String(args.get("text", ""))
			var err := ClubRules.check_text(text, ClubRules.CHAT_MAX)
			if err != "" or text.strip_edges() == "":
				return {"ok": false, "error": err if err != "" else "text"}
			_post(cid, now * 1000 + Time.get_ticks_msec() % 1000, _uid, p["name"], "msg", text.strip_edges())
			return {"ok": true}
		"club_report":
			return {"ok": true}
		"club_chip_in":
			var cid: String = p["club"]["id"]
			var c := club(cid)
			if c.is_empty() or not c["members"].has(_uid):
				return {"ok": false, "error": "not_in_club"}
			if int(c.get("boost_until", 0)) > now:
				return {"ok": false, "error": "boost_active"}
			var r := Economy.club_chip_in(p)
			if not r["ok"]:
				return r
			c["chips"] = int(c.get("chips", 0)) + 1
			_post(cid, now * 1000, _uid, p["name"], "event", "%s chipped in %s coins" % [p["name"], _fmt(int(r["amount"]))])
			if int(c["chips"]) >= Economy.CLUB_BOOST_GOAL:
				c["chips"] = 0
				c["boost_until"] = now + Economy.CLUB_BOOST_SEC
				_post(cid, now * 1000 + 1, "club", c["name"], "event", "Treasury full! Everyone gets +%d%% XP for a week" % Economy.CLUB_BOOST_XP)
			p["club"]["boost_until"] = int(c.get("boost_until", 0))
			r["club"] = _public(cid, c)
			return r
		"claim_spinoff":
			var ls: Dictionary = p["last_spinoff"]
			var outcome := {"won": false}
			if not bool(ls["claimed"]) and ls["club"] != "":
				_settle(p, ls["club"], now)
				var lr: Variant = club(ls["club"]).get("last_result")
				if typeof(lr) == TYPE_DICTIONARY and int(lr["week"]) == int(ls["week"]):
					outcome = {"won": lr["won"], "us": lr["us"], "them": lr["them"], "opp": lr["opp"]}
			var r := Economy.claim_spinoff(p, outcome)
			r["outcome"] = outcome
			return r
	return {"ok": false, "error": "unknown_action"}


func _befriend(p: Dictionary, id: String, now: int) -> Dictionary:
	var fr: Dictionary = w["friends"]
	fr["incoming"].erase(id)
	fr["outgoing"].erase(id)
	fr["list"][id] = now
	var r := _ok()
	r["friends"] = true
	Economy.grant_achievement(p, "friend1", r)
	return r


func _join_profile(p: Dictionary, cid: String, _now: int) -> Dictionary:
	var c := club(cid)
	var best := int(p["club"]["best_rank"])
	p["club"] = {"id": cid, "name": c["name"], "tag": c["tag"], "rank": int(c["rank"]), "best_rank": maxi(best, int(c["rank"])), "left_at": 0, "boost_until": int(c.get("boost_until", 0))}
	if p["spinoff"]["club"] != cid:
		p["spinoff"]["club"] = cid
		p["spinoff"]["points"] = 0
	var r := _ok()
	Economy.grant_achievement(p, "club_join", r)
	return r


## Friends send a gift or two each day.
func _daily_gifts(_p: Dictionary, now: int) -> void:
	var day := Economy.day_of(now)
	if int(w.get("gift_day", -1)) == day:
		return
	w["gift_day"] = day
	var n := 0
	for id in w["friends"]["list"]:
		if n >= 3:
			break
		if _h("%s%d" % [id, day]) % 2 == 0:
			w["inbox"].append({"from": id, "name": _card_for(id).get("name", "A friend"), "at": now - n * 600})
			n += 1


## After the player's own spin: their Spinoff points are already in their profile; share big moments.
func after_spin(p: Dictionary, r: Dictionary, now: int) -> void:
	var cid: String = p["club"]["id"]
	if not r.get("ok", false) or cid == "" or club(cid).is_empty():
		return
	var t := now * 1000 + Time.get_ticks_msec() % 1000
	for lv in r["levels"]:
		_post(cid, t, _uid, p["name"], "event", "%s reached level %d" % [p["name"], lv], "level", str(lv))
	for a in r["achievements"]:
		_post(cid, t + 1, _uid, p["name"], "event", "%s earned a badge" % p["name"], "ach", a)
	var bet := int(r.get("bet", 0))
	var won := int(r["spin"]["total_win"])
	if bet > 0 and won >= bet * ClubRules.BIG_WIN_X:
		_post(cid, t + 2, _uid, p["name"], "event", "%s won %s coins!" % [p["name"], _fmt(won)], "win", str(won))
	save()


## 1234567 -> "1,234,567" (kept here so core code doesn't depend on the UI).
static func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out
