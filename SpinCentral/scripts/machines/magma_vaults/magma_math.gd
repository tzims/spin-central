class_name MagmaMath
extends RefCounted
## Magma Vaults rules and maths. Pure logic, no visuals. server/functions/src/magma.js is a
## line-for-line port; tests/make_vectors.gd records results so the two can't drift apart.
##
## Every random number comes from one small generator seeded once per spin (the server picks
## the seed), so the game and the server give identical results for the same seed.
##
## Rules:
## - 5 reels x 3 rows, 20 fixed paylines. A line pays when the same symbol lands on 3, 4 or 5
##   reels in a row along it, starting from reel 1. The Lava Wild (reels 2-5) stands in for
##   every paying symbol.
## - Vaults hold a coin prize (a multiple of the bet) in one of three tiers: Stone, Iron, Gold.
##   On their own they pay nothing.
## - VAULT LOCK (6+ Vaults on a spin): Vaults lock in place, then 3 respins. Each new Vault
##   resets the respins to 3. Three Vaults of the same tier in a line (across or down) fuse into
##   one of the next tier holding all three prizes plus half again; three Gold Vaults fuse into a
##   Crown Vault, which also wins a jackpot. Filling all 15 spaces wins the Grand. When the
##   respins run out every Vault pays.
## - MAGMA WHEEL (3+ Lava Wilds anywhere): lava pours down the reels and the wheel spins. Each
##   slice's size is its exact chance. Prizes: coins, the Mini / Minor / Major jackpot,
##   Vault Lock, or Gold Vaults (Vault Lock where every Vault is Gold). A wheel Vault Lock keeps
##   the Vaults on screen and drops in new ones until there are 6.

const MACHINE_ID := "magma_vaults"
const COLS := 5
const ROWS := 3
const CELLS := COLS * ROWS

const PICK := 0
const LANTERN := 1
const ORE := 2
const CART := 3
const EMBER := 4
const WILD := 5
const VAULT := 6
const PAYING := [PICK, LANTERN, ORE, CART, EMBER]
const NAMES := ["Pickaxe", "Lantern", "Gold Ore", "Mine Cart", "Ember", "Lava Wild", "Vault"]
const WEIGHTS := [54, 50, 42, 32, 22, 9, 26]
const WEIGHTS_FIRST := [54, 50, 42, 32, 22, 0, 26] ## reel 1: no wild

