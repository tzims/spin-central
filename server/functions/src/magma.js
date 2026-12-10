'use strict';
// Magma Vaults rules. Line-for-line port of SpinCentral/scripts/machines/magma_vaults/magma_math.gd
// (the rules are described there in words). test/parity.test.js checks this against results
// produced by the Godot version: every random number comes from one generator seeded per spin.

const { toInt, clamp } = require('./volt');

const MACHINE_ID = 'magma_vaults';
const COLS = 5;
const ROWS = 4;
const CELLS = COLS * ROWS;

const FIRE = 0, STONE = 1, STEAM = 2, ASH = 3, PICK = 4, LANTERN = 5, CART = 6, EMBER = 7, WILD = 8, VAULT = 9;
const PAYING = [FIRE, STONE, STEAM, ASH, PICK, LANTERN, CART, EMBER];
const WEIGHTS = [20, 20, 19, 19, 13, 12, 10, 8, 5, 13];
const WEIGHTS_FIRST = [20, 20, 19, 19, 13, 12, 10, 8, 0, 13];

const MIN_REELS = 3;
const PAYS = [
  [0.05, 0.15, 0.3],
  [0.05, 0.15, 0.3],
  [0.08, 0.2, 0.4],
  [0.08, 0.2, 0.4],
  [0.15, 0.3, 0.75],
  [0.2, 0.4, 1.0],
  [0.25, 0.5, 1.25],
  [0.3, 0.75, 2.5],
];

const NONE = 0, T_STONE = 1, T_IRON = 2, T_GOLD = 3, T_CROWN = 4;
const VALUES = [[], [1, 1, 1, 2, 2, 3], [3, 4, 5, 5, 8], [10, 15, 15, 20, 25]];
const TIER_WEIGHTS = [0, 75, 22, 3];
const LOCK_TIER_WEIGHTS = [0, 65, 27, 8];

const ERUPT_CHANCE = 125;
const ERUPT_REEL_WEIGHTS = [0, 55, 30, 15];
const LAVA_VAULT = 1400;

const LOCK_TRIGGER = 6;
const RESPINS = 3;
const NEW_VAULT = 450;
const SURGE_CHANCE = 900;
const JACKPOTS = [['MINI', 10], ['MINOR', 25], ['MAJOR', 100]];
const JACKPOT_WEIGHTS = [70, 25, 5];
const GRAND_X = 1000;
const MAX_WIN_X = 5000;

const idx = (c, r) => c * ROWS + r;
const colOf = (i) => Math.floor(i / ROWS);

// Park-Miller generator; products stay below 2^53 so the numbers match the game exactly.
function next(s) {
  s.v = (s.v * 48271) % 2147483647;
  return s.v;
}
const rand = (s, n) => next(s) % n;

function pick(s, weights) {
  let total = 0;
  for (const w of weights) total += w;
  let r = rand(s, total);
  for (let k = 0; k < weights.length; k++) {
    r -= weights[k];
    if (r < 0) return k;
  }
  return weights.length - 1;
}

const seeded = (seed) => ({ v: clamp(toInt(seed), 1, 2147483646) });

function value(s, tier) {
  const vals = VALUES[tier];
  return vals[rand(s, vals.length)];
}

function rollScreen(s) {
  const grid = [];
  for (let i = 0; i < CELLS; i++) grid.push(pick(s, colOf(i) === 0 ? WEIGHTS_FIRST : WEIGHTS));
  const tiers = [];
  const values = [];
  for (let i = 0; i < CELLS; i++) {
    if (grid[i] === VAULT) {
      const t = pick(s, TIER_WEIGHTS);
      tiers.push(t);
      values.push(value(s, t));
    } else {
      tiers.push(NONE);
      values.push(0);
    }
  }
  return { grid, tiers, values };
}

function payFor(symbol, reels) {
  if (reels < MIN_REELS) return 0.0;
  return PAYS[symbol][Math.min(reels, COLS) - MIN_REELS];
}

function findWays(grid, bet) {
  const out = [];
  for (const sym of PAYING) {
    let ways = 1;
    let reels = 0;
    const cells = [];
    for (let c = 0; c < COLS; c++) {
      let n = 0;
      for (let r = 0; r < ROWS; r++) {
        const v = grid[idx(c, r)];
        if (v === sym || (v === WILD && c > 0)) {
          n += 1;
          cells.push(idx(c, r));
        }
      }
      if (n === 0) break;
      ways *= n;
      reels += 1;
    }
    if (reels >= MIN_REELS) {
      const base = payFor(sym, reels);
      const keep = cells.filter((i) => colOf(i) < reels);
      out.push({ symbol: sym, reels, ways, cells: keep, base, win: Math.round(bet * base * ways) });
    }
  }
  return out;
}

function countVaults(tiers) {
  let n = 0;
  for (const t of tiers) if (t !== NONE) n += 1;
  return n;
}

const sum = (values) => values.reduce((a, b) => a + b, 0);

function upgrade(s, tiers, values, i) {
  const t = tiers[i];
  if (t === NONE || t >= T_GOLD) return;
  tiers[i] = t + 1;
  values[i] = Math.max(values[i], value(s, t + 1));
}

