class_name MagmaMath
extends RefCounted
## Magma Vaults rules and maths. Pure logic, no visuals. server/functions/src/magma.js is a
## line-for-line port; tests/make_vectors.gd records results so the two can't drift apart.
##
## Every random number comes from one small generator seeded once per spin (the server picks
## the seed), so the game and the server give identical results for the same seed.
##
## Rules:
## - 5 reels x 4 rows, 1,024 ways: a symbol pays when it lands on 3+ reels in a row from the
##   left, anywhere on each reel. Ways = how many of it on each of those reels, multiplied.
##   The Lava Wild (reels 2-5) stands in for every paying symbol.
## - Vaults hold a coin prize (a multiple of the bet) in one of three tiers: Stone, Iron, Gold.
##   On their own they pay nothing; two features open them. Neither has a meter.
## - ERUPTION (random, on a spin that doesn't start Vault Lock): lava runs down 1-3 reels.
##   Vaults it touches go up a tier, some other cells in its path turn into Stone Vaults,
##   then every Vault on screen cracks open and pays.
## - VAULT LOCK (6+ Vaults on a spin): Vaults lock in place, then 3 respins. Each new Vault
##   resets the respins to 3. Three Vaults of the same tier in a line (across or down) fuse into
##   one of the next tier holding all three prizes plus half again; three Gold Vaults fuse into a
##   Crown Vault, which also wins a jackpot. A Magma Surge can upgrade a whole reel. Filling all
##   20 spaces wins the Grand. When respins run out every Vault pays.

const MACHINE_ID := "magma_vaults"
const COLS := 5
const ROWS := 4
const CELLS := COLS * ROWS

const FIRE := 0
const STONE := 1
const STEAM := 2
const ASH := 3
const PICK := 4
const LANTERN := 5
const CART := 6
const EMBER := 7
const WILD := 8
const VAULT := 9
const PAYING := [FIRE, STONE, STEAM, ASH, PICK, LANTERN, CART, EMBER]
const NAMES := ["Fire Rune", "Stone Rune", "Steam Rune", "Ash Rune", "Pickaxe", "Lantern", "Mine Cart", "Ember", "Lava Wild", "Vault"]
const WEIGHTS := [20, 20, 19, 19, 13, 12, 10, 8, 5, 13]
const WEIGHTS_FIRST := [20, 20, 19, 19, 13, 12, 10, 8, 0, 13] ## reel 1: no wild

const MIN_REELS := 3
## Pays per way, as multiples of the bet, for 3, 4 and 5 reels.
const PAYS := [
	[0.05, 0.15, 0.3],
	[0.05, 0.15, 0.3],
	[0.08, 0.2, 0.4],
	[0.08, 0.2, 0.4],
	[0.15, 0.3, 0.75],
	[0.2, 0.4, 1.0],
	[0.25, 0.5, 1.25],
	[0.3, 0.75, 2.5],
]

## Vault tiers. 0 = empty.
const NONE := 0
const T_STONE := 1
const T_IRON := 2
const T_GOLD := 3
const T_CROWN := 4
const TIER_NAMES := ["", "Stone", "Iron", "Gold", "Crown"]
## Prizes (x bet) a new Vault of each tier can hold, picked evenly.
const VALUES := [[], [1, 1, 1, 2, 2, 3], [3, 4, 5, 5, 8], [10, 15, 15, 20, 25]]
const TIER_WEIGHTS := [0, 75, 22, 3] ## Vaults landing on the reels
const LOCK_TIER_WEIGHTS := [0, 65, 27, 8] ## Vaults landing during Vault Lock

## Eruption: chance per spin (out of 10,000), how many reels the lava runs down, and the chance
## each cell in its path that isn't a Vault becomes a Stone Vault.
const ERUPT_CHANCE := 125
const ERUPT_REEL_WEIGHTS := [0, 55, 30, 15]
const LAVA_VAULT := 1400

## Vault Lock.
const LOCK_TRIGGER := 6
const RESPINS := 3
const NEW_VAULT := 450 ## chance (out of 10,000) per empty cell per respin
const SURGE_CHANCE := 900 ## chance per respin of a Magma Surge
const JACKPOTS := [["MINI", 10], ["MINOR", 25], ["MAJOR", 100]]
const JACKPOT_WEIGHTS := [70, 25, 5]
const GRAND_X := 1000
const MAX_WIN_X := 5000 ## a single spin pays at most this many times the bet

## Same bets and unlocks as every machine.
const BETS := VoltMath.BETS


static func idx(col: int, row: int) -> int:
	return col * ROWS + row


static func col_of(i: int) -> int:
	return i / ROWS


static func row_of(i: int) -> int:
	return i % ROWS


# ---------------------------------------------------------------- random numbers
# Park-Miller generator. The products stay below 2^53, so JavaScript gets the same numbers.

