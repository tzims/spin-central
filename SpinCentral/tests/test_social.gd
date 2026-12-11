extends SceneTree
## Tests for the offline friends / gifts / clubs / Spinoff simulation (LocalSocial) and the
## shared club rules (ClubRules, mirrored in server/functions/src/clubs.js). Exit code 0 = all passed.
## Run: godot --headless --path SpinCentral --script res://tests/test_social.gd

const PATH := "user://test_world.json"
var _fails := 0
var _passes := 0


func check(cond: bool, name: String) -> void:
	if cond:
		_passes += 1
	else:
		_fails += 1
		printerr("FAIL: " + name)


func _initialize() -> void:
	await process_frame
	_rules()
	_world()
	print("Social tests: %d passed, %d failed" % [_passes, _fails])
	quit(1 if _fails > 0 else 0)


func _rules() -> void:
	check(ClubRules.check_club_name("Ok Name 1") == "", "name ok")
	check(ClubRules.check_club_name(" x") == "club_name_length", "name length")
	check(ClubRules.check_club_name("Two  spaces") == "club_name_chars", "double space")
	check(ClubRules.check_club_name("N4z1 club") == "club_name_blocked", "blocked name (leet)")
	check(ClubRules.check_tag("AB1") == "", "tag ok")
	check(ClubRules.check_tag("a") == "club_tag", "tag bad")
	check(ClubRules.check_text("sh1t", 140) == "text_blocked", "chat filter")
	check(ClubRules.can("owner", "kick", "officer"), "owner kicks officer")
	check(not ClubRules.can("officer", "kick", "officer"), "officer can't kick officer")
	check(not ClubRules.can("member", "invite", "member"), "member can't invite")
	var bot := ClubRules.bot_opponent(100, "abc", 10)
	check(int(bot["final"]) >= 10 * ClubRules.BOT_PER_MEMBER * 0.8 and int(bot["final"]) <= 10 * ClubRules.BOT_PER_MEMBER * 1.2, "bot club sized to members")
	check(ClubRules.bot_opponent(100, "abc", 10) == bot, "bot club is the same every time")


func _badge_coins(res: Dictionary) -> int:
	var n := 0
	for a in res.get("achievements", []):
		n += int(Economy.achievement(a)["reward"])
	return n


