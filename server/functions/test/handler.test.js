'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { processAction, memoryStore } = require('../src/handler');

const rand = (n) => crypto.randomInt(n);
const T = 1765238400000;

test('full flow: profile, daily, spin, leaderboard, rate limit, delete', async () => {
  const store = memoryStore();
  const call = (action, args, nowMs) => processAction({ store, uid: 'u1', action, args, nowMs, randInt: rand });

  let r = await call('profile', {}, T);
  assert.equal(r.status, 200);
  assert.equal(r.body.profile.coins, 25000);
  assert.equal(r.body.profile.missions.list.length, 3);
  assert.ok(store.docs.has('players/u1'));

  r = await call('claim_daily', {}, T + 1000);
  assert.equal(r.body.ok, true);
  assert.equal(r.body.profile.coins, 27000);
  assert.equal((await call('claim_daily', {}, T + 2000)).body.error, 'already_claimed');

  let spun = 0;
  let t = T + 10000;
  for (let i = 0; i < 40; i++) {
    t += 1200;
    const s = await call('spin', { machine: 'volt_grid', bet_index: 1 }, t);
    assert.equal(s.body.ok, true);
    spun++;
  }
  const prof = (await call('profile', {}, t + 5000)).body.profile;
  assert.equal(prof.stats.spins, spun);
  if (prof.weekly.best_x100 > 0) assert.ok(store.docs.has(`leaderboards/${prof.weekly.week}/scores/u1`));

  const a = await call('spin', { machine: 'volt_grid', bet_index: 0 }, t + 10000);
  const b = await call('spin', { machine: 'volt_grid', bet_index: 0 }, t + 10100);
  assert.equal(a.body.ok, true);
  assert.equal(b.body.error, 'too_fast');

  assert.equal((await call('hack', {}, t)).status, 404);
  assert.equal((await call('delete_account', {}, t)).body.ok, true);
  assert.equal(store.docs.has('players/u1'), false);
});
