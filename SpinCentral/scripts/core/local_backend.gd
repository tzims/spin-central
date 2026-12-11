class_name LocalBackend
extends Node
## Offline backend: runs the same Economy rules on the device and saves to a local file.
## Used for development, and until Firebase is set up. Same call/response shape as FirebaseBackend.

var uid := "local-player"
var path := "user://local_profile.json"
var legacy_path := "user://save.json"
var allow_forced_grid := false
var _profile := {}
var _rng := RandomNumberGenerator.new()
var _social: LocalSocial

## Friends, gifts, clubs, chat and the Club Spinoff: offline these run against computer players.
const SOCIAL := ["friends", "friend_request", "friend_respond", "friend_remove", "player_card", "gift_send", "gifts", "gift_open",
	"clubs_browse", "clubs_top", "club_create", "club_join", "club_leave", "club_info", "club_update", "club_member", "club_request",
	"club_invite", "my_invites", "club_chat", "club_chat_send", "club_report", "claim_spinoff", "club_chip_in"]


func sign_in() -> Dictionary:
	_rng.randomize()
	var now := int(Time.get_unix_time_from_system())
	var src: Variant = null
	if FileAccess.file_exists(path):
		src = JSON.parse_string(FileAccess.get_file_as_string(path))
	elif FileAccess.file_exists(legacy_path):
		src = JSON.parse_string(FileAccess.get_file_as_string(legacy_path)) # Stage 1 save
	_profile = Economy.sanitize_profile(src, uid, now)
	_social = LocalSocial.new(uid, _world_path())
	return await call_action("profile", {})


func call_action(action: String, args: Dictionary) -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	var res: Dictionary
	if action == "delete_account":
		_profile = Economy.new_profile(uid, now)
		_social.reset()
		_social = LocalSocial.new(uid, _world_path())
		res = {"ok": true}
	elif action in SOCIAL:
		Economy.refresh(_profile, uid, now)
		res = _social.handle(action, args, _profile, now)
	elif action == "purchase":
		# Offline mode only accepts the test store's receipts ("mock:<product>:<id>").
		var parts := String(args.get("jws", "")).split(":")
		if parts.size() == 3 and parts[0] == "mock":
			res = Economy.grant_purchase(_profile, parts[1])
			res["transaction_id"] = parts[2]
		else:
			res = {"ok": false, "error": "bad_receipt"}
	elif action in ["phone_start", "phone_verify", "set_marketing", "referral_info", "redeem_referral"]:
		res = {"ok": false, "error": "online_only"} # needs the server (other players, text messages)
	elif action == "ad_completed":
		res = Economy.grant_ad_reward(_profile, now)
	elif action == "leaderboard":
		# Offline there are no other people: the board is the player plus a full set of rivals.
		Economy.refresh(_profile, uid, now)
		res = leaderboard(String(args.get("machine", VoltMath.MACHINE_ID)), now)
		await get_tree().process_frame
		return res
	elif action == "claim_week":
		Economy.refresh(_profile, uid, now)
		var lw: Dictionary = _profile["last_week"]
		var places := {}
		for mid in lw["boards"]:
			places[mid] = _place(int(lw["week"]), mid, int(lw["boards"][mid]), Economy.week_starts_at(int(lw["week"]) + 1))
		res = Economy.claim_week(_profile, places)
	elif action == "set_name":
		Economy.refresh(_profile, uid, now)
		res = Economy.choose_name(_profile, String(args.get("name", "")), now)
	else:
		res = Economy.handle(action, _profile, args, uid, now, _rng, allow_forced_grid)
		if action == "spin":
			_social.after_spin(_profile, res, now)
	_save()
	res["profile"] = _profile.duplicate(true)
	res["uid"] = uid
	await get_tree().process_frame # behave like a network call: always asynchronous
	return res


