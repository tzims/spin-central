class_name Machines
extends RefCounted
## Machine catalogue. Volt Grid is open from the start and Magma Vaults at level 5 (the levels
## are enforced by Economy.MACHINE_LEVEL); the rest are shown locked so players can see what
## they're levelling towards.

const LIST := [
	{
		"id": "volt_grid",
		"name": "VOLT GRID",
		"tagline": "Link touching symbols and charge the grid. Land enough Volt Cores and Overload strikes.",
		"unlock_level": 1,
		"playable": true,
		"color": Color("2ee6cf"),
		"chips": [["Cluster wins", Color("2ee6cf")], ["Charged cells", Color("9a7cff")], ["Overload bonus", Color("ff4fa3")]],
		"tags": ["cluster", "free_spins", "original"],
		"short": "Cluster pays · Free spins",
	},
	{
		"id": "magma_vaults",
		"name": "MAGMA VAULTS",
		"tagline": "Crack open Vaults of coins. 3 Lava Wilds spin the Magma Wheel.",
		"unlock_level": 5,
		"playable": true,
		"color": Color("ff7a1a"),
		"chips": [["15 lines", Color("ffc44d")], ["Magma Wheel", Color("ff7a1a")], ["Vault Lock", Color("ff4d6a")]],
		"tags": ["lines", "hold_spin", "wheel", "jackpot", "original"],
		"short": "15 lines · Hold & spin",
	},
	{
		"id": "prism_split",
		"name": "PRISM SPLIT",
		"tagline": "Wins split and chain across the grid.",
		"unlock_level": 10,
		"playable": false,
		"color": Color("5be0ff"),
		"mastery": ["magma_vaults", 2],
		"hints": ["Splitting wins", "Chain reactions", "Rainbow prisms"],
		"tags": ["cluster", "coming"],
		"short": "Chain reactions",
	},
	{
		"id": "machine_4",
		"name": "???",
		"tagline": "A new original machine.",
		"unlock_level": 15,
		"playable": false,
		"color": Color("2f7bff"),
		"mastery": ["volt_grid", 4],
		"hints": ["Orbs that grow", "Sticky multipliers", "A brand-new bonus"],
		"tags": ["multipliers", "coming"],
		"short": "Sticky multipliers",
	},
	{
		"id": "machine_5",
		"name": "???",
		"tagline": "A new original machine.",
		"unlock_level": 20,
		"playable": false,
		"color": Color("ffcc4d"),
		"mastery": ["magma_vaults", 4],
		"hints": ["Star symbols", "Jackpot ladder", "A brand-new bonus"],
		"tags": ["jackpot", "coming"],
		"short": "Jackpot ladder",
	},
]


## Filters in the game library: [tag, label]. Machines list their tags in LIST.
const FILTERS := [["all", "ALL"], ["favs", "FAVOURITES"], ["cluster", "CLUSTER"], ["lines", "LINES"], ["hold_spin", "HOLD & SPIN"], ["jackpot", "JACKPOTS"], ["free_spins", "FREE SPINS"], ["coming", "COMING SOON"]]


static func is_open(m: Dictionary) -> bool:
	return bool(m["playable"]) and GameState.level >= int(m["unlock_level"])


static func find(id: String) -> Dictionary:
	for m in LIST:
		if m["id"] == id:
			return m
	return {}


## What it takes to open a machine, with the player's progress on each:
## [{"text", "have", "need", "done"}]. Every machine needs a player level; the ones still to come
## also ask for mastery on an earlier machine, so they reward players who stick with one.
## (Economy.MACHINE_LEVEL enforces the level; the server must also check the mastery when one of
## these machines goes live.)
static func requirements(m: Dictionary) -> Array:
	var out := []
	var lvl := int(m["unlock_level"])
	out.append({"text": "Reach level %d" % lvl, "have": mini(GameState.level, lvl), "need": lvl, "done": GameState.level >= lvl})
	if m.has("mastery"):
		var mid: String = m["mastery"][0]
		var need := int(m["mastery"][1])
		var other := find(mid)
		var spins_need: int = Economy.MASTERY_SPINS[need - 1]
		var spins := GameState.machine_spins(mid)
		out.append({"text": "Mastery %d on %s (%s spins)" % [need, String(other.get("name", mid)).capitalize(), UIKit.fmt(spins_need)], "have": mini(spins, spins_need), "need": spins_need, "done": GameState.mastery(mid) >= need})
	return out


## The machines players see in the lobby: the playable ones and those with a name. Unnamed future
## machines stay hidden until they're ready to be teased properly.
static func shown() -> Array:
	var out := []
	for m in LIST:
		if m["playable"] or String(m["name"]) != "???":
			out.append(m)
	return out
