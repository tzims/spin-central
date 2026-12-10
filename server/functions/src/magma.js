'use strict';
// Magma Vaults rules. Line-for-line port of SpinCentral/scripts/machines/magma_vaults/magma_math.gd
// (the rules are described there in words). test/parity.test.js checks this against results
// produced by the Godot version: every random number comes from one generator seeded per spin.

const { toInt, clamp } = require('./volt');

const MACHINE_ID = 'magma_vaults';
const COLS = 5;
const ROWS = 3;
const CELLS = COLS * ROWS;

const PICK = 0, LANTERN = 1, ORE = 2, CART = 3, EMBER = 4, WILD = 5, VAULT = 6;
const PAYING = [PICK, LANTERN, ORE, CART, EMBER];
const WEIGHTS = [54, 50, 42, 32, 22, 9, 26];
const WEIGHTS_FIRST = [54, 50, 42, 32, 22, 0, 26];

const LINES = [
  [1, 1, 1, 1, 1], [0, 0, 0, 0, 0], [2, 2, 2, 2, 2], [0, 1, 2, 1, 0], [2, 1, 0, 1, 2],
  [0, 0, 1, 2, 2], [2, 2, 1, 0, 0], [1, 0, 0, 0, 1], [1, 2, 2, 2, 1], [1, 0, 1, 2, 1],
  [1, 2, 1, 0, 1], [0, 1, 0, 1, 0], [2, 1, 2, 1, 2], [1, 1, 0, 1, 1], [1, 1, 2, 1, 1],
  [0, 1, 1, 1, 0], [2, 1, 1, 1, 2], [0, 2, 0, 2, 0], [2, 0, 2, 0, 2], [0, 2, 2, 2, 0],
];
const MIN_RUN = 3;
const PAYS = [
  [0.15, 0.5, 2.0],
  [0.2, 0.75, 2.5],
  [0.4, 1.25, 4.0],
  [0.5, 2.0, 6.0],
  [1.0, 4.0, 12.0],
];

const NONE = 0, T_STONE = 1, T_IRON = 2, T_GOLD = 3, T_CROWN = 4;
const VALUES = [[], [1, 1, 1, 2, 2, 3], [3, 4, 5, 5, 8], [10, 15, 15, 20, 25]];
const TIER_WEIGHTS = [0, 75, 22, 3];
const LOCK_TIER_WEIGHTS = [0, 65, 27, 8];

const LOCK_TRIGGER = 6;
const RESPINS = 3;
const NEW_VAULT = 730;
const JACKPOTS = [['MINI', 10], ['MINOR', 25], ['MAJOR', 100]];
const JACKPOT_WEIGHTS = [70, 25, 5];
const GRAND_X = 1000;
const MAX_WIN_X = 5000;

const WHEEL_TRIGGER = 3;
const WHEEL = [
  ['coins', 4, 70], ['lock', 0, 90], ['coins', 6, 60], ['jackpot', 0, 55],
  ['coins', 10, 50], ['jackpot', 2, 30], ['coins', 4, 70], ['lock', 0, 90],
  ['coins', 6, 60], ['jackpot', 1, 70], ['coins', 4, 70], ['gold', 0, 30],
  ['coins', 6, 60], ['jackpot', 0, 55], ['coins', 10, 50], ['lock', 0, 90],
];
const WHEEL_WEIGHTS = WHEEL.map((seg) => seg[2]);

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

function payFor(symbol, run) {
  if (run < MIN_RUN) return 0.0;
  return PAYS[symbol][Math.min(run, COLS) - MIN_RUN];
}

function findLines(grid, bet) {
  const out = [];
  for (let k = 0; k < LINES.length; k++) {
    const rows = LINES[k];
    const sym = grid[idx(0, rows[0])];
    if (!PAYING.includes(sym)) continue;
    let run = 1;
    while (run < COLS) {
      const v = grid[idx(run, rows[run])];
      if (v !== sym && v !== WILD) break;
      run += 1;
    }
    if (run >= MIN_RUN) {
      const cells = [];
      for (let c = 0; c < run; c++) cells.push(idx(c, rows[c]));
      const base = payFor(sym, run);
      out.push({ line: k, symbol: sym, count: run, cells, base, win: Math.round(bet * base) });
    }
  }
  return out;
}

