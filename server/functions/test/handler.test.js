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

test('weekly leaderboard: ranks by best multiple, ties share a rank, new week starts empty', async () => {
  const store = memoryStore();
  const economy = require('../src/economy');
  const now = Math.floor(T / 1000);
  const week = economy.weekOf(now);
  const put = (uid, best, at) => store.docs.set(`leaderboards/${week}/scores/${uid}`, { name: `P ${uid}`, best_x100: best, level: 3, at });
  put('a', 5000, 1); put('b', 12000, 2); put('c', 5000, 3); put('d', 900, 4);
  const p = economy.newProfile('c', now);
  p.weekly.best_x100 = 5000;
  store.docs.set('players/c', p);

  const r = await processAction({ store, uid: 'c', action: 'leaderboard', args: {}, nowMs: T, randInt: rand });
  assert.equal(r.status, 200);
  assert.equal(r.body.ok, true);
  assert.deepEqual(r.body.top.map((x) => [x.name, x.rank]), [['P b', 1], ['P a', 2], ['P c', 2], ['P d', 4]]);
  assert.equal(r.body.top.find((x) => x.me).name, 'P c');
  assert.equal(r.body.me.rank, 2);
  assert.equal(r.body.me.best_x100, 5000);
  assert.ok(r.body.ends_at > now && r.body.ends_at - now <= 7 * 86400);
  assert.equal(new Date(r.body.ends_at * 1000).getUTCDay(), 1); // resets on Monday

  const next = await processAction({ store, uid: 'c', action: 'leaderboard', args: {}, nowMs: T + 8 * 86400 * 1000, randInt: rand });
  assert.equal(next.body.top.length, 0);
  assert.equal(next.body.me.rank, 0);

  const nobody = await processAction({ store, uid: 'zz', action: 'leaderboard', args: {}, nowMs: T, randInt: rand });
  assert.equal(nobody.body.me.rank, 0);
  assert.equal(store.docs.has('players/zz'), false); // viewing never creates a player
});