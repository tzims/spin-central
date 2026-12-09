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


func sign_in() -> Dictionary:
	_rng.randomize()
	var now := int(Time.get_unix_time_from_system())
	var src: Variant = null
	if FileAccess.file_exists(path):
		src = JSON.parse_string(FileAccess.get_file_as_string(path))
	elif FileAccess.file_exists(legacy_path):
		src = JSON.parse_string(FileAccess.get_file_as_string(legacy_path)) # Stage 1 save
	_profile = Economy.sanitize_profile(src, uid, now)
	return await call_action("profile", {})


func call_action(action: String, args: Dictionary) -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	var res: Dictionary
	if action == "delete_account":
		_profile = Economy.new_profile(uid, now)
		res = {"ok": true}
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
		# Offline there is nobody else to compare with: show the player's own entry.
		var best: int = int(_profile["weekly"]["best_x100"]) if int(_profile["weekly"]["week"]) == Economy.week_of(now) else 0
		var top := []
		if best > 0:
			top.append({"rank": 1, "name": _profile["name"], "best_x100": best, "level": _profile["level"], "me": true})
		res = {"ok": true, "week": Economy.week_of(now), "ends_at": Economy.week_ends_at(now), "top": top, "me": {"rank": 1 if best > 0 else 0, "best_x100": best, "name": _profile["name"]}, "offline": true}
		await get_tree().process_frame
		return res
	else:
		res = Economy.handle(action, _profile, args, uid, now, _rng, allow_forced_grid)
	_save()
	res["profile"] = _profile.duplicate(true)
	res["uid"] = uid
	await get_tree().process_frame # behave like a network call: always asynchronous
	return res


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
	for p in [path, legacy_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
