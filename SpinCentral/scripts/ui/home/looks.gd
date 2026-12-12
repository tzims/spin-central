class_name Looks
extends RefCounted
## The catalogue behind the Customise page: banner backgrounds, avatar frames, titles and machine
## styles, each with a rarity, how it unlocks, and the player's progress towards it. Also keeps
## track of which unlocked looks the player hasn't seen yet (they get a reveal and a NEW tag).

const KINDS := ["banner", "pic", "frame", "title", "style"]
const WEARABLE := ["banner", "pic", "frame", "title"] ## kinds that get a reveal and a NEW tag
const RARITY := [
	{"name": "COMMON", "color": Color("a9b8cc")},
	{"name": "RARE", "color": Color("4da3ff")},
	{"name": "EPIC", "color": Color("b46bff")},
	{"name": "LEGENDARY", "color": Color("ffb627")},
]
## Rarity of every look (anything missing is common).
const RARE := {
	"banner:volt": 1, "banner:magma": 1, "banner:aurora": 1, "banner:galaxy": 2, "banner:crest": 1,
	"banner:royal": 2, "banner:champion": 2, "banner:inferno": 3, "banner:grandmaster": 3, "banner:legend": 3,
	"frame:neon": 1, "frame:gold": 1, "frame:frost": 2, "frame:volt": 2, "frame:flame": 2, "frame:club": 2,
	"frame:crown": 3, "frame:diamond": 3, "frame:halo": 3,
	"title:spinner": 0, "title:regular": 1, "title:high_roller": 2, "title:veteran": 2, "title:living_legend": 3,
	"title:lucky": 0, "title:sparky": 1, "title:safecracker": 1, "title:jackpot": 2, "title:big_shot": 3,
	"title:millionaire": 2, "title:tycoon": 3, "title:devoted": 2, "title:collector": 1, "title:generous": 2,
	"title:team_player": 0, "title:champion": 2, "title:dynasty": 3, "title:volt_master": 3, "title:vault_master": 3,
	"pic:amethyst": 0, "pic:sapphire": 0, "pic:topaz": 1, "pic:lantern": 1, "pic:pickaxe": 1, "pic:cart": 1,
	"pic:ember": 2, "pic:rocket": 2, "pic:heart": 1, "pic:vault": 2, "pic:diamond": 3, "pic:crown": 3,
	"pic:trophy": 2, "pic:volt_core": 2, "pic:magma_core": 2, "pic:shield": 1,
	"style:crimson": 0, "style:emerald": 1, "style:violet": 1, "style:gold": 2, "style:rose": 1, "style:arctic": 2,
	"style:obsidian": 3, "style:prismatic": 3, "style:club_ember": 2, "style:club_frost": 3, "style:club_legend": 3,
}


static func list(kind: String) -> Array:
	match kind:
		"banner":
			return Economy.BANNERS
		"frame":
			return Economy.FRAMES
		"pic":
			return Economy.PICTURES
		"title":
			return Economy.TITLES
		"style":
			return Economy.COSMETICS
	return []


static func key(kind: String, id: String) -> String:
	return kind + ":" + id


static func rarity(kind: String, id: String) -> int:
	return int(RARE.get(key(kind, id), 0))


static func rarity_color(kind: String, id: String) -> Color:
	return RARITY[rarity(kind, id)]["color"]


## Owned (or, for machine styles, bought).
static func unlocked(kind: String, item: Dictionary) -> bool:
	if kind == "style":
		return GameState.owns(String(item["id"]))
	return Economy.look_unlocked(GameState.profile, item)


## A style the player could buy right now (level and club rank reached).
static func can_buy(item: Dictionary) -> bool:
	if item.get("featured", false) and Economy.featured_style(GameState.now()) != item["id"]:
		return false
	return GameState.level >= int(item["level"]) and int(item.get("club_rank", 0)) <= int(GameState.club()["best_rank"])


static func equipped(kind: String) -> String:
	var b: Dictionary = GameState.profile.get("banner", {})
	match kind:
		"banner":
			return String(b.get("bg", "night"))
		"frame":
			return String(b.get("frame", "basic"))
		"pic":
			return String(b.get("pic", "initial"))
		"title":
			return String(b.get("title", "newcomer"))
	return ""


