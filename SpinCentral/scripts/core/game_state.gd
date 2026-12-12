extends Node
## The game's view of the player. The backend (offline or Firebase) owns the real data;
## this holds a mirror of the latest profile it returned, plus local-only settings.
##
## Every action is async:  var res := await GameState.spin(...)

signal signed_in(ok: bool)
signal display_coins_changed(value: int)
signal xp_changed(level: int, xp: int, needed: int)
signal leveled_up(level: int)
signal profile_changed
## A machine's style changed (from the style shop, Customise or anywhere else): screens showing
## that machine restyle themselves.
signal style_changed(machine_id: String, id: String)## kind: "achievement" or "mission"; id: the achievement or mission id.
signal notice(kind: String, id: String)

const CONFIG_PATH := "res://config/firebase.json"

var backend: Node
var online := false
var is_ready := false
var uid := ""
var profile := {}
var display_coins := 0
var settings := {"sound": true, "music": true, "haptics": true, "reduce_motion": false, "bets": {}, "age_ok": false, "age_blocked": false}
## True until the player passes the 18+ check. Nothing signs in (no account is made) before then.
var needs_age_check := false

var coins: int:
	get:
		return int(profile.get("coins", 0))
var level: int:
	get:
		return int(profile.get("level", 1))
var xp: int:
	get:
		return int(profile.get("xp", 0))
var stats: Dictionary:
	get:
		return profile.get("stats", {})

var _settings_path := "user://settings.json"
var _pending: Array = []
var _busy_actions := 0
var _lb_cache := {} ## machine id -> [time msec, reply]


func _ready() -> void:
	var tag := ""
	var force_local := false
	var fresh := false
	var age_gate := false
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a == "--age_gate":
				age_gate = true
			if a.begins_with("--profile="):
				tag = "_" + a.substr(10).validate_filename()
			elif a == "--fresh":
				fresh = true
			elif a == "--backend=local":
				force_local = true
	_settings_path = "user://settings%s.json" % tag
	var cfg := _read_config()
	if not force_local and cfg.get("api_key", "") != "" and cfg.get("functions_url", "") != "":
		var fb := FirebaseBackend.new()
		fb.configure(cfg)
		fb.auth_path = "user://auth%s.json" % tag
		if fresh and FileAccess.file_exists(fb.auth_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(fb.auth_path))
		backend = fb
		online = true
	else:
		var lb := LocalBackend.new()
		lb.path = "user://local_profile%s.json" % tag
		lb.legacy_path = "user://save%s.json" % tag
		lb.allow_forced_grid = OS.is_debug_build()
		if fresh:
			lb.delete_local_files()
		backend = lb
	add_child(backend)
	if fresh and FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings_path))
	_load_settings()
	# Test runs (a --profile) skip the age check unless --age_gate asks to see it.
	if OS.is_debug_build() and tag != "" and not age_gate:
		settings["age_ok"] = true
	if settings["age_ok"]:
		start()
	else:
		needs_age_check = true


## Checks the date of birth. Under-18s are remembered and kept out on this device.
func confirm_age(year: int, month: int, day: int) -> String:
	var result := AgeCheck.check(year, month, day, Time.get_date_dict_from_system())
	if result == "ok":
		needs_age_check = false
		set_setting("age_ok", true)
		start()
	elif result == "under_age":
		set_setting("age_blocked", true)
	return result


## Signs in (again). Main waits for `signed_in`.
func start() -> void:
	is_ready = false
	var res: Dictionary = await backend.sign_in()
	if res.get("ok", false):
		uid = String(res.get("uid", backend.uid))
		_apply(res, true)
		is_ready = true
	signed_in.emit(is_ready)


func _read_config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	return d if typeof(d) == TYPE_DICTIONARY else {}


# ---------------------------------------------------------------- actions