static func _next(s: Array) -> int:
	s[0] = s[0] * 48271 % 2147483647
	return s[0]


static func _rand(s: Array, n: int) -> int:
	return _next(s) % n


static func _pick(s: Array, weights: Array) -> int:
	var total := 0
	for w in weights:
		total += w
	var r := _rand(s, total)
	for k in weights.size():
		r -= weights[k]
		if r < 0:
			return k
	return weights.size() - 1


static func _seed(seed: int) -> Array:
	return [clampi(seed, 1, 2147483646)]


static func _value(s: Array, tier: int) -> int:
	var vals: Array = VALUES[tier]
	return vals[_rand(s, vals.size())]


# ---------------------------------------------------------------- reels

## A fresh screen: symbols, plus the tier and prize of every Vault.
static func roll_screen(s: Array) -> Dictionary:
	var grid := []
	for i in CELLS:
		grid.append(_pick(s, WEIGHTS_FIRST if col_of(i) == 0 else WEIGHTS))
	var tiers := []
	var values := []
	for i in CELLS:
		if grid[i] == VAULT:
			var t := _pick(s, TIER_WEIGHTS)
			tiers.append(t)
			values.append(_value(s, t))
		else:
			tiers.append(NONE)
			values.append(0)
	return {"grid": grid, "tiers": tiers, "values": values}


## A screen for show (lobby preview, first visit). Never used for a real spin.
static func random_screen(rng: RandomNumberGenerator) -> Dictionary:
	return roll_screen(_seed(rng.randi_range(1, 2147483646)))


## A result that came through JSON has every number as a float: whole ones become ints again.
static func normalize_result(v: Variant) -> Variant:
	match typeof(v):
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = v[k] if k == "base" else normalize_result(v[k])
			return d
		TYPE_ARRAY:
			var a := []
			for x in v:
				a.append(normalize_result(x))
			return a
		TYPE_FLOAT:
			return int(v) if v == floorf(v) else v
	return v


static func sanitize_grid(g: Variant) -> Array:
	var out := []
	if typeof(g) != TYPE_ARRAY or g.size() != CELLS:
		return out
	for v in g:
		out.append(clampi(int(v), 0, VAULT))
	return out


static func pay_for(symbol: int, reels: int) -> float:
	if reels < MIN_REELS:
		return 0.0
	return PAYS[symbol][mini(reels, COLS) - MIN_REELS]


## Every paying symbol on 3+ reels in a row from the left.
static func find_ways(grid: Array, bet: int) -> Array:
	var out := []
	for sym in PAYING:
		var ways := 1
		var reels := 0
		var cells := []
		for c in COLS:
			var n := 0
			for r in ROWS:
				var v: int = grid[idx(c, r)]
				if v == sym or (v == WILD and c > 0):
					n += 1
					cells.append(idx(c, r))
			if n == 0:
				break
			ways *= n
			reels += 1
		if reels >= MIN_REELS:
			var base := pay_for(sym, reels)
			var keep := []
			for i in cells:
				if col_of(i) < reels:
					keep.append(i)
			out.append({"symbol": sym, "reels": reels, "ways": ways, "cells": keep, "base": base, "win": int(round(bet * base * ways))})
	return out


static func count_vaults(tiers: Array) -> int:
	var n := 0
	for t in tiers:
		if int(t) != NONE:
			n += 1
	return n


static func _sum(values: Array) -> int:
	var t := 0
	for v in values:
		t += int(v)
	return t


## One tier up (Gold stays Gold), keeping the better prize.
static func _upgrade(s: Array, tiers: Array, values: Array, i: int) -> void:
	var t: int = tiers[i]
	if t == NONE or t >= T_GOLD:
		return
	tiers[i] = t + 1
	values[i] = maxi(int(values[i]), _value(s, t + 1))


# ---------------------------------------------------------------- features

static func _eruption(s: Array, grid: Array, tiers: Array, values: Array) -> Dictionary:
	var count := _pick(s, ERUPT_REEL_WEIGHTS)
	var reels := []
	while reels.size() < count:
		var c := _rand(s, COLS)
		if not reels.has(c):
			reels.append(c)
	var g := grid.duplicate()
	var t := tiers.duplicate()
	var v := values.duplicate()
	var created := []
	var upgraded := []
	for c in reels:
		for r in ROWS:
			var i := idx(c, r)
			if t[i] != NONE:
				_upgrade(s, t, v, i)
				upgraded.append(i)
			elif _rand(s, 10000) < LAVA_VAULT:
				g[i] = VAULT
				t[i] = T_STONE
				v[i] = _value(s, T_STONE)
				created.append(i)
	if count_vaults(t) == 0:
		# lava always leaves at least one Vault behind
		var i := idx(reels[0], 0)
		g[i] = VAULT
		t[i] = T_STONE
		v[i] = _value(s, T_STONE)
		created.append(i)
	return {"reels": reels, "grid": g, "tiers": t, "values": v, "created": created, "upgraded": upgraded, "win_x": _sum(v)}