## What it takes to unlock a look, with progress: {"text", "have", "need"}.
static func requirement(kind: String, item: Dictionary) -> Dictionary:
	var lvl := int(item.get("level", 1))
	if item.has("achievement"):
		var a := Economy.achievement(String(item["achievement"]))
		var need := int(a.get("need", 1))
		var have := Economy.achievement_stat(GameState.profile, a["stat"]) if a.has("stat") else 0
		return {"text": "Earn the %s badge: %s" % [a["name"], a["text"]], "have": mini(have, need), "need": need}
	if item.has("club_rank"):
		var r := int(item["club_rank"])
		return {"text": "Reach %s club rank" % ClubRules.rank_name(r), "have": mini(int(GameState.club()["best_rank"]), r), "need": r}
	if item.has("mastery"):
		var mid := String(item["mastery"][0])
		var lv := int(item["mastery"][1])
		var need: int = Economy.MASTERY_SPINS[lv - 1]
		return {"text": "Mastery %d on %s (%s spins)" % [lv, LeaderboardView.machine_name(mid), UIKit.fmt(need)], "have": mini(GameState.machine_spins(mid), need), "need": need}
	if kind == "style" and item.get("featured", false) and Economy.featured_style(GameState.now()) != item["id"]:
		return {"text": "Featured style · back in the shop another week", "have": 0, "need": 0}
	if kind == "style" and GameState.level >= lvl:
		return {"text": "%s coins" % UIKit.fmt(Economy.style_price(GameState.level, item)), "have": 0, "need": 0}
	return {"text": "Reach level %d" % lvl, "have": mini(GameState.level, lvl), "need": lvl}


## [unlocked, total] across banners, frames, titles, styles and badges.
static func collection() -> Array:
	var got := 0
	var total := 0
	for kind in KINDS:
		for item in list(kind):
			total += 1
			got += 1 if unlocked(kind, item) else 0
	total += Economy.ACHIEVEMENTS.size()
	got += (GameState.profile.get("achievements", []) as Array).size()
	return [got, total]


# ---------------------------------------------------------------- new unlocks

static func _seen() -> Array:
	if not GameState.settings.has("seen_looks"):
		# first time: everything already open counts as seen, so nothing floods in at once
		var all := []
		for kind in WEARABLE:
			for item in list(kind):
				if unlocked(kind, item):
					all.append(key(kind, item["id"]))
		GameState.set_setting("seen_looks", all)
		GameState.set_setting("seen_pics", true)
	elif not GameState.settings.has("seen_pics"):
		# saves from before profile pictures: the ones already open don't each get a reveal
		var seen: Array = GameState.settings["seen_looks"].duplicate()
		for item in Economy.PICTURES:
			if unlocked("pic", item) and not seen.has(key("pic", item["id"])):
				seen.append(key("pic", item["id"]))
		GameState.set_setting("seen_looks", seen)
		GameState.set_setting("seen_pics", true)
	return GameState.settings["seen_looks"]


## Looks unlocked since the player last looked: [{"kind", "item"}], rarest last (best for the end).
static func fresh() -> Array:
	if not GameState.is_ready:
		return []
	var seen := _seen()
	var out := []
	for kind in WEARABLE:
		for item in list(kind):
			if unlocked(kind, item) and not seen.has(key(kind, item["id"])):
				out.append({"kind": kind, "item": item})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rarity(a["kind"], a["item"]["id"]) < rarity(b["kind"], b["item"]["id"]))
	return out


static func is_new(kind: String, id: String) -> bool:
	return kind != "style" and not _seen().has(key(kind, id)) and unlocked(kind, find(kind, id))


static func mark_seen(kind: String, id: String) -> void:
	var seen: Array = _seen().duplicate()
	if not seen.has(key(kind, id)):
		seen.append(key(kind, id))
		GameState.set_setting("seen_looks", seen)


static func find(kind: String, id: String) -> Dictionary:
	return Economy.find_look(list(kind), id)