## Spends `cost` on the counter right away so the spin feels instant; the backend confirms.
## use_token plays a free-spin token (earned from machine mastery) instead of paying.
func spin(machine_id: String, bet_index: int, shown_cost: int, forced_grid: Array = [], forced_seed: int = 0, use_token: bool = false) -> Dictionary:
	if use_token:
		shown_cost = 0
	display_coins -= shown_cost
	display_coins_changed.emit(display_coins)
	var args := {"machine": machine_id, "bet_index": bet_index, "forced_grid": forced_grid}
	if forced_seed > 0:
		args["forced_seed"] = forced_seed
	if use_token:
		args["use_token"] = true
	var res := await _call("spin", args, false)
	if res.get("ok", false):
		if machine_id == MagmaMath.MACHINE_ID:
			res["spin"] = MagmaMath.normalize_result(res["spin"])
		else:
			res["spin"] = VoltMath.normalize_result(res["spin"])
	else:
		reveal_coins()
	return res


func claim_daily() -> Dictionary:
	return await _call("claim_daily", {}, true)


func claim_mission(id: String) -> Dictionary:
	return await _call("claim_mission", {"id": id}, true)


func claim_topup() -> Dictionary:
	return await _call("claim_topup", {}, true)


func claim_starter_mission() -> Dictionary:
	return await _call("claim_starter_mission", {}, true)


## True until the Starter Mission reward has been collected.
func starter_mission_open() -> bool:
	return not bool(profile.get("starter_mission", true))


func claim_weekly(id: String) -> Dictionary:
	return await _call("claim_weekly", {"id": id}, true)


## Background, pinned badges, and optionally the avatar frame and title ("" keeps the current one).
func set_banner(bg: String, badges: Array, frame: String = "", title: String = "", pic: String = "") -> Dictionary:
	var args := {"bg": bg, "badges": badges}
	if pic != "":
		args["pic"] = pic
	if frame != "":
		args["frame"] = frame
	if title != "":
		args["title"] = title
	return await _call("set_banner", args, true)


## Claims a mastery level's reward (level >= 2) or a finished challenge (challenge id).
func claim_mastery(machine_id: String, level: int, challenge: String = "") -> Dictionary:
	var args := {"machine": machine_id}
	if challenge != "":
		args["challenge"] = challenge
	else:
		args["level"] = level
	return await _call("claim_mastery", args, true)


## Friends, gifts, clubs, chat and the Spinoff (see server/functions/src/clubs.js for each action).
func social_call(action: String, args: Dictionary = {}) -> Dictionary:
	return await _call(action, args, true)


## Sends an App Store transaction to be checked. Coins are added only if the server accepts it.
func purchase(jws: String) -> Dictionary:
	return await _call("purchase", {"jws": jws}, true)


## After a rewarded ad finishes. Google tells our server (not the app), so this waits for the
## server to show the reward on the profile. Usually instant; gives up after about 8 seconds.
func collect_ad_reward() -> Dictionary:
	var before := _ads_today()
	await backend.ad_completed()
	for i in 8:
		var res := await _call("profile", {}, false)
		if res.get("ok", false) and _ads_today() > before:
			reveal_coins()
			return {"ok": true, "reward": Economy.ad_reward(level)}
		await get_tree().create_timer(1.0).timeout
	reveal_coins()
	return {"ok": false, "error": "ad_pending"}


func ads_left() -> int:
	return Economy.ads_left(profile, now())


func _ads_today() -> int:
	return Economy.AD_DAILY_CAP - ads_left()


## Phone link, offers and referral status (see Economy.new_social).
func social() -> Dictionary:
	var s: Variant = profile.get("social")
	return s if typeof(s) == TYPE_DICTIONARY else Economy.new_social()


## True while a new player can still enter a friend's code.
func can_redeem_referral() -> bool:
	var s := social()
	return not s["referred"] and now() - int(profile.get("created", now())) <= Economy.REFERRAL_WINDOW_DAYS * Economy.DAY_SEC


func phone_start(phone: String) -> Dictionary:
	return await _call("phone_start", {"phone": phone}, false)


func phone_verify(phone: String, code: String, marketing: bool) -> Dictionary:
	return await _call("phone_verify", {"phone": phone, "code": code, "marketing": marketing}, true)