func _rivals(week: int, machine_id: String, now: int) -> Array:
	var out := []
	for r in Economy.rivals(week, machine_id, Economy.RIVALS_MAX):
		r["points"] = Economy.rival_points(r, week, now)
		out.append(r)
	return out


func _place(week: int, machine_id: String, points: int, now: int) -> Dictionary:
	var rivals := _rivals(week, machine_id, now)
	var above := 0
	for r in rivals:
		if int(r["points"]) > points:
			above += 1
	return {"rank": above + 1, "total": rivals.size() + 1}


## Same shape as the server's leaderboard reply.
func leaderboard(machine_id: String, now: int) -> Dictionary:
	if not Economy.PLAYABLE.has(machine_id):
		return {"ok": false, "error": "unknown_machine"}
	var week := Economy.week_of(now)
	var boards: Dictionary = _profile["weekly"]["boards"]
	var joined := boards.has(machine_id)
	var mine := int(boards.get(machine_id, 0))
	var all := []
	for r in _rivals(week, machine_id, now):
		all.append({"name": r["name"], "points": r["points"], "level": r["level"], "me": false, "rival": true})
	if joined:
		all.append({"name": _profile["name"], "points": mine, "level": _profile["level"], "me": true, "rival": false})
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["points"]) > int(b["points"]) or (int(a["points"]) == int(b["points"]) and bool(a["me"])))
	var top := []
	var rank := 0
	var prev := -1
	for i in all.size():
		if int(all[i]["points"]) != prev:
			rank = i + 1
		prev = int(all[i]["points"])
		var row: Dictionary = all[i]
		row["rank"] = rank
		top.append(row)
	var place := _place(week, machine_id, mine, now) if joined else {"rank": 0, "total": all.size()}
	return {
		"ok": true, "machine": machine_id, "week": week, "ends_at": Economy.week_starts_at(week + 1),
		"top": top, "total": place["total"], "offline": true,
		"me": {"rank": place["rank"], "points": mine, "name": _profile["name"], "joined": joined, "tier": Economy.reward_tier(place["rank"], place["total"]) if joined else -1},
		"boards": boards.keys(), "max_boards": Economy.MAX_BOARDS,
	}


## Test builds only: set level and coins to check unlocks quickly.
func debug_set(p_level: int, coins: int) -> void:
	_profile["level"] = p_level
	if coins > 0:
		_profile["coins"] = coins
	_save()


## Test builds only: pretend the week has ended, so last week's rewards can be claimed.
func debug_end_week(points: int) -> void:
	var now := int(Time.get_unix_time_from_system())
	var boards := {VoltMath.MACHINE_ID: points}
	_profile["last_week"] = {"week": Economy.week_of(now) - 1, "boards": boards, "claimed": false}
	_save()


func ad_completed() -> void:
	await call_action("ad_completed", {})


## Test builds only: start an Overload (as if 4 Volt Cores landed) so the feature can be checked quickly.
func debug_start_overload(bet: int) -> void:
	if typeof(_profile["machines"].get(VoltMath.MACHINE_ID)) != TYPE_DICTIONARY:
		_profile["machines"][VoltMath.MACHINE_ID] = {"bets": {}, "grid": []}
	var m: Dictionary = _profile["machines"][VoltMath.MACHINE_ID]
	var st := VoltMath.sanitize_state(m["bets"].get(str(bet)))
	st["free_spins"] = VoltMath.OVERLOAD_SPINS
	st["free_total"] = VoltMath.OVERLOAD_SPINS
	st["free_win"] = 0
	for i in VoltMath.CELLS:
		st["charges"][i] = maxi(int(st["charges"][i]), VoltMath.OVERLOAD_START_CHARGE)
	m["bets"][str(bet)] = st
	_save()


func _save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_profile))


func delete_local_files() -> void:
	for p in [path, legacy_path, _world_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## The offline friends / clubs world sits next to the profile (one per test profile).
func _world_path() -> String:
	return path.replace("local_profile", "local_world")
