'use strict';
// Volt Grid rules. Line-for-line port of SpinCentral/scripts/machines/volt_grid/volt_math.gd.
// test/parity.test.js checks this against results produced by the Godot version.

const MACHINE_ID = 'volt_grid';
const COLS = 5;
const ROWS = 3;
const CELLS = COLS * ROWS;

const TRI = 0, BLOCK = 1, RING = 2, PRISM = 3, HEX = 4, BOLT = 5, WILD = 6;
const PAYING = [TRI, BLOCK, RING, PRISM, HEX, BOLT];
const WEIGHTS = [18, 17, 16, 14, 12, 9, 5];
const TOTAL_WEIGHT = WEIGHTS.reduce((a, b) => a + b, 0);

const MIN_CLUSTER = 4;
const PAYS = [
  [0.2, 0.2, 0.3, 0.5, 0.75, 1.25, 2.0, 3.0],
  [0.25, 0.25, 0.4, 0.6, 1.0, 1.5, 2.5, 4.0],
  [0.25, 0.35, 0.5, 0.75, 1.25, 2.0, 3.0, 5.0],
  [0.35, 0.5, 0.75, 1.25, 2.0, 3.0, 5.0, 7.5],
  [0.5, 0.75, 1.25, 2.0, 3.0, 5.0, 7.5, 12.5],
  [0.8, 1.25, 2.0, 3.0, 5.0, 7.5, 12.5, 40.0],
];

const OVERLOAD_START_CHARGE = 2;
const CHARGE_VALUES = [0, 2, 3, 5];
const MAX_CHARGE = 3;
const TRIGGER_WILDS = 4;
const OVERLOAD_SPINS = 8;
const RETRIGGER_WILDS = 3;
const RETRIGGER_SPINS = 3;
const MAX_FREE_SPINS = 50;
const MAX_WIN_X = 5000;

const BETS = [100, 250, 500, 1000, 2500, 5000, 10000, 25000, 50000];
const BET_UNLOCK_LEVEL = [1, 1, 1, 3, 6, 10, 15, 20, 30];
const BET_MASTERY = [1, 1, 1, 2, 3, 4, 5, 6, 8];

// Matches GDScript int(): truncates, and anything non-numeric becomes 0.
function toInt(v) {
  const n = Math.trunc(Number(v));
  return Number.isFinite(n) ? n : 0;
}
const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));

const idx = (c, r) => c * ROWS + r;
const colOf = (i) => Math.floor(i / ROWS);
const rowOf = (i) => i % ROWS;

function neighbours(i) {
  const out = [];
  const c = colOf(i);
  const r = rowOf(i);
  if (r > 0) out.push(i - 1);
  if (r < ROWS - 1) out.push(i + 1);
  if (c > 0) out.push(i - ROWS);
  if (c < COLS - 1) out.push(i + ROWS);
  return out;
}

// randInt(n) must return an integer in [0, n).
function rollSymbol(randInt) {
  let r = randInt(TOTAL_WEIGHT);
  for (let s = 0; s < WEIGHTS.length; s++) {
    r -= WEIGHTS[s];
    if (r < 0) return s;
  }
  return TRI;
}

function randomGrid(randInt) {
  const g = [];
  for (let i = 0; i < CELLS; i++) g.push(rollSymbol(randInt));
  return g;
}

function payFor(symbol, size) {
  if (size < MIN_CLUSTER) return 0.0;
  const row = PAYS[symbol];
  return row[Math.min(size, MIN_CLUSTER + row.length - 1) - MIN_CLUSTER];
}

function newState() {
  return { charges: new Array(CELLS).fill(0), free_spins: 0, free_total: 0, free_win: 0 };
}

function isObj(d) {
  return d !== null && typeof d === 'object' && !Array.isArray(d);
}

function sanitizeState(d) {
  const s = newState();
  if (!isObj(d)) return s;
  const ch = d.charges;
  if (Array.isArray(ch) && ch.length === CELLS) {
    for (let i = 0; i < CELLS; i++) s.charges[i] = clamp(toInt(ch[i]), 0, MAX_CHARGE);
  }
  s.free_total = clamp(toInt(d.free_total ?? 0), 0, MAX_FREE_SPINS);
  s.free_spins = clamp(toInt(d.free_spins ?? 0), 0, s.free_total);
  s.free_win = Math.max(0, toInt(d.free_win ?? 0));
  return s;
}