func set_marketing(on: bool) -> Dictionary:
	return await _call("set_marketing", {"opt_in": on}, true)


func referral_info() -> Dictionary:
	return await _call("referral_info", {}, false)


func redeem_referral(code: String) -> Dictionary:
	return await _call("redeem_referral", {"code": code}, true)


## This week's board for one machine. Cached for 30 seconds so flicking between screens costs nothing.
func leaderboard(machine_id: String = VoltMath.MACHINE_ID, force: bool = false) -> Dictionary:
	var t := Time.get_ticks_msec()
	var c: Array = _lb_cache.get(machine_id, [])
	if not force and not c.is_empty() and t - int(c[0]) < 30000:
		return c[1]
	var res := await _call("leaderboard", {"machine": machine_id}, false)
	if res.get("ok", false):
		_lb_cache[machine_id] = [t, res]
	return res


## Enters this week's board for a machine (at most Economy.MAX_BOARDS a week).
func join_board(machine_id: String) -> Dictionary:
	var res := await _call("join_board", {"machine": machine_id}, true)
	_lb_cache.erase(machine_id)
	return res


## Collects last week's leaderboard rewards.
func claim_week() -> Dictionary:
	return await _call("claim_week", {}, true)


func set_player_name(new_name: String) -> Dictionary:
	var res := await _call("set_name", {"name": new_name}, true)
	_lb_cache.clear()
	return res


func buy_cosmetic(id: String) -> Dictionary:
	return await _call("buy_cosmetic", {"id": id}, true)


func equip_cosmetic(machine_id: String, id: String) -> Dictionary:
	var res := await _call("equip_cosmetic", {"machine": machine_id, "id": id}, true)
	if res.get("ok", false):
		style_changed.emit(machine_id, id)
	return res


func delete_account() -> Dictionary:
	var res := await _call("delete_account", {}, true)
	if online and res.get("ok", false):
		start()
	return res


func _call(action: String, args: Dictionary, reveal: bool) -> Dictionary:
	_busy_actions += 1
	var res: Dictionary = await backend.call_action(action, args)
	_busy_actions -= 1
	if res.get("ok", false):
		_apply(res, reveal)
	return res


## Updates the mirror from a backend reply. Notices (level-ups, achievements, missions)
## wait until reveal_coins() so they appear after the spin animation, not during it.
func _apply(res: Dictionary, reveal: bool) -> void:
	if typeof(res.get("profile")) == TYPE_DICTIONARY:
		profile = Economy.sanitize_profile(res["profile"], uid, int(Time.get_unix_time_from_system()))
	for lv in res.get("levels", []):
		_pending.append(["level", int(lv)])
	for a in res.get("achievements", []):
		_pending.append(["achievement", String(a)])
	for m in res.get("missions_done", []):
		_pending.append(["mission", String(m)])
	# Friends who used this player's code since we last looked (bonus already added by the server).
	var invites := int(social().get("invites", 0))
	if not settings.has("seen_invites") or invites < int(settings["seen_invites"]):
		set_setting("seen_invites", invites)
	elif invites > int(settings["seen_invites"]):
		_pending.append(["friend", str(invites - int(settings["seen_invites"]))])
		set_setting("seen_invites", invites)
	if reveal:
		reveal_coins()


## Shows the latest profile on screen: coins, XP, missions, then queued notices.
## Spins call this after their animation so nothing gives the result away early.
func reveal_coins() -> void:
	if display_coins != coins:
		display_coins = coins
		display_coins_changed.emit(display_coins)
	xp_changed.emit(level, xp, Economy.xp_needed(level))
	profile_changed.emit()
	var queued := _pending
	_pending = []
	for n in queued:
		if n[0] == "level":
			leveled_up.emit(n[1])
		else:
			notice.emit(n[0], n[1])


# ---------------------------------------------------------------- read helpers

func can_afford(amount: int) -> bool:
	return coins >= amount


func machine_data(id: String) -> Dictionary:
	var m: Variant = profile.get("machines", {}).get(id)
	return m if typeof(m) == TYPE_DICTIONARY else {}


