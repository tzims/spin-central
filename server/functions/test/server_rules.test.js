'use strict';
// Server-only safety rules.

const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const economy = require('../src/economy');

const T0 = 1765238400;
const rand = (n) => crypto.randomInt(n);

test('the server ignores forced grids from the client', () => {
  const jackpot = new Array(15).fill(5);
  let wins = 0;
  for (let i = 0; i < 200; i++) {
    const p = economy.newProfile('u1', T0);
    const r = economy.handle('spin', p, { machine: 'volt_grid', bet_index: 0, forced_grid: jackpot }, 'u1', T0, rand, false);
    assert.ok(r.ok);
    if (JSON.stringify(r.spin.grid) === JSON.stringify(jackpot)) wins++;
  }
  assert.equal(wins, 0);
});

test('bad input is refused without changing coins', () => {
  const p = economy.newProfile('u2', T0);
  for (const args of [{ machine: 'volt_grid', bet_index: 99 }, { machine: 'volt_grid', bet_index: 5 }, { machine: 'x', bet_index: 0 }, { machine: 'volt_grid', bet_index: 'abc' }, {}]) {
    const r = economy.handle('spin', p, args, 'u2', T0, rand, false);
    assert.equal(r.ok, false);
  }
  assert.equal(p.coins, economy.STARTING_COINS);
  assert.equal(economy.handle('hack', p, {}, 'u2', T0, rand).error, 'unknown_action');
});

test('tampered stored data is cleaned on load', () => {
  const p = economy.sanitizeProfile({ coins: '1e12x', level: -4, achievements: ['first_win', 'free_money'], machines: { volt_grid: { bets: { 250: { meter: 1e9, free_spins: 999, free_total: 8 } } } } }, 'u3', T0);
  assert.equal(p.coins, 0);
  assert.equal(p.level, 1);
  assert.deepEqual(p.achievements, ['first_win']);
  assert.equal(p.machines.volt_grid.bets['250'].free_spins, 8);
  assert.equal(p.machines.volt_grid.bets['250'].meter, undefined);
});

test('payout stays near 95.6% with server randomness', () => {
  const volt = require('../src/volt');
  let state = volt.newState();
  let wagered = 0;
  let won = 0;
  for (let i = 0; i < 150000; i++) {
    const r = volt.spin(100, state, rand);
    state = r.state;
    wagered += r.cost;
    won += r.total_win;
  }
  const rtp = won / wagered;
  assert.ok(rtp > 0.9 && rtp < 1.01, `RTP ${rtp}`);
});