function sanitizeGrid(g) {
  if (!Array.isArray(g) || g.length !== CELLS) return [];
  return g.map((v) => clamp(toInt(v), 0, WILD));
}

function findClusters(grid) {
  const out = [];
  for (const s of PAYING) {
    const seen = new Set();
    for (let start = 0; start < CELLS; start++) {
      if (grid[start] !== s || seen.has(start)) continue;
      const cells = [];
      const queue = [start];
      seen.add(start);
      while (queue.length > 0) {
        const cur = queue.pop();
        cells.push(cur);
        for (const n of neighbours(cur)) {
          if (!seen.has(n) && (grid[n] === s || grid[n] === WILD)) {
            seen.add(n);
            queue.push(n);
          }
        }
      }
      if (cells.length >= MIN_CLUSTER) {
        cells.sort((a, b) => a - b);
        out.push({ symbol: s, cells });
      }
    }
  }
  return out;
}

function spin(bet, state, randInt, forcedGrid = []) {
  const free = toInt(state.free_spins) > 0;
  const grid = forcedGrid.length === CELLS ? forcedGrid.slice() : randomGrid(randInt);
  const chargesBefore = state.charges.slice();
  const clusters = findClusters(grid);
  let total = 0;
  const winning = new Set();
  for (const cl of clusters) {
    let mult = 0;
    for (const i of cl.cells) mult += CHARGE_VALUES[chargesBefore[i]];
    mult = Math.max(mult, 1);
    const base = payFor(cl.symbol, cl.cells.length);
    const win = Math.round(bet * base * mult);
    cl.base = base;
    cl.multiplier = mult;
    cl.win = win;
    total += win;
    for (const i of cl.cells) winning.add(i);
  }

  const chargesAfter = chargesBefore.slice();
  for (let i = 0; i < CELLS; i++) {
    if (winning.has(i)) chargesAfter[i] = Math.min(chargesBefore[i] + 1, MAX_CHARGE);
    else if (!free) chargesAfter[i] = 0;
  }

  if (total > bet * MAX_WIN_X) total = bet * MAX_WIN_X;

  let wilds = 0;
  for (const v of grid) if (v === WILD) wilds++;

  const next = structuredClone(state);
  next.charges = chargesAfter;
  let triggered = false;
  let retriggered = false;
  let added = 0;
  let finished = false;
  if (free) {
    next.free_spins = toInt(state.free_spins) - 1;
    next.free_win = toInt(state.free_win) + total;
    if (wilds >= RETRIGGER_WILDS) {
      added = Math.min(RETRIGGER_SPINS, MAX_FREE_SPINS - toInt(state.free_total));
      if (added > 0) {
        next.free_spins = next.free_spins + added;
        next.free_total = toInt(state.free_total) + added;
        retriggered = true;
      }
    }
    finished = next.free_spins === 0;
  } else if (wilds >= TRIGGER_WILDS) {
    // Overload charges the whole grid: every cell starts the feature at least at x3.
    for (let i = 0; i < CELLS; i++) chargesAfter[i] = Math.max(chargesAfter[i], OVERLOAD_START_CHARGE);
    next.free_spins = OVERLOAD_SPINS;
    next.free_total = OVERLOAD_SPINS;
    next.free_win = 0;
    added = OVERLOAD_SPINS;
    triggered = true;
  }

  return {
    grid,
    clusters,
    total_win: total,
    cost: free ? 0 : bet,
    was_free: free,
    wilds,
    triggered,
    retriggered,
    added_spins: added,
    overload_finished: finished,
    free_win_total: toInt(next.free_win),
    charges_before: chargesBefore,
    charges_after: chargesAfter,
    state: next,
  };
}

module.exports = {
  MACHINE_ID, COLS, ROWS, CELLS, WILD, BETS, BET_UNLOCK_LEVEL, BET_MASTERY, OVERLOAD_SPINS, TRIGGER_WILDS, RETRIGGER_WILDS, MAX_FREE_SPINS,
  toInt, isObj, clamp, idx, neighbours, rollSymbol, randomGrid, payFor,
  newState, sanitizeState, sanitizeGrid, findClusters, spin,
};