## Fuses three same-tier Vaults in a line into one of the next tier, again and again until none
## are left. Columns are checked before rows, lower tiers before higher ones.
static func _fuse_all(s: Array, tiers: Array, values: Array, jackpots: Array) -> Array:
	var out := []
	while true:
		var f := _find_triple(tiers)
		if f.is_empty():
			break
		var tier: int = tiers[f[0]]
		var mid: int = f[1]
		var total: int = int(values[f[0]]) + int(values[f[1]]) + int(values[f[2]])
		total += total / 2
		var jp := -1
		if tier + 1 == T_CROWN:
			jp = _pick(s, JACKPOT_WEIGHTS)
			total += int(JACKPOTS[jp][1])
			jackpots.append(jp)
		for i in f:
			tiers[i] = NONE
			values[i] = 0
		tiers[mid] = tier + 1
		values[mid] = total
		out.append({"cells": f, "into": mid, "tier": tier + 1, "value": total, "jackpot": jp})
	return out


static func _find_triple(tiers: Array) -> Array:
	for t in [T_STONE, T_IRON, T_GOLD]:
		for c in COLS:
			for r in ROWS - 2:
				var a := idx(c, r)
				if tiers[a] == t and tiers[a + 1] == t and tiers[a + 2] == t:
					return [a, a + 1, a + 2]
		for r in ROWS:
			for c in COLS - 2:
				var a := idx(c, r)
				if tiers[a] == t and tiers[a + ROWS] == t and tiers[a + ROWS * 2] == t:
					return [a, a + ROWS, a + ROWS * 2]
	return []


static func _vault_lock(s: Array, tiers0: Array, values0: Array) -> Dictionary:
	var tiers := tiers0.duplicate()
	var values := values0.duplicate()
	var jackpots := []
	var start_fusions := _fuse_all(s, tiers, values, jackpots)
	var start_tiers := tiers.duplicate()
	var start_values := values.duplicate()
	var frames := []
	var respins := RESPINS
	while respins > 0 and count_vaults(tiers) < CELLS:
		respins -= 1
		var landed := []
		for i in CELLS:
			if tiers[i] == NONE and _rand(s, 10000) < NEW_VAULT:
				var t := _pick(s, LOCK_TIER_WEIGHTS)
				tiers[i] = t
				values[i] = _value(s, t)
				landed.append([i, t, int(values[i])])
		var surge := -1
		if _rand(s, 10000) < SURGE_CHANCE:
			surge = _rand(s, COLS)
			for r in ROWS:
				_upgrade(s, tiers, values, idx(surge, r))
		var fusions := _fuse_all(s, tiers, values, jackpots)
		if not landed.is_empty():
			respins = RESPINS
		frames.append({"landed": landed, "surge": surge, "fusions": fusions, "tiers": tiers.duplicate(), "values": values.duplicate(), "respins": respins})
	var grand := count_vaults(tiers) == CELLS
	var win_x := _sum(values) + (GRAND_X if grand else 0)
	return {"start_fusions": start_fusions, "start_tiers": start_tiers, "start_values": start_values, "frames": frames, "tiers": tiers, "values": values, "jackpots": jackpots, "grand": grand, "win_x": win_x}


# ---------------------------------------------------------------- spin

## Plays one spin from `seed`. Doesn't touch the wallet: the caller charges result.cost and
## credits result.total_win.
static func spin(bet: int, seed: int) -> Dictionary:
	var s := _seed(seed)
	var screen := roll_screen(s)
	var grid: Array = screen["grid"]
	var tiers: Array = screen["tiers"]
	var values: Array = screen["values"]
	var ways := find_ways(grid, bet)
	var ways_win := 0
	for w in ways:
		ways_win += int(w["win"])
	var eruption := {}
	var lock := {}
	var feature_x := 0
	if count_vaults(tiers) >= LOCK_TRIGGER:
		lock = _vault_lock(s, tiers, values)
		feature_x = int(lock["win_x"])
	elif _rand(s, 10000) < ERUPT_CHANCE:
		eruption = _eruption(s, grid, tiers, values)
		feature_x = int(eruption["win_x"])
	var total := ways_win + bet * feature_x
	if total > bet * MAX_WIN_X:
		total = bet * MAX_WIN_X
	return {
		"seed": seed,
		"grid": grid,
		"tiers": tiers,
		"values": values,
		"ways": ways,
		"ways_win": ways_win,
		"erupted": not eruption.is_empty(),
		"eruption": eruption,
		"triggered": not lock.is_empty(),
		"lock": lock,
		"feature_win": bet * feature_x,
		"total_win": total,
		"cost": bet,
	}