func now() -> int:
	return int(Time.get_unix_time_from_system())


## Machines whose board the player entered this week.
func boards() -> Dictionary:
	var w: Variant = profile.get("weekly")
	return w.get("boards", {}) if typeof(w) == TYPE_DICTIONARY else {}


func last_week() -> Dictionary:
	var w: Variant = profile.get("last_week")
	return w if typeof(w) == TYPE_DICTIONARY else {"week": -1, "boards": {}, "claimed": true}


## True when last week's rewards are waiting.
func week_to_claim() -> bool:
	var lw := last_week()
	return not bool(lw.get("claimed", true)) and not lw.get("boards", {}).is_empty()


func name_chosen() -> bool:
	return int(profile.get("name_set", 0)) > 0


func machine_spins(machine_id: String) -> int:
	return int(machine_data(machine_id).get("spins", 0))


func mastery(machine_id: String) -> int:
	return Economy.mastery_level(machine_spins(machine_id))


func max_bet_index(machine_id: String) -> int:
	return Economy.unlocked_bet_index(level, mastery(machine_id))


func owns(item: String) -> bool:
	return profile.get("cosmetics", {}).get("owned", ["teal"]).has(item)


func equipped(machine_id: String) -> String:
	return String(profile.get("cosmetics", {}).get("equipped", {}).get(machine_id, "teal"))


func daily_status() -> Dictionary:
	return Economy.daily_status(profile, now())


func missions() -> Array:
	return profile.get("missions", {}).get("list", [])


func weekly_missions() -> Array:
	return profile.get("weekly_missions", {}).get("list", [])


func tokens(machine_id: String) -> int:
	return int(profile.get("tokens", {}).get(machine_id, 0))


func club() -> Dictionary:
	var c: Variant = profile.get("club")
	return c if typeof(c) == TYPE_DICTIONARY else Economy.new_club_info()


func in_club() -> bool:
	return club()["id"] != ""


## Mastery rewards waiting to be claimed on a machine (levels and finished challenges).
func mastery_claims(machine_id: String) -> int:
	var rec: Dictionary = profile.get("mastery", {}).get(machine_id, {})
	var n := 0
	for lv in range(2, mastery(machine_id) + 1):
		if not rec.get("levels", []).has(lv):
			n += 1
	for ch in Economy.MASTERY_CHALLENGES:
		if int(rec.get(ch["id"], 0)) >= int(ch["target"]) and not rec.get("done", []).has(ch["id"]):
			n += 1
	return n


func topup_seconds_left() -> int:
	return Economy.topup_seconds_left(profile, now())


# ---------------------------------------------------------------- local settings

func bet_index_for(machine_id: String, default: int = 1) -> int:
	return int(settings["bets"].get(machine_id, default))


func set_bet_index(machine_id: String, i: int) -> void:
	settings["bets"][machine_id] = i
	_save_settings()


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	_save_settings()


## Settings > Reduce motion: no screen shake and softer flashes.
func reduce_motion() -> bool:
	return bool(settings.get("reduce_motion", false))


func haptic(duration_ms: int, amplitude: float = 0.5) -> void:
	if settings.get("haptics", true) and OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms, amplitude)


func _load_settings() -> void:
	if not FileAccess.file_exists(_settings_path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_settings_path))
	if typeof(d) != TYPE_DICTIONARY:
		return
	settings["sound"] = bool(d.get("sound", true))
	settings["haptics"] = bool(d.get("haptics", true))
	settings["music"] = bool(d.get("music", true))
	settings["reduce_motion"] = bool(d.get("reduce_motion", false))
	if typeof(d.get("bets")) == TYPE_DICTIONARY:
		settings["bets"] = d["bets"]
	if d.has("seen_invites"):
		settings["seen_invites"] = int(d["seen_invites"])
	settings["phone_prompted"] = bool(d.get("phone_prompted", false))
	settings["age_ok"] = bool(d.get("age_ok", false))
	settings["age_blocked"] = bool(d.get("age_blocked", false))


func _save_settings() -> void:
	var f := FileAccess.open(_settings_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))
