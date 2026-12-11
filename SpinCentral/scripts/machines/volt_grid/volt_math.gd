class_name VoltMath
extends RefCounted
## Volt Grid rules and maths. Pure logic with no visuals, so it can be unit-tested,
## simulated for payout balance, and later run on the server (Stage 4) so the
## client can't fake results.
##
## Rules:
## - 5x3 grid. Every cell is drawn independently from WEIGHTS.
## - 4+ matching symbols touching edge-to-edge form a cluster and pay. Volt Core is wild.
## - Every cell in a winning cluster gains a Charge level (max 3). A charged cell
##   adds its value (x2 / x3 / x5) to the multiplier of any cluster that wins over it
##   on the next spin. Charged cells that don't win lose their charge.
## - FEATURE (Overload): 4+ Volt Cores anywhere on a paid spin give OVERLOAD_SPINS free
##   spins in which charges never fade. 3+ Volt Cores during Overload add RETRIGGER_SPINS.
##   There is no meter: the trigger is a surprise.
## - Charges and free spins are saved per bet size, so switching bets can't be exploited.

const MACHINE_ID := "volt_grid"
const COLS := 5
const ROWS := 3
const CELLS := COLS * ROWS

const TRI := 0
const BLOCK := 1
const RING := 2
const PRISM := 3
const HEX := 4
const BOLT := 5
const WILD := 6
const PAYING := [TRI, BLOCK, RING, PRISM, HEX, BOLT]
const NAMES := ["Amethyst", "Topaz", "Emerald", "Sapphire", "Ruby", "Diamond", "Volt Core"]
const WEIGHTS := [18, 17, 16, 14, 12, 9, 5]

const MIN_CLUSTER := 4
## Pays in multiples of the bet for cluster sizes 4, 5, 6, 7, 8, 9, 10, 11+.
const PAYS := [
	[0.2, 0.2, 0.3, 0.5, 0.75, 1.25, 2.0, 3.0],
	[0.25, 0.25, 0.4, 0.6, 1.0, 1.5, 2.5, 4.0],
	[0.25, 0.35, 0.5, 0.75, 1.25, 2.0, 3.0, 5.0],
	[0.35, 0.5, 0.75, 1.25, 2.0, 3.0, 5.0, 7.5],
	[0.5, 0.75, 1.25, 2.0, 3.0, 5.0, 7.5, 12.5],
	[0.8, 1.25, 2.0, 3.0, 5.0, 7.5, 12.5, 40.0],
]

## Overload charges the whole grid: every cell starts the feature at least at this level (x3).
const OVERLOAD_START_CHARGE := 2
const CHARGE_VALUES := [0, 2, 3, 5]
const MAX_CHARGE := 3
const TRIGGER_WILDS := 4
const OVERLOAD_SPINS := 8
const RETRIGGER_WILDS := 3
const RETRIGGER_SPINS := 3
const MAX_FREE_SPINS := 50 ## total per Overload, so a feature always ends
const MAX_WIN_X := 5000 ## a single spin pays at most this many times the bet

## Bigger bets unlock with the player's level AND their mastery of this machine (spins played on it).
const BETS := [100, 250, 500, 1000, 2500, 5000, 10000, 25000, 50000]
const BET_UNLOCK_LEVEL := [1, 1, 1, 4, 6, 10, 15, 20, 30]
const BET_MASTERY := [1, 1, 1, 2, 3, 4, 5, 6, 8]


static func idx(col: int, row: int) -> int:
	return col * ROWS + row


static func col_of(i: int) -> int:
	return i / ROWS


static func row_of(i: int) -> int:
	return i % ROWS


static func neighbours(i: int) -> Array:
	var out := []
	var c := col_of(i)
	var r := row_of(i)
	if r > 0: out.append(i - 1)
	if r < ROWS - 1: out.append(i + 1)
	if c > 0: out.append(i - ROWS)
	if c < COLS - 1: out.append(i + ROWS)
	return out


static func total_weight() -> int:
	var t := 0
	for w in WEIGHTS:
		t += w
	return t


static func roll_symbol(rng: RandomNumberGenerator) -> int:
	var r := rng.randi_range(0, total_weight() - 1)
	for s in WEIGHTS.size():
		r -= WEIGHTS[s]
		if r < 0:
			return s
	return TRI


static func random_grid(rng: RandomNumberGenerator) -> Array:
	var g := []
	for i in CELLS:
		g.append(roll_symbol(rng))
	return g


static func pay_for(symbol: int, size: int) -> float:
	if size < MIN_CLUSTER:
		return 0.0
	var row: Array = PAYS[symbol]
	return row[mini(size, MIN_CLUSTER + row.size() - 1) - MIN_CLUSTER]


static func new_state() -> Dictionary:
	var charges := []
	charges.resize(CELLS)
	charges.fill(0)
	return {"charges": charges, "free_spins": 0, "free_total": 0, "free_win": 0}


## Cleans state loaded from disk (JSON turns ints into floats, and saves can be edited).
static func sanitize_state(d: Variant) -> Dictionary:
	var s := new_state()
	if typeof(d) != TYPE_DICTIONARY:
		return s
	var ch: Variant = d.get("charges", [])
	if typeof(ch) == TYPE_ARRAY and ch.size() == CELLS:
		for i in CELLS:
			s["charges"][i] = clampi(int(ch[i]), 0, MAX_CHARGE)
	s["free_total"] = clampi(int(d.get("free_total", 0)), 0, MAX_FREE_SPINS)
	s["free_spins"] = clampi(int(d.get("free_spins", 0)), 0, s["free_total"])
	s["free_win"] = maxi(0, int(d.get("free_win", 0)))
	return s