## 20 paylines: the row (0 top, 1 middle, 2 bottom) on each reel.
const LINES := [
	[1, 1, 1, 1, 1], [0, 0, 0, 0, 0], [2, 2, 2, 2, 2], [0, 1, 2, 1, 0], [2, 1, 0, 1, 2],
	[0, 0, 1, 2, 2], [2, 2, 1, 0, 0], [1, 0, 0, 0, 1], [1, 2, 2, 2, 1], [1, 0, 1, 2, 1],
	[1, 2, 1, 0, 1], [0, 1, 0, 1, 0], [2, 1, 2, 1, 2], [1, 1, 0, 1, 1], [1, 1, 2, 1, 1],
	[0, 1, 1, 1, 0], [2, 1, 1, 1, 2], [0, 2, 0, 2, 0], [2, 0, 2, 0, 2], [0, 2, 2, 2, 0],
]
const MIN_RUN := 3
## Pays per line, as multiples of the whole bet, for 3, 4 and 5 in a row.
const PAYS := [
	[0.15, 0.5, 2.0],
	[0.2, 0.75, 2.5],
	[0.4, 1.25, 4.0],
	[0.5, 2.0, 6.0],
	[1.0, 4.0, 12.0],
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

## Vault Lock.
const LOCK_TRIGGER := 6
const RESPINS := 3
const NEW_VAULT := 730 ## chance (out of 10,000) per empty cell per respin
const JACKPOTS := [["MINI", 10], ["MINOR", 25], ["MAJOR", 100]]
const JACKPOT_WEIGHTS := [70, 25, 5] ## which jackpot a Crown Vault wins
const GRAND_X := 1000
const MAX_WIN_X := 5000 ## a single spin pays at most this many times the bet

## Magma Wheel: slices in order round the wheel. Each slice's weight (out of 1,000) is both its
## chance and its share of the wheel. kind: coins (x bet), jackpot (index), lock, gold.
const WHEEL_TRIGGER := 3
const WHEEL := [
	["coins", 4, 70], ["lock", 0, 90], ["coins", 6, 60], ["jackpot", 0, 55],
	["coins", 10, 50], ["jackpot", 2, 30], ["coins", 4, 70], ["lock", 0, 90],
	["coins", 6, 60], ["jackpot", 1, 70], ["coins", 4, 70], ["gold", 0, 30],
	["coins", 6, 60], ["jackpot", 0, 55], ["coins", 10, 50], ["lock", 0, 90],
]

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


static func wheel_weights() -> Array:
	var w := []
	for seg in WHEEL:
		w.append(seg[2])
	return w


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


static func pay_for(symbol: int, run: int) -> float:
	if run < MIN_RUN:
		return 0.0
	return PAYS[symbol][mini(run, COLS) - MIN_RUN]


## Every paying line. Reel 1 never shows a wild, so the first cell decides the symbol.
static func find_lines(grid: Array, bet: int) -> Array:
	var out := []
	for k in LINES.size():
		var rows: Array = LINES[k]
		var sym: int = grid[idx(0, rows[0])]
		if not PAYING.has(sym):
			continue
		var run := 1
		while run < COLS:
			var v: int = grid[idx(run, rows[run])]
			if v != sym and v != WILD:
				break
			run += 1
		if run >= MIN_RUN:
			var cells := []
			for c in run:
				cells.append(idx(c, rows[c]))
			var base := pay_for(sym, run)
			out.append({"line": k, "symbol": sym, "count": run, "cells": cells, "base": base, "win": int(round(bet * base))})
	return out


static func count_vaults(tiers: Array) -> int:
	var n := 0
	for t in tiers:
		if int(t) != NONE:
			n += 1
	return n


static func count_wilds(grid: Array) -> int:
	var n := 0
	for v in grid:
		if int(v) == WILD:
			n += 1
	return n


static func _sum(values: Array) -> int:
	var t := 0
	for v in values:
		t += int(v)
	return t


# ---------------------------------------------------------------- features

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


## Vault Lock from these Vaults. gold: every Vault is (or becomes) Gold. Wheel locks drop in
## Vaults until there are LOCK_TRIGGER.
static func _vault_lock(s: Array, tiers0: Array, values0: Array, gold: bool, from_wheel: bool) -> Dictionary:
	var tiers := tiers0.duplicate()
	var values := values0.duplicate()
	var goldened := []
	if gold:
		for i in CELLS:
			if tiers[i] != NONE and tiers[i] < T_GOLD:
				tiers[i] = T_GOLD
				values[i] = maxi(int(values[i]), _value(s, T_GOLD))
				goldened.append([i, int(values[i])])
	var added := []
	if from_wheel:
		while count_vaults(tiers) < LOCK_TRIGGER:
			var i := _rand(s, CELLS)
			if tiers[i] != NONE:
				continue
			var t := T_GOLD if gold else _pick(s, LOCK_TIER_WEIGHTS)
			tiers[i] = t
			values[i] = _value(s, t)
			added.append([i, t, int(values[i])])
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
				var t := T_GOLD if gold else _pick(s, LOCK_TIER_WEIGHTS)
				tiers[i] = t
				values[i] = _value(s, t)
				landed.append([i, t, int(values[i])])
		var fusions := _fuse_all(s, tiers, values, jackpots)
		if not landed.is_empty():
			respins = RESPINS
		frames.append({"landed": landed, "fusions": fusions, "tiers": tiers.duplicate(), "values": values.duplicate(), "respins": respins})
	var grand := count_vaults(tiers) == CELLS
	var win_x := _sum(values) + (GRAND_X if grand else 0)
	return {"gold": gold, "goldened": goldened, "added": added, "start_fusions": start_fusions, "start_tiers": start_tiers, "start_values": start_values, "frames": frames, "tiers": tiers, "values": values, "jackpots": jackpots, "grand": grand, "win_x": win_x}


# ---------------------------------------------------------------- spin

## Plays one spin from `seed`. Doesn't touch the wallet: the caller charges result.cost and
## credits result.total_win.
static func spin(bet: int, seed: int) -> Dictionary:
	var s := _seed(seed)
	var screen := roll_screen(s)
	var grid: Array = screen["grid"]
	var tiers: Array = screen["tiers"]
	var values: Array = screen["values"]
	var lines := find_lines(grid, bet)
	var line_win := 0
	for l in lines:
		line_win += int(l["win"])
	var wilds := count_wilds(grid)
	var wheel := {}
	var wheel_x := 0
	var lock_kind := "vault" if count_vaults(tiers) >= LOCK_TRIGGER else ""
	var from_wheel := false
	if wilds >= WHEEL_TRIGGER:
		var k := _pick(s, wheel_weights())
		var seg: Array = WHEEL[k]
		wheel = {"segment": k, "kind": seg[0], "value": seg[1]}
		match String(seg[0]):
			"coins":
				wheel_x = int(seg[1])
			"jackpot":
				wheel_x = int(JACKPOTS[seg[1]][1])
			"lock":
				if lock_kind == "":
					lock_kind = "vault"
					from_wheel = true
			"gold":
				from_wheel = lock_kind == ""
				lock_kind = "gold"
	var lock := {}
	if lock_kind != "":
		lock = _vault_lock(s, tiers, values, lock_kind == "gold", from_wheel)
	var feature_x := wheel_x + (int(lock["win_x"]) if not lock.is_empty() else 0)
	var total := line_win + bet * feature_x
	if total > bet * MAX_WIN_X:
		total = bet * MAX_WIN_X
	return {
		"seed": seed,
		"grid": grid,
		"tiers": tiers,
		"values": values,
		"lines": lines,
		"line_win": line_win,
		"wild_count": wilds,
		"wheel": wheel,
		"wheel_win": bet * wheel_x,
		"triggered": not lock.is_empty(),
		"lock": lock,
		"feature_win": bet * feature_x,
		"total_win": total,
		"cost": bet,
	}