function countVaults(tiers) {
  let n = 0;
  for (const t of tiers) if (t !== NONE) n += 1;
  return n;
}

function countWilds(grid) {
  let n = 0;
  for (const v of grid) if (v === WILD) n += 1;
  return n;
}

const sum = (values) => values.reduce((a, b) => a + b, 0);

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

function vaultLock(s, tiers0, values0, gold, fromWheel) {
  const tiers = tiers0.slice();
  const values = values0.slice();
  const goldened = [];
  if (gold) {
    for (let i = 0; i < CELLS; i++) {
      if (tiers[i] !== NONE && tiers[i] < T_GOLD) {
        tiers[i] = T_GOLD;
        values[i] = Math.max(values[i], value(s, T_GOLD));
        goldened.push([i, values[i]]);
      }
    }
  }
  const added = [];
  if (fromWheel) {
    while (countVaults(tiers) < LOCK_TRIGGER) {
      const i = rand(s, CELLS);
      if (tiers[i] !== NONE) continue;
      const t = gold ? T_GOLD : pick(s, LOCK_TIER_WEIGHTS);
      tiers[i] = t;
      values[i] = value(s, t);
      added.push([i, t, values[i]]);
    }
  }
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
        const t = gold ? T_GOLD : pick(s, LOCK_TIER_WEIGHTS);
        tiers[i] = t;
        values[i] = value(s, t);
        landed.push([i, t, values[i]]);
      }
    }
    const fusions = fuseAll(s, tiers, values, jackpots);
    if (landed.length > 0) respins = RESPINS;
    frames.push({ landed, fusions, tiers: tiers.slice(), values: values.slice(), respins });
  }
  const grand = countVaults(tiers) === CELLS;
  const winX = sum(values) + (grand ? GRAND_X : 0);
  return { gold, goldened, added, start_fusions: startFusions, start_tiers: startTiers, start_values: startValues, frames, tiers, values, jackpots, grand, win_x: winX };
}

function spin(bet, seed) {
  const s = seeded(seed);
  const { grid, tiers, values } = rollScreen(s);
  const lines = findLines(grid, bet);
  let lineWin = 0;
  for (const l of lines) lineWin += l.win;
  const wilds = countWilds(grid);
  let wheel = {};
  let wheelX = 0;
  let lockKind = countVaults(tiers) >= LOCK_TRIGGER ? 'vault' : '';
  let fromWheel = false;
  if (wilds >= WHEEL_TRIGGER) {
    const k = pick(s, WHEEL_WEIGHTS);
    const seg = WHEEL[k];
    wheel = { segment: k, kind: seg[0], value: seg[1] };
    if (seg[0] === 'coins') {
      wheelX = seg[1];
    } else if (seg[0] === 'jackpot') {
      wheelX = JACKPOTS[seg[1]][1];
    } else if (seg[0] === 'lock') {
      if (lockKind === '') {
        lockKind = 'vault';
        fromWheel = true;
      }
    } else if (seg[0] === 'gold') {
      fromWheel = lockKind === '';
      lockKind = 'gold';
    }
  }
  let lock = {};
  if (lockKind !== '') lock = vaultLock(s, tiers, values, lockKind === 'gold', fromWheel);
  const featureX = wheelX + (Object.keys(lock).length > 0 ? lock.win_x : 0);
  let total = lineWin + bet * featureX;
  if (total > bet * MAX_WIN_X) total = bet * MAX_WIN_X;
  return {
    seed,
    grid,
    tiers,
    values,
    lines,
    line_win: lineWin,
    wild_count: wilds,
    wheel,
    wheel_win: bet * wheelX,
    triggered: Object.keys(lock).length > 0,
    lock,
    feature_win: bet * featureX,
    total_win: total,
    cost: bet,
  };
}

module.exports = { MACHINE_ID, COLS, ROWS, CELLS, WILD, VAULT, LOCK_TRIGGER, GRAND_X, MAX_WIN_X, rollScreen, findLines, spin };