static func sanitize_grid(g: Variant) -> Array:
	var out := []
	if typeof(g) != TYPE_ARRAY or g.size() != CELLS:
		return out
	for v in g:
		out.append(clampi(int(v), 0, WILD))
	return out


## Turns a spin result that came through JSON (numbers become floats) back into ints.
static func normalize_result(r: Variant) -> Dictionary:
	if typeof(r) != TYPE_DICTIONARY:
		return {}
	var out := {}
	out["grid"] = sanitize_grid(r.get("grid"))
	for k in ["total_win", "cost", "free_win_total", "wilds", "added_spins"]:
		out[k] = int(r.get(k, 0))
	for k in ["was_free", "triggered", "retriggered", "overload_finished"]:
		out[k] = bool(r.get(k, false))
	for k in ["charges_before", "charges_after"]:
		var src: Variant = r.get(k, [])
		var arr := []
		for i in CELLS:
			arr.append(clampi(int(src[i]), 0, MAX_CHARGE) if typeof(src) == TYPE_ARRAY and src.size() == CELLS else 0)
		out[k] = arr
	var clusters := []
	for cl in r.get("clusters", []):
		var cells := []
		for i in cl.get("cells", []):
			cells.append(int(i))
		clusters.append({"symbol": int(cl.get("symbol", 0)), "cells": cells, "base": float(cl.get("base", 0.0)), "multiplier": int(cl.get("multiplier", 1)), "win": int(cl.get("win", 0))})
	out["clusters"] = clusters
	out["state"] = sanitize_state(r.get("state"))
	return out


## Finds every cluster of 4+ touching cells. Wilds join any neighbouring cluster
## (and may count towards clusters of more than one symbol).
static func find_clusters(grid: Array) -> Array:
	var out := []
	for s in PAYING:
		var seen := {}
		for start in CELLS:
			if grid[start] != s or seen.has(start):
				continue
			var cells := []
			var queue := [start]
			seen[start] = true
			while not queue.is_empty():
				var cur: int = queue.pop_back()
				cells.append(cur)
				for n in neighbours(cur):
					if not seen.has(n) and (grid[n] == s or grid[n] == WILD):
						seen[n] = true
						queue.append(n)
			if cells.size() >= MIN_CLUSTER:
				cells.sort()
				out.append({"symbol": s, "cells": cells})
	return out


## Plays one spin. Does not touch the wallet: the caller charges result.cost and
## credits result.total_win. Returns the new machine state in result.state.
static func spin(bet: int, state: Dictionary, rng: RandomNumberGenerator, forced_grid: Array = []) -> Dictionary:
	var free: bool = int(state["free_spins"]) > 0
	var grid: Array = forced_grid.duplicate() if forced_grid.size() == CELLS else random_grid(rng)
	var charges_before: Array = state["charges"].duplicate()
	var clusters := find_clusters(grid)
	var total := 0
	var winning := {}
	for cl in clusters:
		var mult := 0
		for i in cl["cells"]:
			mult += CHARGE_VALUES[charges_before[i]]
		mult = maxi(mult, 1)
		var base := pay_for(cl["symbol"], cl["cells"].size())
		var win := int(round(bet * base * mult))
		cl["base"] = base
		cl["multiplier"] = mult
		cl["win"] = win
		total += win
		for i in cl["cells"]:
			winning[i] = true

	var charges_after := charges_before.duplicate()
	for i in CELLS:
		if winning.has(i):
			charges_after[i] = mini(charges_before[i] + 1, MAX_CHARGE)
		elif not free:
			charges_after[i] = 0

	if total > bet * MAX_WIN_X:
		total = bet * MAX_WIN_X

	var wilds := 0
	for v in grid:
		if v == WILD:
			wilds += 1

	var next := state.duplicate(true)
	next["charges"] = charges_after
	var triggered := false
	var retriggered := false
	var added := 0
	var finished := false
	if free:
		next["free_spins"] = int(state["free_spins"]) - 1
		next["free_win"] = int(state["free_win"]) + total
		if wilds >= RETRIGGER_WILDS:
			added = mini(RETRIGGER_SPINS, MAX_FREE_SPINS - int(state["free_total"]))
			if added > 0:
				next["free_spins"] = int(next["free_spins"]) + added
				next["free_total"] = int(state["free_total"]) + added
				retriggered = true
		finished = next["free_spins"] == 0
	elif wilds >= TRIGGER_WILDS:
		# Overload charges the whole grid: every cell starts the feature at least at x2.
		for i in CELLS:
			charges_after[i] = maxi(charges_after[i], OVERLOAD_START_CHARGE)
		next["free_spins"] = OVERLOAD_SPINS
		next["free_total"] = OVERLOAD_SPINS
		next["free_win"] = 0
		added = OVERLOAD_SPINS
		triggered = true

	return {
		"grid": grid,
		"clusters": clusters,
		"total_win": total,
		"cost": 0 if free else bet,
		"was_free": free,
		"wilds": wilds,
		"triggered": triggered,
		"retriggered": retriggered,
		"added_spins": added,
		"overload_finished": finished,
		"free_win_total": int(next["free_win"]),
		"charges_before": charges_before,
		"charges_after": charges_after,
		"state": next,
	}