func _world() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var now := 1_800_000_000
	var p := Economy.new_profile("me", now)
	p["name"] = "Tester"
	p["level"] = 12
	p["coins"] = 1_000_000
	var s := LocalSocial.new("me", PATH)

	# friends: the starting world has two requests waiting
	var f := s.handle("friends", {}, p, now)
	check((f["incoming"] as Array).size() == 2, "two friend requests to start")
	var acc := s.handle("friend_respond", {"uid": "bot3", "accept": true}, p, now)
	check(acc["ok"] and acc["achievements"].has("friend1"), "accept a friend earns Better Together")
	var name := String(LocalSocial.bot_player(7)["name"])
	check(s.handle("friend_request", {"name": name.to_upper()}, p, now).get("friends", false), "computer players accept requests")
	check(s.handle("friend_request", {"name": "nobody here"}, p, now)["error"] == "no_player", "unknown name")

	# gifts: free for the sender, capped
	var coins := int(p["coins"])
	var g := s.handle("gift_send", {"uid": "bot3"}, p, now)
	check(g["ok"] and int(p["coins"]) == coins + _badge_coins(g), "gift costs the sender nothing (only badge rewards change coins)")
	check(s.handle("gift_send", {"uid": "bot3"}, p, now)["error"] == "already_sent", "one gift per friend a day")
	check(s.handle("gift_send", {"uid": "bot30"}, p, now)["error"] == "not_friends", "only friends or club mates")
	var before := int(p["coins"])
	var o := s.handle("gift_open", {}, p, now)
	check(o["ok"] and int(p["coins"]) == before + int(o["opened"]) * Economy.gift_amount(int(p["level"])), "opening gifts pays coins")

	# clubs: browse, create, chat, roles
	var b := s.handle("clubs_browse", {"q": ""}, p, now)
	check((b["clubs"] as Array).size() >= 10, "computer clubs to browse")
	check(s.handle("club_create", {"name": "Bad Sh1t", "tag": "BAD"}, p, now)["error"] == "club_name_blocked", "club name filter")
	var start := int(p["coins"])
	var made := s.handle("club_create", {"name": "Test Club", "tag": "TST", "join": "open"}, p, now)
	check(made["ok"] and p["club"]["id"] != "" and int(p["coins"]) == start - Economy.CLUB_CREATE_COST + _badge_coins(made), "create club (cost, Team Player badge)")
	var cid := String(made["club_id"])
	check(s.handle("club_invite", {"name": name}, p, now)["ok"], "owner invites a player")
	var info := s.handle("club_info", {}, p, now)
	check((info["members"] as Array).size() == 2 and info["my_role"] == "owner", "two members, I'm the owner")
	check(s.handle("club_member", {"uid": "bot7", "op": "promote"}, p, now)["ok"], "promote to officer")
	check(s.handle("club_chat_send", {"text": "hello club"}, p, now)["ok"], "chat message")
	check(s.handle("club_chat_send", {"text": "you twat"}, p, now)["error"] == "text_blocked", "chat filter")
	var chat := s.handle("club_chat", {}, p, now + 7200)
	check((chat["messages"] as Array).size() >= 3, "chat has messages and events")
	check(s.handle("club_join", {"cid": "botclub1"}, p, now)["error"] == "in_club", "one club at a time")

	# Spinoff: points from playing, then the week settles and pays
	p["spinoff"] = {"week": Economy.week_of(now), "club": cid, "points": 900, "day": Economy.day_of(now), "day_points": 300}
	info = s.handle("club_info", {}, p, now)
	check(int(info["spinoff"]["us"]) >= 900, "my points count for the club")
	var later := Economy.week_starts_at(Economy.week_of(now) + 1) + 100
	Economy.refresh(p, "me", later)
	info = s.handle("club_info", {}, p, later)
	check(typeof(info["last_result"]) == TYPE_DICTIONARY, "last week settled")
	var won: bool = info["last_result"]["won"]
	var claim := s.handle("claim_spinoff", {}, p, later)
	var unit := Economy.bet_unit(int(p["level"]))
	var share := int((Economy.SPINOFF_WIN if won else Economy.SPINOFF_TAKE_PART)["bets"]) * unit + Economy.chest_bets(int(info["last_result"]["us"])) * unit
	check(claim["ok"] and int(claim["reward"]) == share, "claim Spinoff share (with club chest)")
	# Too few points: no share
	var few := Economy.new_profile("few", later)
	few["last_spinoff"] = {"week": 1, "club": "c", "points": Economy.SPINOFF_MIN_POINTS - 1, "claimed": false}
	var fr := Economy.claim_spinoff(few, {"won": true, "us": 99999})
	check(fr["ok"] and fr.get("too_few", false) and int(fr["reward"]) == 0 and int(few["coins"]) == Economy.STARTING_COINS, "under 150 points gets no share")
	# Word filter: ordinary names pass, rude words and posing as staff don't; chat may say "support".
	for ok_name in ["Smash It", "Grape Escape", "Spicy Spins", "Peacock Club", "Swanky Slots", "Spin Staffers", "Badminton Crew"]:
		check(ClubRules.check_club_name(ok_name) == "", "club name allowed: " + ok_name)
	for bad_name in ["Fuck Club", "Big Dick Spins", "Admin Team", "SpinCentral Crew", "Sh1t Club", "Official Spins"]:
		check(ClubRules.check_club_name(bad_name) == "club_name_blocked", "club name blocked: " + bad_name)
	check(ClubRules.check_text("thanks for the support team", 140) == "", "chat can say support")
	check(Economy.check_name("Grape_Escape") == "" and Economy.check_name("Admin_1") == "name_blocked", "player names use the same filter")
	# Club treasury: chipping in costs the player, and filling it boosts XP
	var tre := s.handle("club_chip_in", {}, p, later)
	check(tre["ok"] and int(tre["amount"]) == Economy.chip_in_amount(int(p["level"])), "chip in to the club treasury")
	s.club(cid)["chips"] = Economy.CLUB_BOOST_GOAL - 1
	check(s.handle("club_chip_in", {}, p, later)["ok"] and int(p["club"]["boost_until"]) > later, "full treasury starts the XP boost")
	check(s.handle("club_chip_in", {}, p, later)["error"] == "boost_active", "no chipping in during a boost")
	check(s.handle("claim_spinoff", {}, p, later)["error"] == "nothing_to_claim", "claim once")
	check(int(info["club"]["xp"]) == (Economy.CLUB_XP_WIN if won else Economy.CLUB_XP_TAKE_PART), "club XP from the result")

	# leaving
	check(s.handle("club_leave", {}, p, later)["ok"] and p["club"]["id"] == "", "leave club")
	check(s.handle("club_join", {"cid": "botclub1"}, p, later + 10)["error"] == "rejoin_wait", "wait a day before joining another")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