function eruption(s, grid, tiers, values) {
  const count = pick(s, ERUPT_REEL_WEIGHTS);
  const reels = [];
  while (reels.length < count) {
    const c = rand(s, COLS);
    if (!reels.includes(c)) reels.push(c);
  }
  const g = grid.slice();
  const t = tiers.slice();
  const v = values.slice();
  const created = [];
  const upgraded = [];
  for (const c of reels) {
    for (let r = 0; r < ROWS; r++) {
      const i = idx(c, r);
      if (t[i] !== NONE) {
        upgrade(s, t, v, i);
        upgraded.push(i);
      } else if (rand(s, 10000) < LAVA_VAULT) {
        g[i] = VAULT;
        t[i] = T_STONE;
        v[i] = value(s, T_STONE);
        created.push(i);
      }
    }
  }
  if (countVaults(t) === 0) {
    const i = idx(reels[0], 0);
    g[i] = VAULT;
    t[i] = T_STONE;
    v[i] = value(s, T_STONE);
    created.push(i);
  }
  return { reels, grid: g, tiers: t, values: v, created, upgraded, win_x: sum(v) };
}

function findTriple(tiers) {
  for (const t of [T_STONE, T_IRON, T_GOLD]) {
    for (let c = 0; c < COLS; c++) {
      for (let r = 0; r < ROWS - 2; r++) {
        const a = idx(c, r);
        if (tiers[a] === t && tiers[a + 1] === t && tiers[a + 2] === t) return [a, a + 1, a + 2];
      }
    }
    for (let r = 0; r < ROWS; r++) {
      for (let c = 0; c < COLS - 2; c++) {
        const a = idx(c, r);
        if (tiers[a] === t && tiers[a + ROWS] === t && tiers[a + ROWS * 2] === t) return [a, a + ROWS, a + ROWS * 2];
      }
    }
  }
  return [];
}

function fuseAll(s, tiers, values, jackpots) {
  const out = [];
  for (;;) {
    const f = findTriple(tiers);
    if (f.length === 0) break;
    const tier = tiers[f[0]];
    const mid = f[1];
    let total = values[f[0]] + values[f[1]] + values[f[2]];
    total += Math.floor(total / 2);
    let jp = -1;
    if (tier + 1 === T_CROWN) {
      jp = pick(s, JACKPOT_WEIGHTS);
      total += JACKPOTS[jp][1];
      jackpots.push(jp);
    }
    for (const i of f) {
      tiers[i] = NONE;
      values[i] = 0;
    }
    tiers[mid] = tier + 1;
    values[mid] = total;
    out.push({ cells: f, into: mid, tier: tier + 1, value: total, jackpot: jp });
  }
  return out;
}

function vaultLock(s, tiers0, values0) {
  const tiers = tiers0.slice();
  const values = values0.slice();
  const jackpots = [];
  const startFusions = fuseAll(s, tiers, values, jackpots);
  const startTiers = tiers.slice();
  const startValues = values.slice();
  const frames = [];
  let respins = RESPINS;
  while (respins > 0 && countVaults(tiers) < CELLS) {
    respins -= 1;
    const landed = [];
    for (let i = 0; i < CELLS; i++) {
      if (tiers[i] === NONE && rand(s, 10000) < NEW_VAULT) {
        const t = pick(s, LOCK_TIER_WEIGHTS);
        tiers[i] = t;
        values[i] = value(s, t);
        landed.push([i, t, values[i]]);
      }
    }
    let surge = -1;
    if (rand(s, 10000) < SURGE_CHANCE) {
      surge = rand(s, COLS);
      for (let r = 0; r < ROWS; r++) upgrade(s, tiers, values, idx(surge, r));
    }
    const fusions = fuseAll(s, tiers, values, jackpots);
    if (landed.length > 0) respins = RESPINS;
    frames.push({ landed, surge, fusions, tiers: tiers.slice(), values: values.slice(), respins });
  }
  const grand = countVaults(tiers) === CELLS;
  const winX = sum(values) + (grand ? GRAND_X : 0);
  return { start_fusions: startFusions, start_tiers: startTiers, start_values: startValues, frames, tiers, values, jackpots, grand, win_x: winX };
}

function spin(bet, seed) {
  const s = seeded(seed);
  const screen = rollScreen(s);
  const { grid, tiers, values } = screen;
  const ways = findWays(grid, bet);
  let waysWin = 0;
  for (const w of ways) waysWin += w.win;
  let erupt = {};
  let lock = {};
  let featureX = 0;
  if (countVaults(tiers) >= LOCK_TRIGGER) {
    lock = vaultLock(s, tiers, values);
    featureX = lock.win_x;
  } else if (rand(s, 10000) < ERUPT_CHANCE) {
    erupt = eruption(s, grid, tiers, values);
    featureX = erupt.win_x;
  }
  let total = waysWin + bet * featureX;
  if (total > bet * MAX_WIN_X) total = bet * MAX_WIN_X;
  return {
    seed,
    grid,
    tiers,
    values,
    ways,
    ways_win: waysWin,
    erupted: Object.keys(erupt).length > 0,
    eruption: erupt,
    triggered: Object.keys(lock).length > 0,
    lock,
    feature_win: bet * featureX,
    total_win: total,
    cost: bet,
  };
}

module.exports = { MACHINE_ID, COLS, ROWS, CELLS, WILD, VAULT, LOCK_TRIGGER, GRAND_X, MAX_WIN_X, rollScreen, findWays, spin };
